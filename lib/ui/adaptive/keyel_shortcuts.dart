import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Intent dispatched when the user triggers global find (Ctrl+F / Cmd+F).
class KeyelFindIntent extends Intent {
  /// Creates the intent.
  const new();
}

/// Intent dispatched when the user triggers "new item" (Ctrl+N / Cmd+N).
class KeyelNewEntryIntent extends Intent {
  /// Creates the intent.
  const new();
}

/// Intent dispatched when the user opens quick actions (Ctrl+K / Cmd+K).
class KeyelQuickActionsIntent extends Intent {
  /// Creates the intent.
  const new();
}

/// Intent dispatched to lock the vault.
class KeyelLockIntent extends Intent {
  /// Creates the intent.
  const new();
}

/// Intent dispatched to open settings.
class KeyelSettingsIntent extends Intent {
  /// Creates the intent.
  const new();
}

/// Intent dispatched to open the keyboard shortcuts cheatsheet.
class KeyelShortcutsHelpIntent extends Intent {
  /// Creates the intent.
  const new();
}

/// Intent dispatched to switch to a top-level tab by index.
class KeyelGoTabIntent extends Intent {
  /// Creates the intent.
  const new(this.index);

  /// Zero-based destination index.
  final int index;
}

/// Global keyboard shortcut scaffold for the adaptive shell.
///
/// Wraps [child] with [Shortcuts] and [Actions] so screens and text fields
/// can participate without each one re-registering bindings.
class KeyelShortcuts extends StatelessWidget {
  /// Creates the shortcut wrapper.
  const new({
    required this.child,
    this.onFind,
    this.onNewEntry,
    this.onQuickActions,
    this.onLock,
    this.onSettings,
    this.onShortcutsHelp,
    this.onGoTab,
    super.key,
  });

  /// Wrapped content.
  final Widget child;

  /// Handler for the find shortcut.
  final VoidCallback? onFind;

  /// Handler for the new-entry shortcut.
  final VoidCallback? onNewEntry;

  /// Handler for the quick-actions shortcut.
  final VoidCallback? onQuickActions;

  /// Handler for lock vault.
  final VoidCallback? onLock;

  /// Handler for opening settings.
  final VoidCallback? onSettings;

  /// Handler for opening the keyboard shortcuts cheatsheet.
  final VoidCallback? onShortcutsHelp;

  /// Handler for tab navigation.
  final ValueChanged<int>? onGoTab;

  static Map<ShortcutActivator, Intent> get _shortcuts => {
    // Control for Windows/Linux/desktop web, Meta for macOS.
    const SingleActivator(LogicalKeyboardKey.keyF, control: true):
        const KeyelFindIntent(),
    const SingleActivator(LogicalKeyboardKey.keyF, meta: true):
        const KeyelFindIntent(),
    const SingleActivator(LogicalKeyboardKey.keyN, control: true):
        const KeyelNewEntryIntent(),
    const SingleActivator(LogicalKeyboardKey.keyN, meta: true):
        const KeyelNewEntryIntent(),
    const SingleActivator(LogicalKeyboardKey.keyK, control: true):
        const KeyelQuickActionsIntent(),
    const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
        const KeyelQuickActionsIntent(),
    const SingleActivator(LogicalKeyboardKey.keyL, control: true):
        const KeyelLockIntent(),
    const SingleActivator(LogicalKeyboardKey.keyL, meta: true):
        const KeyelLockIntent(),
    const SingleActivator(LogicalKeyboardKey.comma, control: true):
        const KeyelSettingsIntent(),
    const SingleActivator(LogicalKeyboardKey.comma, meta: true):
        const KeyelSettingsIntent(),
    const SingleActivator(LogicalKeyboardKey.slash, control: true):
        const KeyelShortcutsHelpIntent(),
    const SingleActivator(LogicalKeyboardKey.slash, meta: true):
        const KeyelShortcutsHelpIntent(),
    const SingleActivator(LogicalKeyboardKey.f1):
        const KeyelShortcutsHelpIntent(),
    const SingleActivator(LogicalKeyboardKey.digit1, control: true):
        const KeyelGoTabIntent(0),
    const SingleActivator(LogicalKeyboardKey.digit1, meta: true):
        const KeyelGoTabIntent(0),
    const SingleActivator(LogicalKeyboardKey.digit2, control: true):
        const KeyelGoTabIntent(1),
    const SingleActivator(LogicalKeyboardKey.digit2, meta: true):
        const KeyelGoTabIntent(1),
    const SingleActivator(LogicalKeyboardKey.digit3, control: true):
        const KeyelGoTabIntent(2),
    const SingleActivator(LogicalKeyboardKey.digit3, meta: true):
        const KeyelGoTabIntent(2),
    const SingleActivator(LogicalKeyboardKey.digit4, control: true):
        const KeyelGoTabIntent(3),
    const SingleActivator(LogicalKeyboardKey.digit4, meta: true):
        const KeyelGoTabIntent(3),
  };

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: _shortcuts,
      child: Actions(
        actions: <Type, Action<Intent>>{
          KeyelFindIntent: CallbackAction<KeyelFindIntent>(
            onInvoke: (_) => onFind?.call(),
          ),
          KeyelNewEntryIntent: CallbackAction<KeyelNewEntryIntent>(
            onInvoke: (_) => onNewEntry?.call(),
          ),
          KeyelQuickActionsIntent: CallbackAction<KeyelQuickActionsIntent>(
            onInvoke: (_) => onQuickActions?.call(),
          ),
          KeyelLockIntent: CallbackAction<KeyelLockIntent>(
            onInvoke: (_) => onLock?.call(),
          ),
          KeyelSettingsIntent: CallbackAction<KeyelSettingsIntent>(
            onInvoke: (_) => onSettings?.call(),
          ),
          KeyelShortcutsHelpIntent: CallbackAction<KeyelShortcutsHelpIntent>(
            onInvoke: (_) => onShortcutsHelp?.call(),
          ),
          KeyelGoTabIntent: CallbackAction<KeyelGoTabIntent>(
            onInvoke: (intent) => onGoTab?.call(intent.index),
          ),
        },
        child: child,
      ),
    );
  }
}
