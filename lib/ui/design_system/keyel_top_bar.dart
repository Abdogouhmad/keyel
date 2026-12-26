import 'package:flutter/material.dart';

import 'package:keyel/ui/adaptive/platform.dart';
import 'package:keyel/ui/design_system/keyel_buttons.dart';
import 'package:keyel/ui/theme/keyel_controls.dart';
import 'package:keyel/ui/theme/keyel_theme.dart';

/// The shared Keyel top command bar: a tonal icon hull, a page title and an
/// optional trailing action cluster.
///
/// On desktop the bar is 72 dp tall and rests on a quiet tonal rule so its
/// controls read as a solid command deck rather than floating glyphs.
class KeyelTopBar extends StatelessWidget {
  /// Creates a top app bar.
  const new({
    required this.title,
    required this.icon,
    this.iconTooltip,
    this.trailing,
    this.onIconTap,
    super.key,
  });

  /// Page title.
  final String title;

  /// Leading glyph shown inside a circular tonal hull.
  final IconData icon;

  /// Optional label for the leading glyph; defaults to [title].
  ///
  /// Set this when the glyph is a back action so screen readers announce where
  /// it goes instead of reading the page title again.
  final String? iconTooltip;

  /// Optional action aligned to the end.
  final Widget? trailing;

  /// Handler for the leading hull.
  final VoidCallback? onIconTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDesktop = isDesktopTarget(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: isDesktop
            ? Border(bottom: BorderSide(color: KeyelControls.divider(scheme)))
            : null,
      ),
      child: SizedBox(
        height: KeyelControls.commandBarHeight(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: KeyelSpacing.md),
          child: Row(
            children: [
              KeyelIconHull(
                icon: icon,
                tooltip: iconTooltip ?? title,
                onPressed: onIconTap,
                background: scheme.secondaryContainer,
                foreground: scheme.primary,
              ),
              const SizedBox(width: KeyelSpacing.md),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.headlineSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: isDesktop ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: KeyelSpacing.sm),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
