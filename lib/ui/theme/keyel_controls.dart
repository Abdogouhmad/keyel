import 'package:flutter/material.dart';

import 'package:keyel/ui/adaptive/platform.dart';

/// Solid-control metrics for Keyel 4.0.
///
/// Every interactive control in v4 has a real surface and a generous pointer
/// or touch target: no bare 40 dp transparent glyphs floating on a bar. Phone
/// targets stay at or above the 48 dp accessibility minimum, and desktop
/// actions gain height so they read as physical buttons in a wide window.
abstract final class KeyelControls {
  /// Standard icon action hit target and visual hull (dp).
  static const double iconAction = 48;

  /// Glyph size paired with [iconAction].
  static const double iconGlyph = 22;

  /// Height of the labeled desktop Lock vault seal.
  static const double lockHeight = 52;

  /// Pill CTA height on phones.
  static const double pillHeight = 56;

  /// Pill CTA height on desktop windows.
  static const double desktopPillHeight = 60;

  /// Search / input bar height on phones.
  static const double searchHeight = 56;

  /// Search / input bar height on desktop windows.
  static const double desktopSearchHeight = 60;

  /// Filter chip and segmented control height on phones.
  static const double chipHeight = 40;

  /// Filter chip and segmented control height on desktop windows.
  static const double desktopChipHeight = 44;

  /// Compact navigation bar height on phones.
  static const double bottomNavHeight = 76;

  /// Minimum height of a navigation rail item.
  static const double railItemHeight = 56;

  /// Minimum height of a navigation drawer item.
  static const double drawerItemHeight = 52;

  /// Height of the shared top command bar: 72 dp on desktop, 64 dp on phone.
  static double commandBarHeight(BuildContext context) =>
      isDesktopTarget(context) ? 72 : 64;

  /// Height of a standard pill CTA in the current context.
  static double pillButtonHeight(BuildContext context) =>
      isDesktopTarget(context) ? desktopPillHeight : pillHeight;

  /// Height of a search field in the current context.
  static double searchFieldHeight(BuildContext context) =>
      isDesktopTarget(context) ? desktopSearchHeight : searchHeight;

  /// Height of a filter chip in the current context.
  static double chipButtonHeight(BuildContext context) =>
      isDesktopTarget(context) ? desktopChipHeight : chipHeight;

  /// Solid tonal fill for standard icon actions.
  static Color controlFill(ColorScheme scheme) => scheme.surfaceContainerHigh;

  /// Emphasised tonal fill for the lock seal and primary icon actions.
  static Color sealFill(ColorScheme scheme) => scheme.secondaryContainer;

  /// Quiet divider used to anchor the desktop command bar.
  static Color divider(ColorScheme scheme) =>
      scheme.outlineVariant.withValues(alpha: 0.5);
}
