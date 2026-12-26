import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:keyel/core/focus/keyel_search_focus.dart';
import 'package:keyel/core/router/keyel_routes.dart';
import 'package:keyel/data/vault_revision_provider.dart';
import 'package:keyel/data/vault_session_provider.dart';
import 'package:keyel/features/entry/new_entry_flow.dart';
import 'package:keyel/features/quick_actions/quick_actions_sheet.dart';
import 'package:keyel/ui/adaptive/keyboard_shortcuts_sheet.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// A navigation destination descriptor used by [KeyelShell].
class _Destination {
  const new({
    required this.path,
    required this.icon,
    required this.selectedIcon,
  });

  final String path;
  final IconData icon;
  final IconData selectedIcon;
}

/// The ordered list of top-level destinations.
///
/// The order **must** match the branch order in the app router.
const _destinations = [
  _Destination(
    path: KeyelRoutes.vault,
    icon: Icons.key_outlined,
    selectedIcon: Icons.key_rounded,
  ),
  _Destination(
    path: KeyelRoutes.generator,
    icon: Icons.password_outlined,
    selectedIcon: Icons.password_rounded,
  ),
  _Destination(
    path: KeyelRoutes.security,
    icon: Icons.verified_user_outlined,
    selectedIcon: Icons.verified_user_rounded,
  ),
  _Destination(
    path: KeyelRoutes.settings,
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
  ),
];

/// Localized label for a navigation destination, resolved during build so the
/// rail, drawer and bottom bar all follow the current locale.
String _destinationLabel(BuildContext context, String path) {
  final l10n = l10nOf(context);
  return switch (path) {
    KeyelRoutes.generator => l10n.navGenerator,
    KeyelRoutes.security => l10n.navSecurity,
    KeyelRoutes.settings => l10n.navSettings,
    _ => l10n.navVault,
  };
}

/// Tab indices for [KeyelSubShell], matching [_destinations] and the branch
/// order in the app router.
abstract final class KeyelTab {
  /// The vault / home tab.
  static const int vault = 0;

  /// The generator tab.
  static const int generator = 1;

  /// The security dashboard tab.
  static const int security = 2;

  /// The settings tab.
  static const int settings = 3;
}

/// Root shell widget that wraps the tab content with the appropriate
/// navigation chrome: bottom nav on compact, rail on medium+.
class KeyelShell extends ConsumerWidget {
  /// Creates the shell.
  const new({required this.navigationShell, super.key});

  /// Managed by [StatefulShellRoute.indexedStack] — holds tab state.
  final StatefulNavigationShell navigationShell;

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      // Re-tap on current tab: pop to root of that tab's stack.
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  static void _lockVault(BuildContext context, WidgetRef ref) {
    ref.read(vaultSessionProvider.notifier).lock();
    showKeyelSnack(
      context,
      l10nOf(context).secVaultLocked,
      icon: Icons.lock_rounded,
    );
  }

  /// Content of each tab, wrapped with the global shortcut scaffold.
  Widget _content(
    BuildContext context,
    WidgetRef ref,
    StatefulNavigationShell shell,
  ) {
    return KeyelShortcuts(
      // The shared node belongs to the vault search field, so Ctrl/Cmd+F
      // focuses it wherever the shell is mounted. On another tab the node is
      // unattached and requestFocus is a harmless no-op.
      onFind: () {
        _onTap(KeyelTab.vault);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          focusVaultSearch(ref);
        });
      },
      // Bump the revision after the editor pops so the list reloads even when
      // the shortcut was used from another tab (the palette does the same).
      onNewEntry: () async {
        await openNewEntryFlow(context);
        bumpVaultRevision(ref);
      },
      onQuickActions: () => showQuickActions(context),
      onLock: () => ref.read(vaultSessionProvider.notifier).lock(),
      onSettings: () => _onTap(KeyelTab.settings),
      onShortcutsHelp: () => showKeyboardShortcutsAdaptive(context),
      onGoTab: _onTap,
      child: shell,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final windowClass = WindowSizeClass.of(context);

    if (windowClass.isCompact) {
      return _BottomNavScaffold(
        currentIndex: navigationShell.currentIndex,
        content: _content(context, ref, navigationShell),
        onTap: _onTap,
      );
    }
    if (windowClass == WindowSizeClass.medium) {
      // Icon-only rail.
      return _RailScaffold(
        currentIndex: navigationShell.currentIndex,
        content: _content(context, ref, navigationShell),
        onTap: _onTap,
        width: 76,
        showLabels: false,
      );
    }
    if (windowClass == WindowSizeClass.expanded) {
      // Rail with labels.
      return _RailScaffold(
        currentIndex: navigationShell.currentIndex,
        content: _content(context, ref, navigationShell),
        onTap: _onTap,
        width: 108,
        showLabels: true,
      );
    }

    // Large: drawer navigation.
    return _DrawerScaffold(
      currentIndex: navigationShell.currentIndex,
      content: _content(context, ref, navigationShell),
      onTap: _onTap,
    );
  }
}

