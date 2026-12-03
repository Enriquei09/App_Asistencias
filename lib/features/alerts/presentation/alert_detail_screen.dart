import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formats.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/form_widgets.dart';
import '../../../shared/widgets/info_row.dart';
import '../../../shared/widgets/status_chip.dart';
import '../../attendance/application/attendance_providers.dart';
import '../../attendance/domain/attendance_models.dart';
import '../application/alerts_providers.dart';
import '../domain/alert_models.dart';
import 'alert_style.dart';
import '../../../core/theme/neumorphism.dart';

/// Detalle de una alerta. El contenido depende del tipo.
class AlertDetailScreen extends ConsumerStatefulWidget {
  const AlertDetailScreen({super.key, required this.alertId});

  final String alertId;

  @override
  ConsumerState<AlertDetailScreen> createState() => _AlertDetailScreenState();
}

class _AlertDetailScreenState extends ConsumerState<AlertDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(alertReadIdsProvider.notifier).markAsRead(widget.alertId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final alert = ref.watch(alertByIdProvider(widget.alertId));
    final title = switch (alert?.type) {
      AlertType.exitReminder => 'Recordatorio',
      AlertType.incident => 'Detalle de incidencia',
      _ => 'Alerta',
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: alert == null
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'Esta alerta ya se resolvió.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: switch (alert.type) {
                AlertType.lateEntry => _lateEntry(alert),
                AlertType.exitReminder => _exitReminder(alert),
                AlertType.incident => _incident(alert),
                AlertType.punchReview ||
                AlertType.punchRejected ||
                AlertType.offlineQueue ||
                AlertType.conformity =>
                  _generic(alert),
              },
            ),
    );
  }

  List<Widget> _lateEntry(AlertItem alert) {
    final schedule = ref.watch(todayAttendanceProvider).value?.schedule;
    final day = alert.relatedDate ?? DateTime.now();

    return [
      _Banner(
        type: alert.type,
        title: alert.title,
        message: alert.message,
        centered: true,
      ),
      const SizedBox(height: 12),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          children: [
            InfoRow(
              icon: Icons.calendar_today_outlined,
              label: 'Hoy, ${DateFormats.shortDayLong(day)}',
            ),
            if (schedule?.startAt != null) ...[
              InfoRow(
                icon: Icons.schedule,
                label:
                    'Entrada programada: ${DateFormats.time(schedule!.startAt!)}',
              ),
              InfoRow(
                icon: Icons.timer_outlined,
                label: 'Tolerancia: ${schedule.toleranceMinutes} minutos',
              ),
              InfoRow(
                icon: Icons.info_outline,
                label: 'Límite: ${DateFormats.time(schedule.toleranceLimit!)}',
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      NeuFilledButton.icon(
        onPressed: () => context.push(AppRoutes.punchOf(PunchType.entry)),
        icon: const Icon(Icons.login),
        label: const Text('Registrar ahora'),
      ),
    ];
  }

  List<Widget> _exitReminder(AlertItem alert) {
    final schedule = ref.watch(todayAttendanceProvider).value?.schedule;
    final day = alert.relatedDate ?? DateTime.now();

    return [
      const SizedBox(height: 16),
      Center(
        child: Icon(Icons.access_time, size: 80, color: AppColors.primary),
      ),
      const SizedBox(height: 16),
      Text(
        'Aún no has registrado tu salida',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      Text(
        'Tu jornada de hoy sigue abierta. Recuerda registrar tu salida al '
        'finalizar tus actividades.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 16),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          children: [
            InfoRow(
              icon: Icons.calendar_today_outlined,
              label: 'Hoy, ${DateFormats.shortDayLong(day)}',
            ),
            if (schedule?.endAt != null)
              InfoRow(
                icon: Icons.schedule,
                label: 'Salida programada: ${DateFormats.time(schedule!.endAt!)}',
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      NeuFilledButton.icon(
        onPressed: () => context.push(AppRoutes.punchOf(PunchType.exit)),
        icon: const Icon(Icons.logout),
        label: const Text('Registrar salida'),
      ),
      const SizedBox(height: 12),
      NeuOutlinedButton.icon(
        onPressed: () {
          ref
              .read(exitReminderSnoozeProvider.notifier)
              .snooze(const Duration(minutes: 15));
          showAppSnack(context, 'Te lo recordaremos en 15 minutos');
          context.pop();
        },
        icon: const Icon(Icons.notifications_outlined),
        label: const Text('Recordarme más tarde'),
      ),
    ];
  }

  List<Widget> _incident(AlertItem alert) {
    final date = alert.relatedDate ?? alert.createdAt;
    return [
      _Banner(
        type: alert.type,
        title: 'Incidencia registrada',
        message: 'Se detectó un retardo en tu entrada.',
      ),
      const SizedBox(height: 12),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          children: [
            InfoRow(
              icon: Icons.calendar_today_outlined,
              label: 'Fecha',
              value: DateFormats.weekdayDayMonth(date),
            ),
            InfoRow(
              icon: Icons.schedule,
              label: 'Entrada registrada',
              value: alert.registeredAt == null
                  ? '--:--'
                  : DateFormats.time(alert.registeredAt!),
            ),
            InfoRow(
              icon: Icons.schedule,
              label: 'Entrada programada',
              value: alert.scheduledAt == null
                  ? '--:--'
                  : DateFormats.time(alert.scheduledAt!),
            ),
            InfoRow(
              icon: Icons.error_outline,
              iconColor: AppColors.danger,
              label: 'Retardo',
              trailing: StatusChip(
                label: '${alert.minutes} minutos',
                color: AppColors.danger,
                background: AppColors.dangerSoft,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: AppColors.primary, size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Es un cálculo preliminar. Si no estás de acuerdo, podrás '
                'indicarlo en la conformidad al cerrar el periodo.',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      NeuOutlinedButton.icon(
        onPressed: () => context.go(AppRoutes.schedule),
        icon: const Icon(Icons.calendar_month_outlined),
        label: const Text('Ver mi horario'),
      ),
    ];
  }

  List<Widget> _generic(AlertItem alert) => [
        _Banner(type: alert.type, title: alert.title, message: alert.message),
        if (alert.registeredAt != null) ...[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                InfoRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Fecha',
                  value: DateFormats.weekdayDayMonth(alert.registeredAt!),
                ),
                InfoRow(
                  icon: Icons.schedule,
                  label: 'Hora',
                  value: DateFormats.time(alert.registeredAt!),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (alert.type == AlertType.offlineQueue)
          NeuFilledButton.icon(
            onPressed: () async {
              await ref.read(punchControllerProvider.notifier).flush();
              if (!mounted) return;
              final left = ref.read(punchControllerProvider).queue.length;
              showAppSnack(
                context,
                left == 0 ? 'Checadas enviadas' : 'Aún sin conexión',
              );
            },
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text('Enviar ahora'),
          ),
        if (alert.type == AlertType.punchRejected)
          NeuFilledButton.icon(
            onPressed: () {
              ref.read(punchControllerProvider.notifier).clearRejections();
              context.push(AppRoutes.punch);
            },
            icon: const Icon(Icons.fingerprint),
            label: const Text('Checar de nuevo'),
          ),
        if (alert.type == AlertType.punchReview)
          NeuOutlinedButton.icon(
            onPressed: () => context.go(AppRoutes.schedule),
            icon: const Icon(Icons.calendar_month_outlined),
            label: const Text('Ver mi horario'),
          ),
        if (alert.type == AlertType.conformity)
          NeuFilledButton.icon(
            onPressed: () => context.go(AppRoutes.summary),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Revisar periodo'),
          ),
      ];
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.type,
    required this.title,
    required this.message,
    this.centered = false,
  });

  final AlertType type;
  final String title;
  final String message;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final style = alertStyle(type);
    final text = Column(
      crossAxisAlignment:
          centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          title,
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          message,
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: centered
          ? Column(
              children: [
                Icon(style.icon, color: style.color, size: 36),
                const SizedBox(height: 8),
                text,
              ],
            )
          : Row(
              children: [
                Icon(style.icon, color: style.color, size: 32),
                const SizedBox(width: 14),
                Expanded(child: text),
              ],
            ),
    );
  }
}
