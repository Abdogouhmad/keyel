import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:keyel/core/focus/keyel_search_focus.dart';
import 'package:keyel/data/ui_settings_provider.dart';
import 'package:keyel/features/vault/widgets/vault_recent_search.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// The vault search field plus its recent-search chips.
///
/// Tracks whether the field is focused so recent searches only appear while
/// the user is looking at an empty query, and commits finished queries to
/// [UiSettingsNotifier.rememberSearch] when the field is left or cleared.
class VaultSearchBar extends ConsumerStatefulWidget {
  /// Creates the search field area.
  const new({required this.query, required this.onSearchChanged, super.key});

  /// The query the list is currently filtered by.
  final String query;

  /// Called with the search text whenever it changes.
  final ValueChanged<String> onSearchChanged;

  @override
  ConsumerState<VaultSearchBar> createState() => _VaultSearchBarState();
}

class _VaultSearchBarState extends ConsumerState<VaultSearchBar> {
  final _searchController = TextEditingController();
  bool _searchFocused = false;
  String _previousQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(VaultSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The filters were reset elsewhere (for example the empty state's
    // "Clear filters" button); clear the text field to match.
    if (widget.query.trim().isEmpty && _searchController.text.isNotEmpty) {
      _commitPendingSearch();
      _searchController.clear();
      _previousQuery = '';
    }
  }

  void _handleSearchChanged(String value) {
    // Backspacing the whole query counts as finishing that search.
    if (_previousQuery.trim().isNotEmpty && value.trim().isEmpty) {
      _commitPendingSearch();
    }
    _previousQuery = value;
    widget.onSearchChanged(value);
  }

  void _handleFocusChanged(bool focused) {
    // Leaving the field (keyboard "search", tapping elsewhere) commits the
    // query that was just run.
    if (!focused) _commitPendingSearch();
    setState(() => _searchFocused = focused);
  }

  void _commitPendingSearch() {
    final term = _searchController.text.trim();
    if (term.isEmpty) return;
    ref.read(uiSettingsProvider.notifier).rememberSearch(term);
  }

  void _runRecentSearch(String term) {
    _searchController.text = term;
    _previousQuery = term;
    widget.onSearchChanged(term);
  }

  void _clearSearch() {
    _commitPendingSearch();
    _searchController.clear();
    _previousQuery = '';
    widget.onSearchChanged('');
  }

  Widget _buildTrailing(ColorScheme scheme) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _searchController,
      builder: (context, value, _) {
        if (value.text.isEmpty) {
          return Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.verified_user_rounded,
              size: 20,
              color: scheme.primary,
            ),
          );
        }
        return KeyelIconHull(
          icon: Icons.close_rounded,
          tooltip: l10nOf(context).actionClear,
          background: scheme.surfaceContainerHighest,
          foreground: scheme.onSurface,
          onPressed: _clearSearch,
        );
      },
    );
  }

  bool get _showRecentSearches => _searchFocused && widget.query.trim().isEmpty;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final focusNode = ref.watch(vaultSearchFocusProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Focus(
          onFocusChange: _handleFocusChanged,
          child: KeyelSearchField(
            controller: _searchController,
            focusNode: focusNode,
            hintText: l10nOf(context).vaultSearchHint,
            onChanged: _handleSearchChanged,
            trailing: _buildTrailing(scheme),
          ),
        ),
        if (_showRecentSearches)
          VaultRecentSearches(onSelected: _runRecentSearch),
      ],
    );
  }
}
