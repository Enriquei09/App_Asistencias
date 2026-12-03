import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/form_widgets.dart';
import '../../../shared/widgets/pill_tabs.dart';
import '../application/requests_providers.dart';
import '../domain/leave_request.dart';
import 'requests_screen.dart' show NotConnectedNotice;

class NewRequestScreen extends ConsumerStatefulWidget {
  const NewRequestScreen({super.key, this.initialType = RequestType.vacation});

  final RequestType initialType;

  @override
  ConsumerState<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends ConsumerState<NewRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  late RequestType _type = widget.initialType;

  // Comunes
  late DateTime _start = DateUtils.dateOnly(DateTime.now());
  String? _attachment;
  bool _sending = false;

  // Vacaciones
  late DateTime _end = _start;
  final _commentCtrl = TextEditingController();

  // Emergencia
  EmergencyType _emergency = EmergencyType.health;
  final _daysCtrl = TextEditingController(text: '1');
  final _descriptionCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void dispose() {
    _commentCtrl.dispose();
    _daysCtrl.dispose();
    _descriptionCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  // En UTC para que un cambio de horario no altere el conteo.
  int get _vacationDays =>
      DateTime.utc(_end.year, _end.month, _end.day)
          .difference(DateTime.utc(_start.year, _start.month, _start.day))
          .inDays +
      1;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final isVacation = _type == RequestType.vacation;
    final comment = _commentCtrl.text.trim();

    setState(() => _sending = true);
    await ref.read(requestsProvider.notifier).create(
          LeaveRequest(
            id: '',
            type: _type,
            status: RequestStatus.inReview,
            startDate: _start,
            days: isVacation ? _vacationDays : int.parse(_daysCtrl.text),
            emergencyType: isVacation ? null : _emergency,
            description: isVacation
                ? (comment.isEmpty ? null : comment)
                : _descriptionCtrl.text.trim(),
            contactPhone: isVacation ? null : _phoneCtrl.text.trim(),
            attachment: _attachment,
          ),
        );
    if (!mounted) return;
    showAppSnack(context, 'Solicitud enviada. Quedó en revisión.');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final isVacation = _type == RequestType.vacation;

    return Scaffold(
      appBar: AppBar(title: const Text('Nueva solicitud')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              PillTabs(
                labels: [for (final t in RequestType.values) t.label],
                selectedIndex: _type.index,
                onChanged: (i) => setState(() => _type = RequestType.values[i]),
              ),
              const SizedBox(height: 12),
              const NotConnectedNotice(),
              if (isVacation) ..._vacationFields(today) else ..._emergencyFields(today),
              const SizedBox(height: 16),
              AttachmentField(
                title: isVacation
                    ? 'Adjuntar documento (opcional)'
                    : 'Adjuntar comprobante (opcional)',
                subtitle: 'Receta, cita, constancia, etc. (máx. 10 MB)',
                fileName: _attachment,
                onChanged: (v) => setState(() => _attachment = v),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _sending ? null : _submit,
                icon: const Icon(Icons.send_outlined),
                label: Text(_sending ? 'Enviando…' : 'Enviar solicitud'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _vacationFields(DateTime today) => [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Desde'),
                  DateField(
                    value: _start,
                    firstDate: today,
                    onChanged: (d) => setState(() {
                      _start = d;
                      if (_end.isBefore(d)) _end = d;
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Hasta'),
                  DateField(
                    value: _end,
                    firstDate: _start,
                    onChanged: (d) => setState(() => _end = d),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Total: $_vacationDays ${_vacationDays == 1 ? 'día' : 'días'}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const FieldLabel('Comentario (opcional)'),
        TextFormField(
          controller: _commentCtrl,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Ej. Viaje familiar.'),
        ),
      ];

  List<Widget> _emergencyFields(DateTime today) => [
        const FieldLabel('Tipo de emergencia'),
        Row(
          children: [
            for (final e in EmergencyType.values) ...[
              if (e != EmergencyType.values.first) const SizedBox(width: 8),
              Expanded(
                child: _EmergencyOption(
                  type: e,
                  selected: e == _emergency,
                  onTap: () => setState(() => _emergency = e),
                ),
              ),
            ],
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('A partir de'),
                  DateField(
                    value: _start,
                    firstDate: today.subtract(const Duration(days: 7)),
                    onChanged: (d) => setState(() => _start = d),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Días estimados'),
                  TextFormField(
                    controller: _daysCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n < 1) return 'Mínimo 1';
                      if (n > 30) return 'Máximo 30';
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const FieldLabel('Describe brevemente'),
        TextFormField(
          controller: _descriptionCtrl,
          maxLines: 3,
          decoration:
              const InputDecoration(hintText: 'Ej. Consulta médica programada.'),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Agrega una descripción' : null,
        ),
        const FieldLabel('Teléfono de contacto'),
        TextFormField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]')),
          ],
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.phone_outlined),
            hintText: '771 123 4567',
          ),
          validator: (v) {
            final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
            return digits.length < 10 ? 'Teléfono de 10 dígitos' : null;
          },
        ),
      ];
}

class _EmergencyOption extends StatelessWidget {
  const _EmergencyOption({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final EmergencyType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.textPrimary;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.primary : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radius),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Icon(type.icon, color: fg),
                const SizedBox(height: 4),
                Text(
                  type.label,
                  style: TextStyle(fontSize: 12, color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
