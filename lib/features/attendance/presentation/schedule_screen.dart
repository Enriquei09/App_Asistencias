import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formats.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/pill_tabs.dart';
import '../../../shared/widgets/status_chip.dart';
import '../application/attendance_providers.dart';
import '../domain/attendance_models.dart';
import '../../../core/theme/neumorphism.dart';

class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  int _view = 2; // 0 Día, 1 Semana, 2 Mes
  DateTime? _selectedMonth;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(ref.watch(clockProvider)());
    final month = _selectedMonth ?? monthKey(today);
    final monthAsync = ref.watch(monthAttendanceProvider(month));

    return Scaffold(
      appBar: AppBar(title: const Text('Mi horario')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(monthAttendanceProvider(month).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            PillTabs(
              labels: const ['Día', 'Semana', 'Mes'],
              selectedIndex: _view,
              onChanged: (i) => setState(() {
                _view = i;
                if (i != 2) _selectedMonth = null;
              }),
            ),
            const SizedBox(height: 16),
            monthAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => _ErrorCard(
                message: '$e',
                onRetry: () => ref.invalidate(monthAttendanceProvider(month)),
              ),
              data: (days) {
                final todayDay = days.where((d) => d.date == today).firstOrNull;
                return switch (_view) {
                  0 => todayDay == null
                      ? const Text('Sin información para hoy.')
                      : _DayView(day: todayDay),
                  1 => _WeekView(today: today, monthDays: days),
                  _ => _MonthView(
                      month: month,
                      days: days,
                      today: today,
                      onMonthChanged: (m) => setState(() => _selectedMonth = m),
                    ),
                };
              },
            ),
            const SizedBox(height: 8),
            Text(
              'Los días que el sistema ya calculó muestran el estado oficial. '
              'Hoy y los días aún sin calcular son un estimado del teléfono.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            NeuOutlinedButton.icon(
              onPressed: () => context.go(AppRoutes.summary),
              icon: const Icon(Icons.bar_chart),
              label: const Text('Ver resumen del periodo'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          Icon(Icons.cloud_off, color: AppColors.textSecondary),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}

(Color, Color) _statusColors(AttendanceDay? day) {
  final s = day?.status ?? DayStatus.upcoming;
  return switch (s) {
    DayStatus.attendance => (AppColors.success, AppColors.successSoft),
    DayStatus.late ||
    DayStatus.incident =>
      (AppColors.amber, AppColors.warningSoft),
    DayStatus.absence => (AppColors.danger, AppColors.dangerSoft),
    DayStatus.justified => () {
        final c = day?.absence?.color ?? AppColors.primary;
        return (c, c.withValues(alpha: 0.18));
      }(),
    DayStatus.holiday => (AppColors.primary, AppColors.primarySoft),
    DayStatus.rest ||
    DayStatus.unassigned =>
      (AppColors.textSecondary, AppColors.muted),
    DayStatus.pending => (AppColors.primary, AppColors.primarySoft),
    DayStatus.upcoming => (AppColors.textSecondary, Colors.transparent),
  };
}

/// Entrada y salida: las oficiales si el día ya se calculó; si no, las checadas.
String _times(AttendanceDay d) {
  final o = d.official;
  final e = o?.entry ??
      (d.entry == null ? null : DateFormats.time(d.entry!.localTime));
  final s =
      o?.exit ?? (d.exit == null ? null : DateFormats.time(d.exit!.localTime));
  return '${e ?? '--:--'} – ${s ?? '--:--'}';
}

bool _hasTimes(AttendanceDay d) =>
    d.entry != null || d.official?.entry != null;

class _MonthView extends StatelessWidget {
  const _MonthView({
    required this.month,
    required this.days,
    required this.today,
    required this.onMonthChanged,
  });

  final DateTime month;
  final List<AttendanceDay> days;
  final DateTime today;
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context) {
    final leading = DateTime(month.year, month.month).weekday - 1; // lunes = 0
    final counts = {
      for (final s in DayStatus.values)
        s: days.where((d) => d.status == s).length,
    };

    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Mes anterior',
                icon: const Icon(Icons.chevron_left),
                onPressed: () =>
                    onMonthChanged(DateTime(month.year, month.month - 1)),
              ),
              Expanded(
                child: Text(
                  DateFormats.monthYear(month),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              // El horario se puede consultar a futuro (la API lo resuelve).
              IconButton(
                tooltip: 'Mes siguiente',
                icon: const Icon(Icons.chevron_right),
                onPressed: !month.isBefore(DateTime(today.year, today.month + 1))
                    ? null
                    : () => onMonthChanged(
                          DateTime(month.year, month.month + 1),
                        ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final d in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
                Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            children: [
              for (var i = 0; i < leading; i++) const SizedBox.shrink(),
              for (final day in days)
                _DayCell(
                  day: day,
                  isToday: day.date == today,
                  onTap: () => _showDay(context, day),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _Legend(AppColors.success,
                  'Asistencia (${counts[DayStatus.attendance]})'),
              _Legend(AppColors.warning, 'Retardo (${counts[DayStatus.late]})'),
              if (counts[DayStatus.incident]! > 0)
                _Legend(AppColors.amber,
                    'Con incidencia (${counts[DayStatus.incident]})'),
              _Legend(AppColors.danger, 'Falta (${counts[DayStatus.absence]})'),
              // Una entrada por cada tipo de ausencia, con su color de la web.
              for (final a in {
                for (final d in days)
                  if (d.absence != null) d.absence!.typeName: d.absence!.color,
              }.entries)
                _Legend(a.value, a.key),
              if (counts[DayStatus.holiday]! > 0)
                _Legend(AppColors.primary, 'Festivo'),
              _Legend(AppColors.border, 'Descanso'),
            ],
          ),
        ],
      ),
    );
  }

  void _showDay(BuildContext context, AttendanceDay day) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: _DayView(day: day),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.isToday, required this.onTap});

  final AttendanceDay day;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = isToday
        ? (Colors.white, AppColors.primary)
        : switch (day.status) {
            DayStatus.attendance ||
            DayStatus.upcoming ||
            DayStatus.pending =>
              (AppColors.textPrimary, Colors.transparent),
            DayStatus.late ||
            DayStatus.incident =>
              (AppColors.textPrimary, AppColors.warningTint),
            DayStatus.absence => (AppColors.danger, AppColors.dangerTint),
            DayStatus.justified => (
                AppColors.textPrimary,
                (day.absence?.color ?? AppColors.primary)
                    .withValues(alpha: 0.28),
              ),
            DayStatus.holiday => (AppColors.primary, AppColors.primarySoft),
            DayStatus.rest ||
            DayStatus.unassigned =>
              (AppColors.textPrimary, AppColors.muted),
          };

    return Semantics(
      label: '${DateFormats.weekdayDayMonth(day.date)}: ${day.label}',
      button: true,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isToday ? Neu.raised(depth: 0.3) : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                '${day.date.day}',
                style: TextStyle(
                  color: fg,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (!isToday &&
                  (day.status == DayStatus.attendance || day.hasPunchInReview))
                Positioned(
                  bottom: 4,
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: day.hasPunchInReview
                          ? AppColors.warning
                          : AppColors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _WeekView extends ConsumerWidget {
  const _WeekView({required this.today, required this.monthDays});

  final DateTime today;
  final List<AttendanceDay> monthDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monday =
        DateTime(today.year, today.month, today.day - today.weekday + 1);
    final week = [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];

    // La semana puede cruzar meses: busca cada día en el mes que le corresponde.
    final byDate = <DateTime, AttendanceDay>{
      for (final d in monthDays) d.date: d,
    };
    for (final m in week.map(monthKey).toSet()) {
      if (m == monthKey(today)) continue;
      final other = ref.watch(monthAttendanceProvider(m)).value ?? const [];
      for (final d in other) {
        byDate[d.date] = d;
      }
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (final date in week) ...[
            if (date != week.first) const Divider(),
            _WeekRow(date: date, day: byDate[date], isToday: date == today),
          ],
        ],
      ),
    );
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.date, required this.day, required this.isToday});

  final DateTime date;
  final AttendanceDay? day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final status = day?.status ?? DayStatus.upcoming;
    final (fg, bg) = _statusColors(day);
    final schedule = day?.schedule;
    final detail = switch (day) {
      null => '',
      final d when _hasTimes(d) => _times(d),
      _ when schedule != null && schedule.isWorkday =>
        '${DateFormats.timeOfDay(schedule.start!)} – ${DateFormats.timeOfDay(schedule.end!)}',
      _ => '',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              DateFormats.shortDay(date),
              style: TextStyle(
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                color: isToday ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              detail,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          if (status != DayStatus.upcoming)
            Flexible(
              child: StatusChip(label: day!.label, color: fg, background: bg),
            ),
        ],
      ),
    );
  }
}

