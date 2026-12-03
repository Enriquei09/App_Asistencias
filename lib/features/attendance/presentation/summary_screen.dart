import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formats.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/form_widgets.dart';
import '../../../shared/widgets/status_chip.dart';
import '../application/attendance_providers.dart';
import '../application/conformity_providers.dart';
import '../domain/attendance_models.dart';
import '../domain/conformity.dart';

/// Resumen de asistencia: el oficial de cada periodo cerrado (conformidad) y
/// un estimado del mes en curso.
class SummaryScreen extends ConsumerStatefulWidget {
  const SummaryScreen({super.key});

  @override
  ConsumerState<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends ConsumerState<SummaryScreen> {
  /// `null` = mes en curso (estimado); si no, id de la conformidad.
  int? _selected;
  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    final conformitiesAsync = ref.watch(conformitiesProvider);
    final conformities = conformitiesAsync.value ?? const <Conformity>[];

    // Al abrir, se muestra primero una conformidad pendiente si la hay.
    if (!_initialized && conformitiesAsync.hasValue) {
      _initialized = true;
      _selected = conformities.where((c) => c.isPending).firstOrNull?.id;
    }
    final selected = conformities.where((c) => c.id == _selected).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Resumen de asistencia')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(monthAttendanceProvider(monthKey(DateTime.now())));
          ref.invalidate(conformitiesProvider);
          await ref.read(conformitiesProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            const Text('Periodo', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 6),
            DropdownButtonFormField<int?>(
              // Se recrea al llegar las conformidades para tomar la selección inicial.
              key: ValueKey(_initialized),
              initialValue: selected?.id,
              isExpanded: true,
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Mes en curso (estimado)'),
                ),
                for (final c in conformities)
                  DropdownMenuItem<int?>(
                    value: c.id,
                    child: Text(
                      '${DateFormats.range(c.from, c.to)} · ${c.status.label}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _selected = v),
            ),
            if (conformitiesAsync.hasError) ...[
              const SizedBox(height: 8),
              Text(
                'No se pudieron cargar los periodos cerrados: '
                '${conformitiesAsync.error}',
                style: const TextStyle(color: AppColors.danger, fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            if (selected == null)
              const _EstimateView()
            else
              _ConformityView(conformity: selected),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mes en curso
// ---------------------------------------------------------------------------

class _EstimateView extends ConsumerWidget {
  const _EstimateView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async =
        ref.watch(attendanceEstimateProvider(monthKey(DateTime.now())));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Text('Error al cargar: $e'),
      data: (s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Note(
            'Cálculo preliminar con tus checadas. Lo oficial (incluido el '
            'tiempo extra) llega al cerrar el periodo.',
          ),
          const SizedBox(height: 12),
          _StatGrid(
            stats: [
              _Stat(Icons.event_available_outlined, AppColors.success,
                  'Asistencias', '${s.attendances}',
                  'de ${s.workingDays} días laborales'),
              _Stat(Icons.schedule, AppColors.warning, 'Retardos',
                  '${s.lateCount}', '${s.lateMinutes} min acumulados'),
              _Stat(Icons.cancel_outlined, AppColors.danger, 'Faltas',
                  '${s.absences}', 'Sin checadas'),
              _Stat(Icons.manage_search, AppColors.primary, 'En revisión',
                  '${s.inReview}', 'Días con checadas por revisar'),
            ],
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Detalle de incidencias',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                if (s.incidents.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Sin incidencias en este periodo.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                for (final d in s.incidents) ...[
                  const Divider(),
                  _IncidentTile(day: d),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IncidentTile extends StatelessWidget {
  const _IncidentTile({required this.day});

  final AttendanceDay day;

  @override
  Widget build(BuildContext context) {
    final isAbsence = day.status == DayStatus.absence;
    final (color, bg, letter) = isAbsence
        ? (AppColors.danger, AppColors.dangerSoft, 'F')
        : (const Color(0xFFB45309), AppColors.warningSoft, 'R');
    final s = day.schedule;
    final description = isAbsence
        ? 'Sin registro de entrada ni salida'
        : 'Entrada ${DateFormats.time(day.entry!.localTime)} · tolerancia '
            '${DateFormats.time(s.toleranceLimit!)}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              letter,
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${DateFormats.shortDay(day.date)} · ${day.status.label}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Periodo cerrado (conformidad)
// ---------------------------------------------------------------------------

class _ConformityView extends ConsumerStatefulWidget {
  const _ConformityView({required this.conformity});

  final Conformity conformity;

  @override
  ConsumerState<_ConformityView> createState() => _ConformityViewState();
}

class _ConformityViewState extends ConsumerState<_ConformityView> {
  bool _sending = false;

  Future<void> _agree() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar conformidad'),
        content: Text(
          'Confirmas que tu registro del periodo '
          '${DateFormats.range(widget.conformity.from, widget.conformity.to)} '
          'es correcto. Esta respuesta queda registrada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Estoy conforme'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _sending = true);
    try {
      await ref
          .read(conformitiesProvider.notifier)
          .answer(widget.conformity.id, agree: true);
      if (mounted) showAppSnack(context, 'Conformidad registrada');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.conformity;
    final totals = c.totals;
    final (color, bg) = switch (c.status) {
      ConformityStatus.pending => (const Color(0xFFB45309), AppColors.warningSoft),
      ConformityStatus.agreed => (AppColors.success, AppColors.successSoft),
      ConformityStatus.rejected => (AppColors.danger, AppColors.dangerSoft),
    };
    final extra = c.quantityOf('minutos_extra_dobles') +
        c.quantityOf('minutos_extra_triples');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${c.payGroup} · ${c.punchCount} checadas',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
            StatusChip(label: c.status.label, color: color, background: bg),
          ],
        ),
        const SizedBox(height: 12),
        if (totals == null)
          const _Note(
            'Este periodo se cerró antes de la consolidación y no tiene '
            'resumen detallado.',
          )
        else ...[
          _StatGrid(
            stats: [
              _Stat(Icons.event_available_outlined, AppColors.success,
                  'Asistencias', '${c.quantityOf('asistencias')}', 'Días'),
              _Stat(Icons.schedule, AppColors.warning, 'Retardos',
                  '${c.quantityOf('retardos')}',
                  '${c.quantityOf('minutos_retardo')} min acumulados'),
              _Stat(Icons.cancel_outlined, AppColors.danger, 'Faltas',
                  '${c.quantityOf('faltas')}', 'Sin justificar'),
              _Stat(Icons.more_time, AppColors.primary, 'Horas extra',
                  DateFormats.minutesToHours(extra), 'Dobles y triples'),
            ],
          ),
          const SizedBox(height: 16),
          _ItemsCard(title: 'Todos los conceptos', items: totals),
          if (c.adjustments.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ItemsCard(
              title: 'Ajustes de periodos anteriores',
              items: c.adjustments,
            ),
          ],
        ],
        const SizedBox(height: 16),
        if (c.isPending) ...[
          FilledButton.icon(
            onPressed: _sending ? null : _agree,
            icon: const Icon(Icons.check),
            label: const Text('Estoy conforme'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _sending
                ? null
                : () => context.push(AppRoutes.clarificationFor(c.id)),
            icon: const Icon(Icons.report_gmailerrorred_outlined),
            label: const Text('No estoy conforme'),
          ),
        ] else
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.answeredAt == null
                      ? 'Respondida'
                      : 'Respondida el ${DateFormats.numeric(c.answeredAt!)} '
                          'a las ${DateFormats.time(c.answeredAt!)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (c.reason != null && c.reason!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(c.reason!),
                ],
              ],
            ),
          ),
        if (c.seal != null) ...[
          const SizedBox(height: 12),
          Text(
            'Sello: ${c.seal}',
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.title, required this.items});

  final String title;
  final List<SummaryItem> items;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final i in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      i.date == null ? i.label : '${i.label} (${i.date})',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  Text(
                    i.inMinutes
                        ? DateFormats.minutesToHours(i.quantity)
                        : '${i.quantity}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: switch (i.inFavor) {
                        true => AppColors.success,
                        false => AppColors.danger,
                        null => AppColors.textPrimary,
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Comunes
// ---------------------------------------------------------------------------

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}

class _Stat {
  const _Stat(this.icon, this.color, this.title, this.value, this.caption);
  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final String caption;
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.stats});

  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.45,
      children: [for (final s in stats) _StatCard(stat: s)],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.stat});

  final _Stat stat;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(stat.icon, color: stat.color, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  stat.title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              stat.value,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: stat.color,
              ),
            ),
          ),
          Text(
            stat.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
