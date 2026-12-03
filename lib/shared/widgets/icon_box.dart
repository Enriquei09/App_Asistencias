import 'package:flutter/material.dart';

import '../../core/theme/neumorphism.dart';

/// Ícono dentro de una pieza en relieve. [background] se conserva por
/// compatibilidad: en el estilo neumórfico la pieza toma el color del fondo.
class IconBox extends StatelessWidget {
  const IconBox({
    super.key,
    required this.icon,
    required this.color,
    this.background,
    this.size = 40,
  });

  final IconData icon;
  final Color color;
  final Color? background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: NeuSurface(
        radius: size * 0.32,
        depth: 0.45,
        child: Icon(icon, color: color, size: size * 0.52),
      ),
    );
  }
}
