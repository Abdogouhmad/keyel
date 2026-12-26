import 'package:flutter/material.dart';

import 'package:keyel/ui/adaptive/platform.dart';
import 'package:keyel/ui/l10n/l10n.dart';
import 'package:keyel/ui/theme/keyel_controls.dart';
import 'package:keyel/ui/theme/keyel_theme.dart';

/// Tonal flavours for [KeyelPillButton].
enum KeyelButtonTone {
  /// Filled primary CTA.
  primary,

  /// Secondary-container tonal action.
  tonal,

  /// Quiet surface-container action.
  neutral,

  /// Expressive `primary-fixed` action (the extended FAB).
  soft,
}

/// The standard full-pill action from the Keyel design system.
///
/// v4 gives desktop CTAs a taller 60 dp body and a bolder label while keeping
/// the 56 dp phone target unchanged.
class KeyelPillButton extends StatelessWidget {
  /// Creates a pill button.
  const new({
    required this.label,
    this.onPressed,
    this.icon,
    this.tone = KeyelButtonTone.primary,
    this.height,
    this.expand = true,
    this.trailing,
    this.borderColor,
    super.key,
  });

  /// Button copy.
  final String label;

  /// Tap handler.
  final VoidCallback? onPressed;

  /// Optional leading icon.
  final IconData? icon;

  /// Colour flavour.
  final KeyelButtonTone tone;

  /// Visual height; resolves to the context's standard pill height when null.
  final double? height;

  /// Whether the button fills its available width.
  final bool expand;

  /// Optional trailing widget.
  final Widget? trailing;

  /// Optional tonal rim, used by the desktop lock seal.
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final resolvedHeight = height ?? KeyelControls.pillButtonHeight(context);
    final isDesktop = isDesktopTarget(context);

    final (background, foreground) = switch (tone) {
      KeyelButtonTone.primary => (scheme.primary, scheme.onPrimary),
      KeyelButtonTone.tonal => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      KeyelButtonTone.neutral => (
        scheme.surfaceContainerHigh,
        scheme.onSurface,
      ),
      KeyelButtonTone.soft => (scheme.primaryFixed, scheme.onPrimaryFixed),
    };

    return SizedBox(
      height: resolvedHeight,
      width: expand ? double.infinity : null,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.12),
          disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
          minimumSize: Size(72, resolvedHeight),
          padding: EdgeInsets.symmetric(
            horizontal: resolvedHeight >= 56
                ? KeyelSpacing.xl
                : KeyelSpacing.lg,
          ),
          side: borderColor == null ? null : BorderSide(color: borderColor!),
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: KeyelTheme.pillRadius,
          ),
          textStyle: textTheme.titleMedium?.copyWith(
            color: foreground,
            fontFamily: KeyelTheme.fontFamily,
            fontWeight: isDesktop ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: resolvedHeight >= 48 ? 22 : 18),
              const SizedBox(width: KeyelSpacing.sm),
            ],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            if (trailing != null) ...[
              const SizedBox(width: KeyelSpacing.sm),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// A solid circular icon hull with a 48 dp hit target and a 22 dp glyph.
///
/// v4 replaces transparent glyph actions with an opaque tonal surface so every
/// control has visible weight on both phone and desktop. Pass
/// `background: Colors.transparent` to opt out in dense decorative contexts.
class KeyelIconHull extends StatelessWidget {
  /// Creates a circular icon action.
  const new({
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.background,
    this.foreground,
    this.borderColor,
    this.size = KeyelControls.iconAction,
    this.iconSize = KeyelControls.iconGlyph,
    super.key,
  });

  /// Default hit-target size.
  static const double defaultSize = KeyelControls.iconAction;

  /// Default glyph size.
  static const double defaultIconSize = KeyelControls.iconGlyph;

  /// Glyph to show.
  final IconData icon;

  /// Accessibility / long-press label.
  final String tooltip;

  /// Tap handler.
  final VoidCallback? onPressed;

  /// Optional visual hull colour; defaults to the solid control fill.
  final Color? background;

  /// Optional icon colour.
  final Color? foreground;

  /// Optional tonal rim.
  final Color? borderColor;

  /// Hit-target size.
  final double size;

  /// Glyph size.
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = background ?? KeyelControls.controlFill(scheme);
    final fg = foreground ?? scheme.onSurfaceVariant;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: borderColor == null
                ? null
                : BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: borderColor!),
                  ),
            child: Icon(icon, size: iconSize, color: fg),
          ),
        ),
      ),
    );
  }
}

/// The v4 lock "seal": a tall labeled Lock vault pill on desktop and a solid
/// 48 dp tonal hull on phones or narrow master/detail panes.
class KeyelLockVaultButton extends StatelessWidget {
  /// Creates the lock-vault action.
  const new({
    required this.onPressed,
    this.compact = false,
    this.expand = false,
    super.key,
  });

  /// Called when the user taps the control.
  final VoidCallback onPressed;

  /// Forces the icon-only form even on desktop.
  final bool compact;

  /// Fills the available width in the labeled form (used by the desktop drawer).
  final bool expand;

  Widget _hull(BuildContext context, String tooltip) {
    final scheme = Theme.of(context).colorScheme;
    return KeyelIconHull(
      icon: Icons.lock_rounded,
      tooltip: tooltip,
      background: KeyelControls.sealFill(scheme),
      foreground: scheme.primary,
      borderColor: KeyelControls.divider(scheme),
      size: isDesktopTarget(context)
          ? KeyelControls.lockHeight
          : KeyelControls.iconAction,
      onPressed: onPressed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = l10nOf(context).actionLockVault;
    if (compact || !isDesktopTarget(context)) {
      return _hull(context, label);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // A resizable master/detail pane can be much narrower than the window;
        // collapse the label rather than squeezing it into an ellipsis.
        if (constraints.maxWidth < 196) return _hull(context, label);

        return KeyelPillButton(
          label: label,
          icon: Icons.lock_rounded,
          onPressed: onPressed,
          tone: KeyelButtonTone.tonal,
          height: KeyelControls.lockHeight,
          expand: expand,
          borderColor: KeyelControls.divider(Theme.of(context).colorScheme),
        );
      },
    );
  }
}
