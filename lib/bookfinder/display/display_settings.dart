// Flutter imports:
import 'package:flutter/material.dart';

/// Display configuration shared between normal color screens and E-Ink readers.
@immutable
class DisplaySettings {
  const DisplaySettings({
    this.einkMode = false,
    this.reduceAnimations = false,
    this.einkHideCovers = false,
    this.totalRamBytes,
    this.hasManualAnimationOverride = false,
  });

  final bool einkMode;
  final bool reduceAnimations;
  final bool einkHideCovers;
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

/// Configures Flutter's global decoded image cache budget based on device tier.
/// On <1.5 GiB RAM devices, keeping the default 100 MB / 1000-entry cache
/// rapidly triggers LMK / ZRAM thrashing.
void configureImageCacheForDevice({required bool lowSpecMode}) {
  final cache = PaintingBinding.instance.imageCache;
  if (lowSpecMode) {
    cache.maximumSize = 20;
    cache.maximumSizeBytes = 10 * 1024 * 1024; // 10 MiB
    if (cache.currentSizeBytes > cache.maximumSizeBytes ||
        cache.currentSize > cache.maximumSize) {
      cache.clear();
    }
  } else {
    cache.maximumSize = 1000;
    cache.maximumSizeBytes = 100 * 1024 * 1024; // 100 MiB (Flutter default)
  }
}