/// Wraps a pushed sub-page (folders, trash, import/export, the entry editor)
/// with the same navigation chrome as [KeyelShell] on tablet and desktop
/// windows, so the rail or drawer stays visible instead of the page covering
/// it. On compact phones the page is returned as-is (full screen), matching
/// the previous behaviour.
class KeyelSubShell extends StatelessWidget {
  /// Creates the sub-page chrome.
  const new({required this.tabIndex, required this.child, super.key});

  /// Index of the tab this sub-page logically belongs to, highlighted in the
  /// rail/drawer. The rail still navigates to every tab.
  final int tabIndex;

  /// The pushed page.
  final Widget child;

  void _go(BuildContext context, int index) =>
      context.go(_destinations[index].path);

  @override
  Widget build(BuildContext context) {
    final windowClass = WindowSizeClass.of(context);

    var content = child;
    // On desktop/tablet the sub-page is outside the root shell shortcuts, so
    // add the same navigation shortcuts here.
    if (!windowClass.isCompact) {
      content = KeyelShortcuts(
        onQuickActions: () => showQuickActions(context),
        onSettings: () => context.go(KeyelRoutes.settings),
        onShortcutsHelp: () => showKeyboardShortcutsAdaptive(context),
        onGoTab: (index) => _go(context, index),
        child: child,
      );
    }

    // Phones keep the previous full-screen push, but still get a layout scope
    // so page-level decisions work the same way in every shell mode.
    if (windowClass.isCompact) {
      return EffectiveLayoutScope(chrome: const LayoutChrome(), child: child);
    }

    if (windowClass == WindowSizeClass.medium) {
      return _RailScaffold(
        currentIndex: tabIndex,
        content: content,
        onTap: (index) => _go(context, index),
        width: 76,
        showLabels: false,
      );
    }
    if (windowClass == WindowSizeClass.expanded) {
      return _RailScaffold(
        currentIndex: tabIndex,
        content: content,
        onTap: (index) => _go(context, index),
        width: 108,
        showLabels: true,
      );
    }
    return _DrawerScaffold(
      currentIndex: tabIndex,
      content: content,
      onTap: (index) => _go(context, index),
    );
  }
}

// ---------------------------------------------------------------------------
// Compact – floating bottom navigation
// ---------------------------------------------------------------------------

class _BottomNavScaffold extends StatelessWidget {
  const new({
    required this.currentIndex,
    required this.content,
    required this.onTap,
  });

  final int currentIndex;
  final Widget content;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EffectiveLayoutScope(chrome: const LayoutChrome(), child: content),
      bottomNavigationBar: _KeyelBottomNav(
        currentIndex: currentIndex,
        onTap: onTap,
      ),
    );
  }
}