class _DayView extends StatelessWidget {
  const _DayView({required this.day});

  final AttendanceDay day;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = _statusColors(day);
    final s = day.schedule;
    final o = day.official;
    final absence = day.absence;

    Widget row(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(child: Text(label)),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );

    return AppCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormats.longDay(day.date),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Flexible(
                child: StatusChip(label: day.label, color: fg, background: bg),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (absence != null)
            row(Icons.beach_access_outlined, absence.typeName,
                DateFormats.range(absence.from, absence.to)),
          if (day.holiday != null)
            row(Icons.celebration_outlined, 'Festivo', day.holiday!.name),
          if (o != null) ...[
            if (_hasTimes(day))
              row(Icons.login, 'Entrada – salida', _times(day)),
            if (o.lateMinutes > 0)
              row(Icons.warning_amber_outlined, 'Retardo',
                  '${o.lateMinutes} min'),
            if (o.earlyLeaveMinutes > 0)
              row(Icons.logout, 'Salida anticipada',
                  '${o.earlyLeaveMinutes} min'),
            if (o.workedMinutes > 0)
              row(Icons.timelapse, 'Horas trabajadas',
                  DateFormats.minutesToHours(o.workedMinutes)),
            if (o.extraAuthorizedMinutes > 0)
              row(Icons.more_time, 'Tiempo extra autorizado',
                  DateFormats.minutesToHours(o.extraAuthorizedMinutes)),
            if (o.incidents.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final i in o.incidents)
                      StatusChip(
                        label: i.label,
                        color: AppColors.amber,
                        background: AppColors.warningSoft,
                      ),
                  ],
                ),
              ),
            if (o.toJustify.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'Puedes justificarlo con Recursos Humanos.',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
            const Divider(),
          ],
          if (s.isWorkday) ...[
            row(Icons.schedule, 'Turno',
                '${DateFormats.timeOfDay(s.start!)} – ${DateFormats.timeOfDay(s.end!)}'
                    '${s.crossesMidnight ? ' (+1 día)' : ''}'),
            row(Icons.timer_outlined, 'Tolerancia', '${s.toleranceMinutes} min'),
            if (s.mealMinutes > 0)
              row(Icons.restaurant_outlined, 'Comida', '${s.mealMinutes} min'),
            if (s.commission != null)
              row(Icons.location_on_outlined, 'Comisión', s.commission!),
            if (s.templateName != null)
              row(Icons.badge_outlined, 'Horario', s.templateName!),
            if (o == null && day.lateMinutes > 0)
              row(Icons.warning_amber_outlined, 'Retardo estimado',
                  '${day.lateMinutes} min'),
          ] else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                s.assigned
                    ? 'Día de descanso.'
                    : 'No tienes horario asignado este día.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          if (day.punches.isNotEmpty) ...[
            const Divider(),
            const Padding(
              padding: EdgeInsets.only(top: 8, bottom: 4),
              child: Text(
                'Checadas',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            for (final p in day.punches) _PunchRow(punch: p),
          ],
        ],
      ),
    );
  }
}

class _PunchRow extends StatelessWidget {
  const _PunchRow({required this.punch});

  final Punch punch;

  @override
  Widget build(BuildContext context) {
    final review = punch.review;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            punch.type == PunchType.exit ? Icons.logout : Icons.login,
            size: 18,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${punch.type.label} · ${DateFormats.time(punch.localTime)}'
              '${punch.device != null ? ' · ${punch.device}' : ''}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (!punch.reliableTime)
            Tooltip(
              message: 'Hora no confiable',
              child: Icon(Icons.history_toggle_off,
                  size: 18, color: AppColors.warning),
            ),
          if (review != null) ...[
            const SizedBox(width: 6),
            StatusChip(
              label: review.label,
              color: switch (review) {
                PunchReview.pending => AppColors.amber,
                PunchReview.approved => AppColors.success,
                PunchReview.rejected => AppColors.danger,
              },
              background: switch (review) {
                PunchReview.pending => AppColors.warningSoft,
                PunchReview.approved => AppColors.successSoft,
                PunchReview.rejected => AppColors.dangerSoft,
              },
            ),
          ],
        ],
      ),
    );
  }
}
