import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/neumorphism.dart';

class GlassNavItem {
  const GlassNavItem(this.icon, this.selectedIcon, this.label, {this.badge = false});

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool badge;
}

/// Barra de navegación neumórfica (base en relieve) con una "lente de cristal"
/// al estilo de Apple: una sola pieza translúcida que se desliza entre las
/// pestañas con física de resorte, se estira con la velocidad, se infla al
/// presionarla y se puede arrastrar con el dedo.
class GlassNavBar extends StatefulWidget {
  const GlassNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
  });

  final List<GlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  State<GlassNavBar> createState() => _GlassNavBarState();
}

class _GlassNavBarState extends State<GlassNavBar>
    with SingleTickerProviderStateMixin {
  static const _spring = SpringDescription(mass: 1, stiffness: 240, damping: 19);
  static const double _itemHeight = 62;

  // Posición de la lente en "unidades de pestaña" (0 = primera, n-1 = última).
  late final AnimationController _pos = AnimationController.unbounded(
    vsync: this,
    value: widget.currentIndex.toDouble(),
  );

  bool _down = false;
  bool _dragging = false;

  int get _n => widget.items.length;

  @override
  void didUpdateWidget(GlassNavBar old) {
    super.didUpdateWidget(old);
    if (old.currentIndex != widget.currentIndex && !_dragging) {
      _glideTo(widget.currentIndex);
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _glideTo(int index) {
    if (Neu.reduceMotion(context)) {
      _pos.value = index.toDouble();
      return;
    }
    _pos.animateWith(
      SpringSimulation(_spring, _pos.value, index.toDouble(), _pos.velocity),
    );
  }

  void _select(int index) {
    // El resorte arranca ya: no espera a que el router confirme el cambio.
    _glideTo(index);
    widget.onSelected(index);
  }

  void _dragUpdate(double dx, double itemWidth) {
    _pos.stop();
    _pos.value = (dx / itemWidth - 0.5).clamp(0.0, _n - 1.0);
  }

  void _dragEnd() {
    _dragging = false;
    setState(() => _down = false);
    _select(_pos.value.round().clamp(0, _n - 1));
  }

  @override
  Widget build(BuildContext context) {
    return NeuSurface(
      radius: 30,
      depth: 0.9,
      padding: const EdgeInsets.all(6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / _n;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _down = true),
            onTapUp: (_) => setState(() => _down = false),
            onTapCancel: () => setState(() => _down = false),
            onHorizontalDragStart: (d) {
              _dragging = true;
              setState(() => _down = true);
              _dragUpdate(d.localPosition.dx, itemWidth);
            },
            onHorizontalDragUpdate: (d) =>
                _dragUpdate(d.localPosition.dx, itemWidth),
            onHorizontalDragEnd: (_) => _dragEnd(),
            onHorizontalDragCancel: _dragEnd,
            child: SizedBox(
              height: _itemHeight,
              child: AnimatedBuilder(
                animation: _pos,
                builder: (context, _) {
                  final pos = _pos.value;
                  // Cuanto más rápido se mueve, más se estira y se aplana.
                  final stretch = (_pos.velocity.abs() * 0.045).clamp(0.0, 0.5);
                  final lensWidth = (itemWidth - 6) * (1 + stretch);
                  final lensHeight = _itemHeight * (1 - stretch * 0.18);
                  final left = pos * itemWidth + (itemWidth - lensWidth) / 2;

                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: left,
                        top: (_itemHeight - lensHeight) / 2,
                        width: lensWidth,
                        height: lensHeight,
                        child: AnimatedScale(
                          scale: _down ? 1.1 : 1,
                          duration: Neu.medium,
                          curve: Curves.easeOutBack,
                          child: const _GlassLens(),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < _n; i++)
                            Expanded(
                              child: _GlassItem(
                                item: widget.items[i],
                                // 1 cuando la lente está justo encima.
                                focus: (1 - (pos - i).abs()).clamp(0.0, 1.0),
                                selected: i == widget.currentIndex,
                                onTap: () => _select(i),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

/// La pieza de cristal: translúcida, con borde luminoso y un brillo especular.
class _GlassLens extends StatelessWidget {
  const _GlassLens();

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(26);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowDark.withValues(alpha: 0.55),
            offset: const Offset(3, 4),
            blurRadius: 9,
          ),
          BoxShadow(
            color: AppColors.shadowLight.withValues(alpha: 0.9),
            offset: const Offset(-3, -3),
            blurRadius: 8,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: AppColors.glassHighlight),
                  AppColors.primary.withValues(alpha: AppColors.isDark ? 0.18 : 0.10),
                  Colors.white.withValues(alpha: AppColors.glassHighlight * 0.38),
                ],
                stops: const [0, 0.55, 1],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: AppColors.glassBorder),
                width: 1.2,
              ),
            ),
            // Brillo especular en el borde superior, como el vidrio líquido.
            child: Align(
              alignment: Alignment.topCenter,
              child: FractionallySizedBox(
                widthFactor: 0.62,
                heightFactor: 0.2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: AppColors.glassHighlight + 0.07),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassItem extends StatelessWidget {
  const _GlassItem({
    required this.item,
    required this.focus,
    required this.selected,
    required this.onTap,
  });

  final GlassNavItem item;
  final double focus;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // El color y el tamaño siguen a la lente en cada fotograma.
    final color = Color.lerp(AppColors.textSecondary, AppColors.primary, focus)!;

    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.scale(
              scale: 1 + 0.22 * focus,
              child: Badge(
                isLabelVisible: item.badge,
                smallSize: 8,
                child: Icon(
                  focus > 0.5 ? item.selectedIcon : item.icon,
                  size: 24,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: focus > 0.5 ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
