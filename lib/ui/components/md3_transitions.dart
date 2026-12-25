// Flutter imports:
import 'package:flutter/material.dart';

/// Canonical Hero tag for a book cover flying between list and detail page.
String bookCoverHeroTag(String key) => 'book-cover::$key';

/// Canonical Hero tag for a book title flying between list and detail page.
String bookTitleHeroTag(String key) => 'book-title::$key';

/// Wraps [child] in a [Hero] when [tag] is provided and motion is enabled.
/// Uses a transparent [Material] during flight so text styles never show
/// debug yellow underlines while morphing between routes.
Widget maybeBookHero({
  required String? tag,
  required bool noMotion,
  required Widget child,
}) {
  if (tag == null || tag.isEmpty || noMotion) return child;
  return Hero(
    tag: tag,
    flightShuttleBuilder: (
      flightContext,
      animation,
      flightDirection,
      fromHeroContext,
      toHeroContext,
    ) {
      final Widget target = flightDirection == HeroFlightDirection.push
          ? toHeroContext.widget
          : fromHeroContext.widget;
      return Material(
        type: MaterialType.transparency,
        child: target,
      );
    },
    child: Material(
      type: MaterialType.transparency,
      child: child,
    ),
  );
}

/// Material 3 Expressive detail route: smooth fade-through + subtle zoom
/// (`0.96 -> 1.0`) that pairs seamlessly with [Hero] cover/title transitions.
/// Falls back to an instant zero-duration route when [noMotion] is enabled
/// (E-Ink or Reduced Motion).
Route<T> md3DetailPageRoute<T>({
  required WidgetBuilder builder,
  required bool noMotion,
}) {
  if (noMotion) {
    return PageRouteBuilder<T>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (context, _, __) => builder(context),
    );
  }
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, _, __) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final scale = Tween<double>(begin: 0.96, end: 1.0).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: scale,
          child: child,
        ),
      );
    },
  );
}

/// Material 3 Expressive list-switch transition: single-tree entrance slide +
/// fade whenever [switchKey] changes. Avoids keeping two simultaneous scroll
/// trees alive (which would conflict on shared [ScrollController] or [Hero]
/// tags) while still delivering crisp 220ms MD3E motion.
class Md3ListSwitcher extends StatefulWidget {
  const Md3ListSwitcher({
    super.key,
    required this.switchKey,
    required this.child,
    required this.noMotion,
    this.horizontal = false,
  });

  final Object? switchKey;
  final Widget child;
  final bool noMotion;
  final bool horizontal;

  @override
  State<Md3ListSwitcher> createState() => _Md3ListSwitcherState();
}

class _Md3ListSwitcherState extends State<Md3ListSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1.0,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _fade = Tween<double>(begin: 0.25, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: widget.horizontal
          ? const Offset(0.04, 0)
          : const Offset(0, 0.025),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didUpdateWidget(covariant Md3ListSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.noMotion && oldWidget.switchKey != widget.switchKey) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.noMotion) return widget.child;
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

/// Material 3 Expressive bottom-navigation Fade-Through wrapper: animates a
/// subtle scale (`0.985 -> 1.0`) + fade (`200ms`) whenever [activeIndex]
/// changes, while preserving child tab state inside an [IndexedStack].
class Md3TabFadeThrough extends StatefulWidget {
  const Md3TabFadeThrough({
    super.key,
    required this.activeIndex,
    required this.noMotion,
    required this.child,
  });

  final int activeIndex;
  final bool noMotion;
  final Widget child;

  @override
  State<Md3TabFadeThrough> createState() => _Md3TabFadeThroughState();
}

class _Md3TabFadeThroughState extends State<Md3TabFadeThrough>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1.0,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _fade = Tween<double>(begin: 0.35, end: 1.0).animate(curved);
    _scale = Tween<double>(begin: 0.985, end: 1.0).animate(curved);
  }

  @override
  void didUpdateWidget(covariant Md3TabFadeThrough oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.noMotion && oldWidget.activeIndex != widget.activeIndex) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.noMotion) return widget.child;
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        child: widget.child,
      ),
    );
  }
}
