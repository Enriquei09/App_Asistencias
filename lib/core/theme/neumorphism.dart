import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Utilidades del estilo neumórfico (relieve suave) y de sus animaciones.
abstract final class Neu {
  static const double radius = 20;

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration medium = Duration(milliseconds: 280);

  /// Sombras de una pieza en relieve. `depth` 1 = normal, ~0.3 = presionada.
  static List<BoxShadow> raised({double depth = 1}) => [
        BoxShadow(
          color: AppColors.shadowDark,
          offset: Offset(6 * depth, 6 * depth),
          blurRadius: 14 * depth,
        ),
        BoxShadow(
          color: AppColors.shadowLight,
          offset: Offset(-6 * depth, -6 * depth),
          blurRadius: 14 * depth,
        ),
      ];

  /// Pinta el relieve hundido (sombra interior) dentro de [rrect].
  static void paintInset(Canvas canvas, RRect rrect, {double depth = 1}) {
    final blur = MaskFilter.blur(BlurStyle.normal, 5 * depth);
    final big = Path()..addRect(rrect.outerRect.inflate(40));
    Path hole(Offset shift) => Path.combine(
          PathOperation.difference,
          big,
          Path()..addRRect(rrect.shift(shift)),
        );

    canvas
      ..save()
      ..clipRRect(rrect)
      ..drawPath(
        hole(Offset(4 * depth, 4 * depth)),
        Paint()
          ..color = AppColors.shadowDark
          ..maskFilter = blur,
      )
      ..drawPath(
        hole(Offset(-4 * depth, -4 * depth)),
        Paint()
          ..color = AppColors.shadowLight
          ..maskFilter = blur,
      )
      ..restore();
  }

  /// ¿El usuario pidió reducir las animaciones?
  static bool reduceMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

// ---------------------------------------------------------------------------
// Superficie en relieve (con animación al presionar)
// ---------------------------------------------------------------------------

/// Pieza en relieve. Si tiene [onTap], se hunde y se encoge al presionarla.
class NeuSurface extends StatefulWidget {
  const NeuSurface({
    super.key,
    this.child,
    this.padding,
    this.onTap,
    this.color,
    this.gradient,
    this.borderColor,
    this.radius = Neu.radius,
    this.depth = 1,
    this.shape = BoxShape.rectangle,
    this.constraints,
  });

  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final double radius;
  final double depth;
  final BoxShape shape;
  final BoxConstraints? constraints;

  @override
  State<NeuSurface> createState() => _NeuSurfaceState();
}

class _NeuSurfaceState extends State<NeuSurface> {
  bool _pressed = false;

  void _set(bool value) {
    if (widget.onTap == null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final tappable = widget.onTap != null;
    final pressed = _pressed && tappable;
    final isCircle = widget.shape == BoxShape.circle;

    Widget surface = AnimatedContainer(
      duration: Neu.fast,
      curve: Curves.easeOut,
      padding: widget.padding,
      constraints: widget.constraints,
      decoration: BoxDecoration(
        color: widget.gradient == null ? (widget.color ?? AppColors.surface) : null,
        gradient: widget.gradient,
        shape: widget.shape,
        borderRadius: isCircle ? null : BorderRadius.circular(widget.radius),
        border: widget.borderColor == null
            ? null
            : Border.all(color: widget.borderColor!),
        boxShadow: Neu.raised(depth: widget.depth * (pressed ? 0.3 : 1)),
      ),
      // Material transparente: los ListTile / InkWell del contenido lo necesitan.
      child: widget.child == null
          ? null
          : Material(type: MaterialType.transparency, child: widget.child),
    );

    if (!tappable) return surface;

    surface = AnimatedScale(
      scale: pressed ? 0.975 : 1,
      duration: Neu.fast,
      curve: Curves.easeOut,
      child: surface,
    );

    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: surface,
      ),
    );
  }
}

/// Pieza hundida (pistas de pestañas, contenedores de datos).
class NeuInset extends StatelessWidget {
  const NeuInset({
    super.key,
    this.child,
    this.padding,
    this.radius = 16,
    this.color,
  });

  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _InsetPainter(radius: radius, color: color ?? AppColors.inset),
      child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
    );
  }
}

