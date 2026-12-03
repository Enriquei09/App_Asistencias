import 'package:flutter/material.dart';

/// Un conjunto completo de colores (claro u oscuro).
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.primary,
    required this.primarySoft,
    required this.background,
    required this.inset,
    required this.shadowLight,
    required this.shadowDark,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.muted,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.warningBorder,
    required this.warningTint,
    required this.amber,
    required this.danger,
    required this.dangerSoft,
    required this.dangerTint,
    required this.glassHighlight,
    required this.glassBorder,
  });

  final Brightness brightness;
  final Color primary;
  final Color primarySoft;
  final Color background;
  final Color inset;
  final Color shadowLight;
  final Color shadowDark;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color muted;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color warningBorder;
  final Color warningTint;

  /// Texto ámbar legible sobre [warningSoft].
  final Color amber;
  final Color danger;
  final Color dangerSoft;
  final Color dangerTint;

  /// Opacidad del brillo y del borde de la lente de cristal de la barra.
  final double glassHighlight;
  final double glassBorder;

  static const light = AppPalette(
    brightness: Brightness.light,
    primary: Color(0xFF3D5AFE),
    primarySoft: Color(0xFFDCE3FF),
    background: Color(0xFFE6EBF2),
    inset: Color(0xFFDFE5EE),
    shadowLight: Color(0xFFFFFFFF),
    shadowDark: Color(0xFFB4BFD0),
    border: Color(0xFFD2D9E5),
    textPrimary: Color(0xFF1F2937),
    textSecondary: Color(0xFF59647A),
    muted: Color(0xFFD9E0EA),
    success: Color(0xFF15803D),
    successSoft: Color(0xFFD7F0E0),
    warning: Color(0xFFF59E0B),
    warningSoft: Color(0xFFFBEBCB),
    warningBorder: Color(0xFFFBE3B0),
    warningTint: Color(0xFFFFE9B5),
    amber: Color(0xFFB45309),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0xFFF8DADA),
    dangerTint: Color(0xFFFBD5D5),
    glassHighlight: 0.78,
    glassBorder: 0.9,
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    primary: Color(0xFF8EA0FF),
    primarySoft: Color(0xFF2E3664),
    background: Color(0xFF2A2E37),
    inset: Color(0xFF252932),
    shadowLight: Color(0xFF383D49),
    shadowDark: Color(0xFF1B1E24),
    border: Color(0xFF3A404D),
    textPrimary: Color(0xFFE8ECF4),
    textSecondary: Color(0xFFA3ACBE),
    muted: Color(0xFF343944),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF1E3B2B),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF45381A),
    warningBorder: Color(0xFF6B5522),
    warningTint: Color(0xFF5A4620),
    amber: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF4A2528),
    dangerTint: Color(0xFF5C2A2D),
    glassHighlight: 0.26,
    glassBorder: 0.32,
  );
}

/// Paleta neumórfica. Fondo y superficie son el mismo color y la profundidad
/// la dan las sombras (clara arriba-izquierda, oscura abajo-derecha).
///
/// Los colores son getters que leen la paleta activa: `App` la cambia cuando el
/// sistema pasa a modo claro u oscuro.
abstract final class AppColors {
  static AppPalette _p = AppPalette.light;

  static Brightness get brightness => _p.brightness;
  static bool get isDark => _p.brightness == Brightness.dark;

  /// Activa la paleta del modo indicado.
  static void use(Brightness brightness) {
    _p = brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
  }

  // El azul de los botones es el mismo en ambos modos: así el texto blanco
  // siempre tiene contraste.
  static const Color primaryLight = Color(0xFF5B74FF);
  static const Color primaryDark = Color(0xFF2A3FC9);

  static Color get primary => _p.primary;
  static Color get primarySoft => _p.primarySoft;

  static Color get background => _p.background;
  static Color get surface => _p.background;
  static Color get inset => _p.inset;

  static Color get shadowLight => _p.shadowLight;
  static Color get shadowDark => _p.shadowDark;

  static Color get border => _p.border;
  static Color get textPrimary => _p.textPrimary;
  static Color get textSecondary => _p.textSecondary;
  static Color get muted => _p.muted;

  static Color get success => _p.success;
  static Color get successSoft => _p.successSoft;
  static Color get warning => _p.warning;
  static Color get warningSoft => _p.warningSoft;
  static Color get warningBorder => _p.warningBorder;
  static Color get warningTint => _p.warningTint;
  static Color get amber => _p.amber;
  static Color get danger => _p.danger;
  static Color get dangerSoft => _p.dangerSoft;
  static Color get dangerTint => _p.dangerTint;
  static Color get info => _p.primary;
  static Color get infoSoft => _p.primarySoft;

  static double get glassHighlight => _p.glassHighlight;
  static double get glassBorder => _p.glassBorder;
}
