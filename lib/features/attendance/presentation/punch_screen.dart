import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formats.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/form_widgets.dart';
import '../../../shared/widgets/pill_tabs.dart';
import '../../../shared/widgets/status_chip.dart';
import '../../auth/application/auth_controller.dart';
import '../application/attendance_providers.dart';
import '../data/device_services.dart';
import '../domain/attendance_models.dart';

/// Registrar una checada (entrada o salida) con ubicación y foto, según la
/// política del empleado. Funciona en oficina y en campo.
class PunchScreen extends ConsumerStatefulWidget {
  const PunchScreen({super.key, this.initialType});

  final PunchType? initialType;

  @override
  ConsumerState<PunchScreen> createState() => _PunchScreenState();
}

class _PunchScreenState extends ConsumerState<PunchScreen> {
  // Un uuid por intento: si se reintenta el envío, el servidor no lo duplica.
  final String _uuid = const Uuid().v4();

  late PunchType _type;
  LocationFix? _location;
  String? _locationError;
  bool _canOpenSettings = false;
  bool _locating = false;
  String? _photoPath;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final today = ref.read(todayAttendanceProvider).value;
    _type = widget.initialType ??
        ((today?.hasEntry ?? false) ? PunchType.exit : PunchType.entry);
    _locate();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final fix = await ref.read(locationServiceProvider).current();
      if (mounted) setState(() => _location = fix);
    } on LocationException catch (e) {
      if (mounted) {
        setState(() {
          _locationError = e.message;
          _canOpenSettings = e.canOpenSettings;
        });
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _takePhoto() async {
    try {
      final path = await ref.read(photoServiceProvider).takeSelfie();
      if (path != null && mounted) setState(() => _photoPath = path);
    } catch (_) {
      if (mounted) showAppSnack(context, 'No se pudo abrir la cámara.');
    }
  }

  Future<void> _submit() async {
    setState(() => _sending = true);
    final outcome = await ref.read(punchControllerProvider.notifier).register(
          type: _type,
          uuid: _uuid,
          location: _location,
          photoTempPath: _photoPath,
        );
    if (!mounted) return;
    setState(() => _sending = false);

    switch (outcome.kind) {
      case PunchOutcomeKind.sent:
        showAppSnack(context, '${_type.label} registrada');
        context.pop();
      case PunchOutcomeKind.queued:
        showAppSnack(
          context,
          'Sin conexión: tu ${_type.label.toLowerCase()} se guardó y se '
          'enviará en cuanto vuelva el internet.',
        );
        context.pop();
      case PunchOutcomeKind.rejected:
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('No se registró la checada'),
            content: Text(outcome.message ?? 'El servidor la rechazó.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authControllerProvider).profile;
    final policy = profile?.policy;
    final requiresPhoto = policy?.requiresPhoto ?? false;
    final requiresLocation = policy?.requiresGeofence ?? false;

    // Motivos por los que el servidor la rechazaría: se avisan antes de enviar.
    final String? blocker;
    if (profile?.employee == null) {
      blocker = 'Tu cuenta no tiene una relación laboral vigente.';
    } else if (profile!.employee!.consentPending) {
      blocker = 'Falta confirmar tu consentimiento de datos. Acude a Recursos '
          'Humanos.';
    } else if (policy != null &&
        !policy.identificationMethods.contains('app_personal')) {
      blocker = 'Tu política de checada no permite registrar desde la app.';
    } else if (requiresLocation && _location == null) {
      blocker = _locating ? null : 'Se necesita tu ubicación para checar.';
    } else if (requiresPhoto && _photoPath == null) {
      blocker = 'Toma una foto para continuar.';
    } else {
      blocker = null;
    }
    final canSend = blocker == null && !_sending && !_locating;

    return Scaffold(
      appBar: AppBar(title: const Text('Registrar checada')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            PillTabs(
              labels: const ['Entrada', 'Salida'],
              selectedIndex: _type == PunchType.exit ? 1 : 0,
              onChanged: (i) => setState(
                () => _type = i == 1 ? PunchType.exit : PunchType.entry,
              ),
            ),
            const SizedBox(height: 16),
            _LocationCard(
              fix: _location,
              error: _locationError,
              loading: _locating,
              required: requiresLocation,
              onRetry: _locate,
              onOpenSettings: _canOpenSettings
                  ? () => ref.read(locationServiceProvider).openSettings()
                  : null,
            ),
            Row(
              children: [
                const Expanded(child: FieldLabel('Foto de la checada')),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    requiresPhoto ? 'Obligatoria' : 'Opcional',
                    style: TextStyle(
                      fontSize: 12,
                      color: requiresPhoto
                          ? AppColors.danger
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            _PhotoField(
              path: _photoPath,
              onTake: _takePhoto,
              onRemove: () => setState(() => _photoPath = null),
            ),
            if (policy?.requiresFaceRecognition ?? false)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Tu foto se comparará con tu registro para validar tu identidad.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
            const SizedBox(height: 24),
            if (blocker != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  blocker,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
            FilledButton.icon(
              onPressed: canSend ? _submit : null,
              icon: _sending
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(_type == PunchType.entry ? Icons.login : Icons.logout),
              label: Text('Registrar ${_type.label.toLowerCase()}'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.fix,
    required this.error,
    required this.loading,
    required this.required,
    required this.onRetry,
    this.onOpenSettings,
  });

  final LocationFix? fix;
  final String? error;
  final bool loading;
  final bool required;
  final VoidCallback onRetry;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final f = fix;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 120,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _GridPainter()),
                Center(
                  child: loading
                      ? const CircularProgressIndicator()
                      : Icon(
                          f == null ? Icons.location_off : Icons.location_on,
                          size: 44,
                          color: f == null
                              ? AppColors.textSecondary
                              : AppColors.primary,
                        ),
                ),
                if (f != null)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: StatusChip(
                      label: 'GPS: ± ${f.accuracyMeters} m',
                      color: f.accuracyMeters <= 50
                          ? AppColors.success
                          : const Color(0xFFB45309),
                      background: f.accuracyMeters <= 50
                          ? AppColors.successSoft
                          : AppColors.warningSoft,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              children: [
                const Icon(Icons.my_location, color: AppColors.textSecondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loading
                            ? 'Obteniendo ubicación…'
                            : f != null
                                ? 'Ubicación detectada'
                                : required
                                    ? 'Ubicación obligatoria'
                                    : 'Sin ubicación (opcional)',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (f != null)
                        Text(
                          '${f.latitude.toStringAsFixed(5)}, '
                          '${f.longitude.toStringAsFixed(5)}\n'
                          '${DateFormats.numeric(f.timestamp.toLocal())}, '
                          '${DateFormats.time(f.timestamp.toLocal())}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      if (f?.isMocked ?? false)
                        const Text(
                          'Se detectó una ubicación simulada; la checada quedará en revisión.',
                          style: TextStyle(fontSize: 12, color: AppColors.danger),
                        ),
                      if (error != null)
                        Text(
                          error!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.danger,
                          ),
                        ),
                    ],
                  ),
                ),
                if (onOpenSettings != null)
                  IconButton(
                    tooltip: 'Abrir ajustes',
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: onOpenSettings,
                  ),
                IconButton(
                  tooltip: 'Actualizar ubicación',
                  icon: const Icon(Icons.refresh),
                  onPressed: loading ? null : onRetry,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoField extends StatelessWidget {
  const _PhotoField({
    required this.path,
    required this.onTake,
    required this.onRemove,
  });

  final String? path;
  final VoidCallback onTake;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radius);
    if (path == null) {
      return AppCard(
        onTap: onTake,
        child: const SizedBox(
          height: 110,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.photo_camera_outlined, color: AppColors.textSecondary),
              SizedBox(height: 6),
              Text(
                'Tomar foto',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }
    return Stack(
      children: [
        ClipRRect(
          borderRadius: radius,
          child: Image.file(
            File(path!),
            height: 200,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        ),
        Positioned(
          top: 8,
          right: 8,
          child: Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Tomar otra',
                icon: const Icon(Icons.refresh),
                onPressed: onTake,
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: 'Quitar foto',
                icon: const Icon(Icons.close),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFEFF3F8));
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 8;
    for (var x = -20.0; x < size.width; x += 70) {
      canvas.drawLine(Offset(x, 0), Offset(x + 40, size.height), road);
    }
    for (var y = 20.0; y < size.height; y += 50) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y - 10), road);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
