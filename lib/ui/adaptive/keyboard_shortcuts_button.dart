import 'dart:async';

import 'package:flutter/material.dart';

import 'package:keyel/ui/adaptive/keyboard_shortcuts_sheet.dart';
import 'package:keyel/ui/adaptive/platform.dart';
import 'package:keyel/ui/design_system/keyel_buttons.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// Desktop-only top-bar action that opens the keyboard shortcuts cheatsheet.
class KeyboardShortcutsButton extends StatelessWidget {
  /// Creates the desktop shortcuts action.
  const new({super.key});

  /// Compact desktop hit target: large enough for a pointer, smaller than the
  /// 48 dp mobile target used by the other top-bar actions.
  static const double hitSize = 40;

  /// Glyph size paired with [hitSize].
  static const double glyphSize = 20;

  @override
  Widget build(BuildContext context) {
    if (!isDesktopTarget(context)) return const SizedBox.shrink();

    final l10n = l10nOf(context);
    return KeyelIconHull(
      icon: Icons.keyboard_rounded,
      tooltip: l10n.keyboardShortcutsTitle,
      size: hitSize,
      iconSize: glyphSize,
      onPressed: () => unawaited(showKeyboardShortcutsAdaptive(context)),
    );
  }
}