class _KeyelBottomNav extends StatelessWidget {
  const new({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(KeyelRadii.card),
        ),
        border: Border(top: BorderSide(color: KeyelControls.divider(scheme))),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.08),
            blurRadius: 24,
            spreadRadius: -6,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: KeyelControls.bottomNavHeight,
          child: Row(
            children: [
              for (var i = 0; i < _destinations.length; i++)
                Expanded(
                  child: _NavItem(
                    destination: _destinations[i],
                    selected: i == currentIndex,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const new({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _Destination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: PressableScale(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KeyelRadii.pill),
        semanticLabel: _destinationLabel(context, destination.path),
        child: AnimatedContainer(
          duration: KeyelMotion.resolve(context, KeyelMotion.fast),
          curve: Curves.easeOut,
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 16 : 12,
            vertical: KeyelSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: selected ? scheme.secondaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(KeyelRadii.pill),
            border: selected
                ? Border.all(color: KeyelControls.divider(scheme))
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? destination.selectedIcon : destination.icon,
                size: 24,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 2),
              Text(
                _destinationLabel(context, destination.path),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Medium / Expanded – navigation rail
// ---------------------------------------------------------------------------

class _RailScaffold extends ConsumerWidget {
  const new({
    required this.currentIndex,
    required this.content,
    required this.onTap,
    required this.width,
    required this.showLabels,
  });

  final int currentIndex;
  final Widget content;
  final ValueChanged<int> onTap;
  final double width;
  final bool showLabels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: width,
            decoration: BoxDecoration(
              color: scheme.surface,
              border: context.isRtl
                  ? Border(
                      right: BorderSide(color: KeyelControls.divider(scheme)),
                    )
                  : Border(
                      left: BorderSide(color: KeyelControls.divider(scheme)),
                    ),
            ),
            child: SafeArea(
              // The rail sits at the reading start: physical left in LTR,
              // physical right in RTL. Keep the inset on the outer edge only.
              left: !context.isRtl,
              right: context.isRtl,
              child: Column(
                children: [
                  const SizedBox(height: KeyelSpacing.md),
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: scheme.primaryFixed,
                      borderRadius: BorderRadius.circular(KeyelRadii.tile),
                    ),
                    child: Icon(
                      Icons.key_rounded,
                      color: scheme.onPrimaryFixed,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: KeyelSpacing.lg),
                  for (var i = 0; i < _destinations.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: KeyelSpacing.sm),
                      child: _RailItem(
                        destination: _destinations[i],
                        selected: i == currentIndex,
                        onTap: () => onTap(i),
                        showLabel: showLabels,
                        itemWidth: width - 8,
                      ),
                    ),
                  const Spacer(),
                  KeyelLockVaultButton(
                    compact: true,
                    onPressed: () => KeyelShell._lockVault(context, ref),
                  ),
                  const SizedBox(height: KeyelSpacing.md),
                ],
              ),
            ),
          ),
          Expanded(
            child: EffectiveLayoutScope(
              chrome: LayoutChrome(width: width),
              child: content,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Large – drawer navigation
// ---------------------------------------------------------------------------

class _DrawerScaffold extends ConsumerWidget {
  const new({
    required this.currentIndex,
    required this.content,
    required this.onTap,
  });

  final int currentIndex;
  final Widget content;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 280,
            decoration: BoxDecoration(
              color: scheme.surface,
              border: context.isRtl
                  ? Border(
                      right: BorderSide(color: KeyelControls.divider(scheme)),
                    )
                  : Border(
                      left: BorderSide(color: KeyelControls.divider(scheme)),
                    ),
            ),
            child: SafeArea(
              // As with the rail, the drawer sits at the reading start.
              left: !context.isRtl,
              right: context.isRtl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: KeyelSpacing.lg,
                      top: KeyelSpacing.xl,
                      bottom: KeyelSpacing.xl,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: scheme.primaryFixed,
                            borderRadius: BorderRadius.circular(
                              KeyelRadii.field,
                            ),
                          ),
                          child: Icon(
                            Icons.key_rounded,
                            color: scheme.onPrimaryFixed,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: KeyelSpacing.md),
                        Expanded(
                          child: Text(
                            'Keyel',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: KeyelSpacing.md,
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < _destinations.length; i++)
                          _DrawerItem(
                            destination: _destinations[i],
                            selected: i == currentIndex,
                            onTap: () => onTap(i),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.all(KeyelSpacing.md),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        KeyelLockVaultButton(
                          expand: true,
                          onPressed: () => KeyelShell._lockVault(context, ref),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: EffectiveLayoutScope(
              chrome: const LayoutChrome(width: 280),
              child: content,
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const new({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _Destination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return PressableScale(
      onTap: onTap,
      borderRadius: BorderRadius.circular(KeyelRadii.pill),
      semanticLabel: _destinationLabel(context, destination.path),
      child: AnimatedContainer(
        duration: KeyelMotion.resolve(context, KeyelMotion.fast),
        curve: Curves.easeOut,
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(
          horizontal: KeyelSpacing.md,
          vertical: KeyelSpacing.sm + 6,
        ),
        decoration: BoxDecoration(
          color: selected ? scheme.secondaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(KeyelRadii.pill),
          border: selected
              ? Border.all(color: KeyelControls.divider(scheme))
              : null,
        ),
        child: Row(
          children: [
            Icon(
              selected ? destination.selectedIcon : destination.icon,
              size: 24,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: KeyelSpacing.md),
            Expanded(
              child: Text(
                _destinationLabel(context, destination.path),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelLarge?.copyWith(
                  color: selected ? scheme.primary : scheme.onSurface,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const new({
    required this.destination,
    required this.selected,
    required this.onTap,
    required this.showLabel,
    required this.itemWidth,
  });

  final _Destination destination;
  final bool selected;
  final VoidCallback onTap;
  final bool showLabel;

  /// Fits inside the rail; the medium rail is narrower than the old hard-coded
  /// 80 dp item and used to overflow by 4 dp.
  final double itemWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final label = _destinationLabel(context, destination.path);
    final item = PressableScale(
      onTap: onTap,
      borderRadius: BorderRadius.circular(KeyelRadii.tile),
      semanticLabel: label,
      child: AnimatedContainer(
        duration: KeyelMotion.resolve(context, KeyelMotion.fast),
        curve: Curves.easeOut,
        width: itemWidth,
        padding: const EdgeInsets.symmetric(vertical: KeyelSpacing.sm + 6),
        decoration: BoxDecoration(
          color: selected ? scheme.secondaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(KeyelRadii.tile),
          border: selected
              ? Border.all(color: KeyelControls.divider(scheme))
              : null,
        ),
        child: Column(
          children: [
            Icon(
              selected ? destination.selectedIcon : destination.icon,
              size: 24,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            if (showLabel) ...[
              const SizedBox(height: KeyelSpacing.xs),
              Text(
                _destinationLabel(context, destination.path),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: 0,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    // The compact rail hides labels, so expose them to pointer users without
    // adding a second visible line that would overflow the narrow rail.
    return showLabel ? item : Tooltip(message: label, child: item);
  }
}

// ---------------------------------------------------------------------------
// Desktop rail / drawer status footer
// ---------------------------------------------------------------------------