class _InsetPainter extends CustomPainter {
  const _InsetPainter({required this.radius, required this.color});

  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas.drawRRect(rrect, Paint()..color = color);
    Neu.paintInset(canvas, rrect);
  }

  @override
  bool shouldRepaint(_InsetPainter old) =>
      old.radius != radius || old.color != color;
}

/// Borde de los campos de texto: los deja hundidos.
class NeuInsetBorder extends InputBorder {
  const NeuInsetBorder({this.radius = 16, super.borderSide = BorderSide.none});

  final double radius;

  @override
  bool get isOutline => true;

  @override
  InputBorder copyWith({BorderSide? borderSide}) =>
      NeuInsetBorder(radius: radius, borderSide: borderSide ?? this.borderSide);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  ShapeBorder scale(double t) =>
      NeuInsetBorder(radius: radius * t, borderSide: borderSide.scale(t));

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    Neu.paintInset(canvas, rrect);
    if (borderSide.style != BorderStyle.none && borderSide.width > 0) {
      canvas.drawRRect(
        rrect.deflate(borderSide.width / 2),
        borderSide.toPaint(),
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Botones
// ---------------------------------------------------------------------------

/// Botón principal: azul, en relieve, con animación al presionar.
class NeuFilledButton extends StatelessWidget {
  const NeuFilledButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.compact = false,
  });

  NeuFilledButton.icon({
    super.key,
    required this.onPressed,
    required Widget icon,
    required Widget label,
    this.compact = false,
  }) : child = _IconLabel(icon: icon, label: label);

  final VoidCallback? onPressed;
  final Widget child;
  final bool compact;

  @override
  Widget build(BuildContext context) => _NeuButton(
        onPressed: onPressed,
        compact: compact,
        foreground: Colors.white,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryLight, AppColors.primaryDark],
        ),
        child: child,
      );
}

/// Botón secundario: mismo color del fondo, en relieve.
class NeuOutlinedButton extends StatelessWidget {
  const NeuOutlinedButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.compact = false,
  });

  NeuOutlinedButton.icon({
    super.key,
    required this.onPressed,
    required Widget icon,
    required Widget label,
    this.compact = false,
  }) : child = _IconLabel(icon: icon, label: label);

  final VoidCallback? onPressed;
  final Widget child;
  final bool compact;

  @override
  Widget build(BuildContext context) => _NeuButton(
        onPressed: onPressed,
        compact: compact,
        foreground: AppColors.textPrimary,
        child: child,
      );
}

class _IconLabel extends StatelessWidget {
  const _IconLabel({required this.icon, required this.label});

  final Widget icon;
  final Widget label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [icon, const SizedBox(width: 8), Flexible(child: label)],
      );
}

class _NeuButton extends StatelessWidget {
  const _NeuButton({
    required this.onPressed,
    required this.compact,
    required this.foreground,
    required this.child,
    this.gradient,
  });

  final VoidCallback? onPressed;
  final bool compact;
  final Color foreground;
  final Gradient? gradient;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final content = IconTheme(
      data: IconThemeData(color: foreground, size: 20),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: foreground,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        textAlign: TextAlign.center,
        child: child,
      ),
    );

    return AnimatedOpacity(
      duration: Neu.medium,
      opacity: enabled ? 1 : 0.5,
      child: NeuSurface(
        onTap: onPressed,
        gradient: gradient,
        radius: 16,
        depth: enabled ? 0.8 : 0.35,
        constraints: BoxConstraints(
          minWidth: compact ? 0 : double.infinity,
          minHeight: compact ? 44 : 52,
        ),
        padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 16),
        child: Center(widthFactor: 1, child: content),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Animaciones
// ---------------------------------------------------------------------------

/// Aparece con fundido y un pequeño desplazamiento hacia arriba.
/// [delay] sirve para escalonar varios elementos.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 450),
    this.offset = const Offset(0, 18),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    final total = widget.delay + widget.duration;
    _controller = AnimationController(vsync: this, duration: total);
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        widget.delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: Curves.easeOutCubic,
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Neu.reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: widget.offset * (1 - _curve.value),
          child: child,
        ),
      ),
    );
  }
}

/// Transición entre pantallas: fundido con un leve deslizamiento lateral.
class NeuPageTransitionsBuilder extends PageTransitionsBuilder {
  const NeuPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0.06, 0), end: Offset.zero)
            .animate(curved),
        child: child,
      ),
    );
  }
}
