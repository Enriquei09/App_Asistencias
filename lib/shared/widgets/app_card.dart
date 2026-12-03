import 'package:flutter/material.dart';

import '../../core/theme/neumorphism.dart';

/// Tarjeta en relieve neumórfico, usada en casi todas las pantallas.
/// Aparece con una animación de entrada y, si tiene [onTap], se hunde al tocarla.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
    this.animate = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  /// Borde opcional, para resaltar una tarjeta (por ejemplo una alerta nueva).
  final Color? borderColor;

  /// Desactívalo si la tarjeta se reconstruye con frecuencia.
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final card = NeuSurface(
      onTap: onTap,
      color: color,
      borderColor: borderColor,
      padding: padding,
      child: child,
    );
    return animate ? FadeSlideIn(child: card) : card;
  }
}
