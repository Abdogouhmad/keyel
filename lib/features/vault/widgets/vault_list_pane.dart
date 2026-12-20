import 'dart:async';

import 'package:flutter/material.dart';
import 'package:keyel/features/entry/vault_entry.dart';
import 'package:keyel/features/vault/vault_list_controller.dart';
import 'package:keyel/features/vault/widgets/vault_alphabetical_sections.dart';
import 'package:keyel/features/vault/widgets/vault_empty_state.dart';
import 'package:keyel/features/vault/widgets/vault_entry_list.dart';
import 'package:keyel/features/vault/widgets/vault_entry_section.dart';
import 'package:keyel/features/vault/widgets/vault_filter_bar.dart';
import 'package:keyel/features/vault/widgets/vault_folder_bar.dart';
import 'package:keyel/features/vault/widgets/vault_header.dart';
import 'package:keyel/features/vault/widgets/vault_search_bar.dart';
import 'package:keyel/features/vault/widgets/vault_selection_bar.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// The scrollable vault list shown when the session is unlocked.
class VaultListPane extends StatelessWidget {
  /// Creates the vault list pane.
  const new({
    required this.controller,
    required this.onLock,
    required this.onNewItem,
    required this.onOpenEntry,
    required this.onQuickActions,
    super.key,
  });

  /// Owns the entries, filters and row selection shown here.
  final VaultListController controller;

  /// Called when the user taps the lock action.
  final VoidCallback onLock;

  /// Called when the user wants to create a new entry.
  final VoidCallback onNewItem;

  /// Called when the user opens an entry.
  final OnVaultEntryOpen onOpenEntry;

  /// Called when the user opens the quick-actions palette.
  final VoidCallback onQuickActions;

  // Must match VaultLayout's predicate: the physical window can be wide while
  // the effective content (chrome removed, 200 % text scale applied) is not.
  bool _isWide(BuildContext context) =>
      maybeEffectiveLayoutOf(context)?.supportsListDetail ??
      WindowSizeClass.of(context).supportsListDetail;

  void _handleRowLongPress(VaultEntry entry) {
    unawaited(Haptics.medium());
    controller.startSelection(entry.id);
  }

  /// Top-bar actions. The shortcuts cheatsheet is desktop-only; the spacing is
  /// conditional too so a hidden button leaves no gap on phones and tablets.
  Widget _topBarActions(BuildContext context) {
    final l10n = l10nOf(context);
    final isDesktop = isDesktopTarget(context);
    final actionSize = isDesktop ? KeyboardShortcutsButton.hitSize : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isDesktop) ...[
          const KeyboardShortcutsButton(),
          const SizedBox(width: KeyelSpacing.xs),
        ],
        KeyelIconHull(
          icon: Icons.bolt_rounded,
          tooltip: l10n.quickActionsTooltip,
          size: actionSize ?? KeyelIconHull.defaultSize,
          iconSize: actionSize == null
              ? KeyelIconHull.defaultIconSize
              : KeyboardShortcutsButton.glyphSize,
          onPressed: onQuickActions,
        ),
        const SizedBox(width: KeyelSpacing.xs),
        KeyelIconHull(
          icon: Icons.lock_rounded,
          tooltip: l10n.actionLockVault,
          size: actionSize ?? KeyelIconHull.defaultSize,
          iconSize: actionSize == null
              ? KeyelIconHull.defaultIconSize
              : KeyboardShortcutsButton.glyphSize,
          onPressed: onLock,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final entries = controller.entries;
    final isWide = _isWide(context);
    final favorites = entries.where((e) => e.favorite).toList();
    final others = entries.where((e) => !e.favorite).toList();
    final config = VaultSectionConfig(
      isWide: isWide,
      selectedEntryId: controller.selectedEntryId,
      onOpenEntry: onOpenEntry,
      onRefresh: controller.load,
      selectionActive: controller.selectionMode,
      selectedIds: controller.selectedIds,
      onToggleSelection: (entry) {
        unawaited(Haptics.selection());
        controller.toggleSelection(entry.id);
      },
      onRowLongPress: _handleRowLongPress,
      onSwipeCopy: (entry) => unawaited(controller.copyPrimarySecret(entry)),
      onSwipeFavorite: (entry) => unawaited(controller.toggleFavorite(entry)),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: controller.selectionMode
              ? VaultSelectionBar(
                  selectedCount: controller.selectedIds.length,
                  allSelected: controller.allSelected,
                  onClose: controller.clearSelection,
                  onSelectAll: controller.toggleSelectAll,
                  onToggleFavorite: () =>
                      unawaited(controller.toggleFavoriteSelection()),
                  onMove: () => unawaited(controller.moveSelection()),
                  onDelete: () => unawaited(controller.deleteSelection()),
                )
              : KeyelTopBar(
                  title: l10n.vaultTopBarTitle,
                  icon: Icons.shield_rounded,
                  trailing: _topBarActions(context),
                ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              KeyelSpacing.lg,
              KeyelSpacing.xs,
              KeyelSpacing.lg,
              KeyelSpacing.md,
            ),
            child: VaultHeader(
              entryCount: entries.length,
              isWide: isWide,
              onNewItem: onNewItem,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: KeyelSpacing.md),
          sliver: SliverToBoxAdapter(
            child: VaultSearchBar(
              query: controller.query,
              onSearchChanged: controller.onSearchChanged,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: KeyelSpacing.md),
            child: VaultFilterBar(
              filter: controller.filter,
              onFilter: controller.setFilter,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: KeyelSpacing.sm),
            child: VaultFolderBar(
              folders: controller.folders,
              selectedFolderId: controller.folderId,
              onFolderChanged: controller.setFolder,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: KeyelSpacing.lg)),
        if (controller.loading)
          _fillSliver(
            KeyelStateMessage(
              kind: KeyelStateMessageKind.loading,
              message: l10n.vaultLoadingList,
            ),
          )
        else if (controller.loadError != null)
          _fillSliver(
            KeyelStateMessage(
              kind: KeyelStateMessageKind.error,
              message: controller.loadError!,
              actionLabel: l10n.actionRetry,
              onAction: () => unawaited(controller.load()),
            ),
          )
        else if (entries.isEmpty)
          _fillSliver(
            VaultEmptyState(
              query: controller.query,
              onClear: controller.clearFilters,
              onAddItem: onNewItem,
            ),
          )
        else if (controller.query.trim().isNotEmpty)
          VaultEntrySection(
            config: config,
            title: l10n.vaultResults,
            count: entries.length,
            entries: entries,
          )
        else ...[
          if (favorites.isNotEmpty)
            VaultEntrySection(
              config: config,
              title: l10n.vaultFilterFavorites,
              count: favorites.length,
              entries: favorites,
              icon: Icons.star_rounded,
            ),
          VaultAlphabeticalSections(entries: others, config: config),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 112)),
      ],
    );
  }

  /// Fills the remaining scroll space with a status/empty view.
  ///
  /// `SliverFillRemaining(hasScrollBody: false)` asks its child for intrinsic
  /// dimensions, which is unsupported by the `LayoutBuilder` inside the shared
  /// state-message and empty-state widgets. A viewport sliver gives the child
  /// tight constraints instead, so the same widgets render in both panes.
  static SliverFillViewport _fillSliver(Widget child) =>
      SliverFillViewport(delegate: SliverChildListDelegate.fixed([child]));
}
