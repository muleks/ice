// ============================================================================
// RESPONSIVE TEXT UTILITY
// ============================================================================
// Provides responsive font sizing for different screen sizes.
// Automatically scales text for mobile, tablet, and desktop.
// ============================================================================

import 'package:flutter/material.dart';

/// Helper class for responsive text sizing
class ResponsiveText {
  /// Get font size based on screen width
  static double getFontSize(BuildContext context, double baseSize) {
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    // Use MediaQuery.textScaler when available in newer SDKs; fall back to
    // `textScaleFactor`. Suppress the deprecation lint here to remain
    // compatible across SDK versions.
    // ignore: deprecated_member_use
    final textScale = mq.textScaleFactor.clamp(1.0, 1.4);

    double scale = 1.0;
    if (width < 600) {
      // Mobile: base
      scale = 1.0;
    } else if (width < 900) {
      // Small tablet
      scale = 1.12;
    } else if (width < 1200) {
      // Large tablet
      scale = 1.25;
    } else {
      // Desktop
      scale = 1.38;
    }

    // Apply system text scaling but keep final size within sensible bounds
    final raw = baseSize * scale * textScale;
    final minSize = baseSize * 0.85;
    final maxSize = baseSize * 1.9;
    return raw.clamp(minSize, maxSize);
  }

  /// Get responsive heading size
  static double heading1(BuildContext context) => getFontSize(context, 28.0);
  static double heading2(BuildContext context) => getFontSize(context, 24.0);
  static double heading3(BuildContext context) => getFontSize(context, 20.0);
  static double bodyLarge(BuildContext context) => getFontSize(context, 16.0);
  static double bodyMedium(BuildContext context) => getFontSize(context, 14.0);
  static double bodySmall(BuildContext context) => getFontSize(context, 12.0);
  static double caption(BuildContext context) => getFontSize(context, 10.0);

  /// Get responsive stat value size
  static double statValue(BuildContext context) => getFontSize(context, 22.0);
}

/// Extension for easy responsive text usage
extension ResponsiveTextExtension on BuildContext {
  double get responsiveHeading1 => ResponsiveText.heading1(this);
  double get responsiveHeading2 => ResponsiveText.heading2(this);
  double get responsiveHeading3 => ResponsiveText.heading3(this);
  double get responsiveBodyLarge => ResponsiveText.bodyLarge(this);
  double get responsiveBodyMedium => ResponsiveText.bodyMedium(this);
  double get responsiveBodySmall => ResponsiveText.bodySmall(this);
  double get responsiveCaption => ResponsiveText.caption(this);
  double get responsiveStatValue => ResponsiveText.statValue(this);

  /// Get custom responsive font size
  double responsiveFontSize(double baseSize) =>
      ResponsiveText.getFontSize(this, baseSize);

  /// Check if screen is tablet or larger
  bool get isTablet => MediaQuery.of(this).size.width >= 600;
  bool get isDesktop => MediaQuery.of(this).size.width >= 900;
}