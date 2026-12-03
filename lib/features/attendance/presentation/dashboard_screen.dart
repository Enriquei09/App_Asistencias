import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formats.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/status_chip.dart';
import '../../alerts/application/alerts_providers.dart';
import '../../auth/application/auth_controller.dart';
import '../../requests/domain/leave_request.dart';
import '../application/attendance_providers.dart';
import '../domain/attendance_models.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _greeting(DateTime now) {
    if (now.hour < 12) return 'Buenos días,';
    if (now.hour < 19) return 'Buenas tardes,';
    return 'Buenas noches,';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final profile = auth.profile;
    final todayAsync = ref.watch(todayAttendanceProvider);
    final today = todayAsync.value;
    final queue = ref.watch(punchControllerProvider);
    final unread = ref.watch(unreadAlertsCountProvider);
    final loadFailed = ref
        .watch(monthAttendanceProvider(monthKey(DateTime.now())))
        .hasError;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(punchControllerProvider.notifier).flush();
            ref.invalidate(monthAttendanceProvider(monthKey(DateTime.now())));
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Row(
                children: [
                  PopupMenuButton<String>(
                    tooltip: 'Cuenta',
                    offset: const Offset(0, 48),
                    onSelected: (_) =>
                        ref.read(authControllerProvider.notifier).signOut(),
                    itemBuilder: (_) => [
                      if (profile?.employee != null)
                        PopupMenuItem(
                          enabled: false,
                          child: Text(
                            '${profile!.employee!.position}\n'
                            'No. ${profile.employee!.employeeNumber}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'logout',
                        child: Text('Cerrar sesión'),
                      ),
                    ],
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.primarySoft,
                      child: Text(
                        profile?.initials ?? '',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _greeting(DateTime.now()),
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          profile?.displayName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Alertas',
                    onPressed: () => context.go(AppRoutes.alerts),
                    icon: Badge(
                      isLabelVisible: unread > 0,
                      smallSize: 9,
                      child: const Icon(Icons.notifications_outlined),
                    ),
                  ),
                ],
              ),
              if (auth.offline || loadFailed) ...[
                const SizedBox(height: 12),
                const _Banner(
                  icon: Icons.cloud_off,
                  color: Color(0xFFB45309),
                  background: AppColors.warningSoft,
                  text: 'Sin conexión con el servidor. Puedes checar; tus '
                      'checadas se enviarán al recuperar la conexión.',
                ),
              ],
              for (final (punch, result) in queue.rejections) ...[
                const SizedBox(height: 12),
                _Banner(
                  icon: Icons.error_outline,
                  color: AppColors.danger,
                  background: AppColors.dangerSoft,
                  text: 'Tu ${punch.type.label.toLowerCase()} de las '
                      '${DateFormats.time(punch.deviceTime)} no se registró: '
                      '${result.reasonLabel}.',
                  onClose: () => ref
                      .read(punchControllerProvider.notifier)
                      .clearRejections(),
                ),
              ],
              const SizedBox(height: 16),
              _ClockCard(today: today, profileCenter: profile?.employee?.workCenter),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: today?.hasEntry ?? false
                    ? null
                    : () => context.push(AppRoutes.punchOf(PunchType.entry)),
                icon: const Icon(Icons.login),
                label: const Text('Registrar entrada'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: !(today?.hasEntry ?? false) || (today?.hasExit ?? false)
                    ? null
                    : () => context.push(AppRoutes.punchOf(PunchType.exit)),
                icon: const Icon(Icons.logout),
                label: const Text('Registrar salida'),
              ),
              const SizedBox(height: 16),
              _TodayRecordCard(today: today, sending: queue.isSending),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.event_note_outlined,
                      label: 'Vacaciones',
                      onTap: () =>
                          context.go(AppRoutes.requestsOf(RequestType.vacation)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.location_on_outlined,
                      label: 'Checar en campo',
                      onTap: () => context.push(AppRoutes.punch),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.fact_check_outlined,
                      label: 'Conformidad',
                      onTap: () => context.go(AppRoutes.summary),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
    this.onClose,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String text;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
          if (onClose != null)
            IconButton(
              tooltip: 'Cerrar',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 18),
              onPressed: onClose,
            ),
        ],
      ),
    );
  }
}

