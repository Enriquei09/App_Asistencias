import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/neumorphism.dart';
import '../../features/alerts/application/alerts_providers.dart';
import 'glass_nav_bar.dart';

/// Contenedor con la barra de navegación inferior de 5 secciones.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: 1,
  );
  late final Animation<double> _curve =
      CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic);

  @override
  void didUpdateWidget(MainShell old) {
    super.didUpdateWidget(old);
    if (old.shell.currentIndex != widget.shell.currentIndex) {
      _enter.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadAlertsCountProvider);
    final shell = widget.shell;

    // Al cambiar de sección, el contenido entra con un fundido y un leve
    // ascenso (sin reconstruir las secciones, para conservar su estado).
    final body = Neu.reduceMotion(context)
        ? shell
        : AnimatedBuilder(
            animation: _curve,
            child: shell,
            builder: (context, child) => Opacity(
              opacity: 0.35 + 0.65 * _curve.value,
              child: Transform.translate(
                offset: Offset(0, 14 * (1 - _curve.value)),
                child: child,
              ),
            ),
          );

    const items = [
      GlassNavItem(Icons.home_outlined, Icons.home, 'Inicio'),
      GlassNavItem(
        Icons.calendar_today_outlined,
        Icons.calendar_today,
        'Horario',
      ),
      GlassNavItem(Icons.bar_chart_outlined, Icons.bar_chart, 'Resumen'),
      GlassNavItem(
        Icons.description_outlined,
        Icons.description,
        'Solicitudes',
      ),
    ];

    return Scaffold(
      body: body,
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: GlassNavBar(
            currentIndex: shell.currentIndex,
            onSelected: (i) =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
            items: [
              ...items,
              GlassNavItem(
                Icons.notifications_outlined,
                Icons.notifications,
                'Alertas',
                badge: unread > 0,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
