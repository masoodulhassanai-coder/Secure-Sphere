import 'package:flutter/material.dart';

/// A smooth fade + subtle slide-up page route.
/// Use anywhere you'd use MaterialPageRoute — same API, smoother visual.
///
/// Forward (push)  : fade in + 4% lift-up, 250ms easeOutCubic
/// Back    (pop)   : fade out + 4% drop-down, 250ms easeInCubic (automatic)
class SmoothPageRoute<T> extends PageRouteBuilder<T> {
  final WidgetBuilder builder;

  SmoothPageRoute({
    required this.builder,
    Duration duration = const Duration(milliseconds: 250),
    super.settings,
    super.fullscreenDialog,
  }) : super(
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (context, animation, secondaryAnimation) =>
        builder(context),
    transitionsBuilder:
        (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.04),
        end: Offset.zero,
      ).animate(curved);

      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: slide,
          child: child,
        ),
      );
    },
  );
}