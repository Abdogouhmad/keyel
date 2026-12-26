import 'dart:async';

import 'package:flutter/material.dart';

import 'package:keyel/ui/adaptive/keyboard_shortcuts_sheet.dart';
import 'package:keyel/ui/adaptive/platform.dart';
import 'package:keyel/ui/design_system/keyel_buttons.dart';
import 'package:keyel/ui/l10n/l10n.dart';
import 'package:keyel/ui/theme/keyel_controls.dart';

/// Desktop-only top-bar action that opens the keyboard shortcuts cheatsheet.
class KeyboardShortcutsButton extends StatelessWidget {
  /// Creates the desktop shortcuts action.
  const new({super.key});

  /// Solid 48 dp hit target shared by every v4 top-bar action.
  static const double hitSize = KeyelControls.iconAction;

  /// Glyph size paired with [hitSize].
  static const double glyphSize = KeyelControls.iconGlyph;

  @override
  Widget build(BuildContext context) {
    if (!isDesktopTarget(context)) return const SizedBox.shrink();

    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return KeyelIconHull(
      icon: Icons.keyboard_rounded,
      tooltip: l10n.keyboardShortcutsTitle,
      background: KeyelControls.controlFill(scheme),
      foreground: scheme.onSurfaceVariant,
      onPressed: () => unawaited(showKeyboardShortcutsAdaptive(context)),
    );
  }
}