class _ClockCard extends StatefulWidget {
  const _ClockCard({required this.today, this.profileCenter});

  final TodayAttendance? today;
  final String? profileCenter;

  @override
  State<_ClockCard> createState() => _ClockCardState();
}

class _ClockCardState extends State<_ClockCard> {
  late DateTime _now = DateTime.now();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      final now = DateTime.now();
      if (now.minute != _now.minute) setState(() => _now = now);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    final schedule = today?.schedule;

    final (label, color, bg) = switch (today) {
      null => ('Cargando…', AppColors.textSecondary, AppColors.muted),
      TodayAttendance(hasExit: true) =>
        ('Jornada finalizada', AppColors.success, AppColors.successSoft),
      TodayAttendance(hasEntry: true) =>
        ('En jornada', AppColors.primary, AppColors.primarySoft),
      _ when schedule != null && !schedule.isWorkday =>
        ('Día de descanso', AppColors.textSecondary, AppColors.muted),
      _ => ('Entrada pendiente', const Color(0xFFB45309), AppColors.warningSoft),
    };

    final shiftText = switch (schedule) {
      null => 'Turno no disponible',
      ScheduleDay(assigned: false) => 'Sin horario asignado',
      ScheduleDay(isWorkday: false) => 'Descanso',
      final s => 'Turno: ${DateFormats.timeOfDay(s.start!)} – '
          '${DateFormats.timeOfDay(s.end!)}',
    };
    final place = schedule?.commission ?? widget.profileCenter;

    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: Column(
        children: [
          Text(
            DateFormats.longDay(_now),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            DateFormats.time(_now),
            style: const TextStyle(
              fontSize: 44,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          StatusChip(
            label: label,
            color: color,
            background: bg,
            icon: Icons.schedule,
          ),
          const SizedBox(height: 14),
          _IconText(icon: Icons.calendar_today_outlined, text: shiftText),
          if (place != null && place.isNotEmpty) ...[
            const SizedBox(height: 6),
            _IconText(icon: Icons.location_on_outlined, text: place),
          ],
        ],
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Flexible(child: Text(text, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}

class _TodayRecordCard extends StatelessWidget {
  const _TodayRecordCard({required this.today, required this.sending});

  final TodayAttendance? today;
  final bool sending;

  @override
  Widget build(BuildContext context) {
    final t = today;
    final (label, color, bg) = switch (t) {
      TodayAttendance(hasQueued: true) => (
          sending ? 'Enviando…' : 'Pendiente de envío',
          const Color(0xFFB45309),
          AppColors.warningSoft,
        ),
      TodayAttendance(day: AttendanceDay(hasPunchInReview: true)) =>
        ('En revisión', const Color(0xFFB45309), AppColors.warningSoft),
      TodayAttendance(day: AttendanceDay(status: DayStatus.late)) =>
        ('Retardo', AppColors.danger, AppColors.dangerSoft),
      TodayAttendance(hasExit: true) =>
        ('Completo', AppColors.success, AppColors.successSoft),
      TodayAttendance(hasEntry: true) =>
        ('En curso', AppColors.primary, AppColors.primarySoft),
      _ => ('Sin registrar', AppColors.textSecondary, AppColors.muted),
    };

    Widget row(String l, Widget v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
              v,
            ],
          ),
        );

    String time(DateTime? d) => d == null ? '--:--' : DateFormats.time(d);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Registro de hoy', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          row('Entrada', Text(time(t?.entryTime))),
          row('Salida', Text(time(t?.exitTime))),
          row('Estado', StatusChip(label: label, color: color, background: bg)),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      child: SizedBox(
        height: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 12, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}
