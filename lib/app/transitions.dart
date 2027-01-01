import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class FitForgePageTransitionsBuilder extends PageTransitionsBuilder {
  const FitForgePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FitForgeRouteMotion(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

class FitForgeRouteMotion extends StatelessWidget {
  const FitForgeRouteMotion({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
    this.sharedAxis = true,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;
  final bool sharedAxis;

  @override
  Widget build(BuildContext context) {
    final primaryCurve = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final secondaryCurve = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    final outgoingScale = Tween<double>(
      begin: 1.0,
      end: 0.97,
    ).evaluate(secondaryCurve);
    final incomingScale = Tween<double>(
      begin: sharedAxis ? 0.96 : 0.985,
      end: 1.0,
    ).evaluate(primaryCurve);
    final slideOffset = Tween<Offset>(
      begin: Offset(0, sharedAxis ? 0.035 : 0.015),
      end: Offset.zero,
    ).evaluate(primaryCurve);

    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.0, end: 1.0).animate(primaryCurve),
        child: Transform.translate(
          offset: Offset(0, slideOffset.dy * 42),
          child: Transform.scale(
            scale: incomingScale * outgoingScale,
            child: child,
          ),
        ),
      ),
    );
  }
}

class FitForgePageTransitions {
  const FitForgePageTransitions._();

  static CustomTransitionPage<T> fadeThrough<T>({
    required GoRouterState state,
    required Widget child,
  }) {
    return CustomTransitionPage<T>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      transitionsBuilder: (context, animation, secondaryAnimation, page) =>
          FitForgeRouteMotion(
            animation: animation,
            secondaryAnimation: secondaryAnimation,
            sharedAxis: false,
            child: page,
          ),
    );
  }

  static CustomTransitionPage<T> sharedAxis<T>({
    required GoRouterState state,
    required Widget child,
  }) {
    return CustomTransitionPage<T>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      transitionsBuilder: (context, animation, secondaryAnimation, page) =>
          FitForgeRouteMotion(
            animation: animation,
            secondaryAnimation: secondaryAnimation,
            sharedAxis: true,
            child: page,
          ),
    );
  }
}

class FitForgeAnimatedEntrance extends StatelessWidget {
  const FitForgeAnimatedEntrance({
    super.key,
    required this.child,
    this.delayMs = 0,
  });

  final Widget child;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final totalMs = 260 + delayMs.clamp(0, 320);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, widget) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 14),
          child: widget,
        ),
      ),
      child: child,
    );
  }
}
