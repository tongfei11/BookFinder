// Flutter imports:
import 'package:flutter/material.dart';

/// Display configuration shared between normal color screens and E-Ink readers.
@immutable
class DisplaySettings {
  const DisplaySettings({
    this.einkMode = false,
    this.reduceAnimations = false,
    this.einkHideCovers = true,
    this.volumeKeyPaging = false,
    this.totalRamBytes,
    this.hasManualAnimationOverride = false,
  });

  final bool einkMode;
  final bool reduceAnimations;
  final bool einkHideCovers;
  final bool volumeKeyPaging;
  final int? totalRamBytes;
  final bool hasManualAnimationOverride;
}

/// Instantaneous zero-duration page transition builder for E-Ink and low-RAM
/// devices so route pushes do not flash partial frames on e-paper displays.
class NoTransitionsBuilder extends PageTransitionsBuilder {
  const NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
