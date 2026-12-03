import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formats.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/icon_box.dart';
import '../../../shared/widgets/pill_tabs.dart';
import '../../attendance/application/attendance_providers.dart';
import '../../attendance/application/conformity_providers.dart';
import '../application/alerts_providers.dart';
import '../domain/alert_models.dart';
import 'alert_style.dart';

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  int _tab = 0; // 0 Todas, 1 Pendientes, 2 Historial

  @override
  Widget build(BuildContext context) {
    final alertsAsync = ref.watch(alertsProvider);
    final all = alertsAsync.value ?? const <AlertItem>[];
    final pendingCount = all.where((a) => a.isPending).length;

    final filtered = switch (_tab) {
      1 => all.where((a) => a.isPending).toList(),
      2 => all.where((a) => !a.isPending).toList(),
      _ => all,
    };

    return Scaffold(
      appBar: AppBar(
        leading: const Icon(Icons.notifications_outlined),
        titleSpacing: 0,
        title: const Text('Alertas'),
        actions: [
          IconButton(
            tooltip: 'Configuración de alertas',
            icon: const Icon(Icons.tune),
            onPressed: () => context.go(AppRoutes.alertSettings),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: PillTabs(
              labels: const ['Todas', 'Pendientes', 'Historial'],
              selectedIndex: _tab,
              badges: {1: pendingCount},
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: alertsAsync.isLoading && all.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? const EmptyState(
                        icon: Icons.notifications_active_outlined,
                        title: 'No tienes alertas pendientes',
                        message:
                            'Tu registro de jornada está al día.\nTe avisaremos aquí si hay '
                            'algún recordatorio o incidencia.',
                      )
                    : RefreshIndicator(
                        onRefresh: () async {
                          await ref.read(punchControllerProvider.notifier).flush();
                          ref.invalidate(conformitiesProvider);
                          ref.invalidate(
                            monthAttendanceProvider(monthKey(DateTime.now())),
                          );
                        },
                        child: _GroupedList(alerts: filtered),
                      ),
          ),
        ],
      ),
    );
  }
}

class _GroupedList extends ConsumerWidget {
  const _GroupedList({required this.alerts});

  final List<AlertItem> alerts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateUtils.dateOnly(DateTime.now());
    String group(AlertItem a) {
      final diff = today.difference(DateUtils.dateOnly(a.createdAt)).inDays;
      if (diff <= 0) return 'Hoy';
      if (diff < 7) return 'Esta semana';
      return 'Anteriores';
    }

    final children = <Widget>[];
    String? current;
    for (final a in alerts) {
      final g = group(a);
      if (g != current) {
        current = g;
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
          child: Text(
            g,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ));
      }
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _AlertTile(
          alert: a,
          onTap: () {
            // Algunas alertas llevan directo a la pantalla donde se resuelven.
            final direct = switch (a.type) {
              AlertType.conformity => AppRoutes.summary,
              _ => null,
            };
            if (direct != null) {
              ref.read(alertReadIdsProvider.notifier).markAsRead(a.id);
              context.go(direct);
            } else {
              context.go(AppRoutes.alertDetail(a.id));
            }
          },
        ),
      ));
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: children,
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.alert, required this.onTap});

  final AlertItem alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = alertStyle(alert.type);
    final highlighted = alert.isPending && alert.type == AlertType.lateEntry;

    return AppCard(
      onTap: onTap,
      color: highlighted ? AppColors.warningSoft : AppColors.surface,
      borderColor: highlighted ? const Color(0xFFFBE3B0) : AppColors.border,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBox(
            icon: style.icon,
            color: style.color,
            background: highlighted ? Colors.white : style.background,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        alert.title,
                        style: TextStyle(
                          fontWeight:
                              alert.isRead ? FontWeight.w600 : FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      DateFormats.relative(alert.createdAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  alert.message,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 4, top: 10),
            child: Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
