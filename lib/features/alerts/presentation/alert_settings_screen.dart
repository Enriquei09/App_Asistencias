import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_card.dart';
import '../application/alerts_providers.dart';

class AlertSettingsScreen extends ConsumerWidget {
  const AlertSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(alertSettingsProvider);
    final ctrl = ref.read(alertSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Configuración de alertas')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          const _SectionHeader(
            title: 'Recordatorios de jornada',
            subtitle: 'Elige qué alertas quieres recibir.',
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SwitchRow(
                  icon: Icons.notifications_outlined,
                  title: 'Aviso 15 min antes de mi entrada',
                  subtitle: 'Recordatorio para registrar tu entrada.',
                  value: s.beforeEntry,
                  onChanged: (v) => ctrl.update((x) => x.copyWith(beforeEntry: v)),
                ),
                const Divider(),
                _SwitchRow(
                  icon: Icons.schedule,
                  title: 'Aviso al vencer la tolerancia',
                  subtitle: 'Te avisa si aún no has registrado tu entrada.',
                  value: s.toleranceExpired,
                  onChanged: (v) =>
                      ctrl.update((x) => x.copyWith(toleranceExpired: v)),
                ),
                const Divider(),
                _SwitchRow(
                  icon: Icons.logout,
                  title: 'Recordatorio de salida',
                  subtitle:
                      'Te recuerda registrar tu salida al finalizar la jornada.',
                  value: s.exitReminder,
                  onChanged: (v) =>
                      ctrl.update((x) => x.copyWith(exitReminder: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Las alertas se muestran dentro de la app. Las notificaciones push '
            'y por correo se habilitarán cuando el servidor las envíe.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      secondary: Icon(icon, color: AppColors.textPrimary),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: const TextStyle(fontSize: 12)),
    );
  }
}
