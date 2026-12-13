import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:keyel/core/security/password_strength.dart';
import 'package:keyel/data/vault_session_provider.dart';
import 'package:keyel/features/entry/entry_edit_controller.dart';
import 'package:keyel/features/entry/models/entry_icon.dart';
import 'package:keyel/features/entry/scan/card_scan.dart';
import 'package:keyel/features/entry/scan/card_scan_flow.dart';
import 'package:keyel/features/entry/scan/qr_scanner_screen.dart';
import 'package:keyel/features/entry/vault_entry.dart';
import 'package:keyel/features/entry/widgets/edit/card_section.dart';
import 'package:keyel/features/entry/widgets/edit/custom_fields_section.dart';
import 'package:keyel/features/entry/widgets/edit/icon_picker_sheet.dart';
import 'package:keyel/features/entry/widgets/edit/identity_card.dart';
import 'package:keyel/features/entry/widgets/edit/login_fields.dart';
import 'package:keyel/features/entry/widgets/edit/notes_section.dart';
import 'package:keyel/features/entry/widgets/edit/organization_section.dart';
import 'package:keyel/features/entry/widgets/edit/password_section.dart';
import 'package:keyel/features/entry/widgets/edit/totp_section.dart';
import 'package:keyel/features/entry/widgets/edit/totp_setup_dialog.dart';
import 'package:keyel/features/entry/widgets/edit/username_section.dart';
import 'package:keyel/features/entry/widgets/edit/website_section.dart';
import 'package:keyel/features/folders/folder_picker_sheet.dart';
import 'package:keyel/src/rust/api/models.dart';
import 'package:keyel/src/rust/api/totp.dart' as totp_api;
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// Editor form body: every section between the edit bar and the save button.
///
/// Sections stack in a single column on compact and medium windows and split
/// into two side-by-side columns on expanded and large windows, following
/// the same [WindowSizeClass] breakpoint as the list-detail layout.
class EditFormLayout extends ConsumerStatefulWidget {
  /// Creates the editor form body.
  const new({
    required this.controller,
    required this.kind,
    required this.onKindChanged,
    required this.favorite,
    required this.onFavoriteChanged,
    required this.folderId,
    required this.onFolderChanged,
    this.showKindSelector = true,
    this.autofocusTitle = false,
    super.key,
  });

  /// Owns the text controllers behind the editor fields.
  final EntryEditController controller;

  /// Kind of entry being edited; drives the visible sections.
  final VaultEntryKind kind;

  /// Whether the kind segmented control is shown above the fields.
  ///
  /// New entries already picked their kind in the add-item sheet, so the
  /// editor hides the selector to avoid asking the same question twice.
  final bool showKindSelector;

  /// Focuses the title field as soon as the editor opens.
  final bool autofocusTitle;

  /// Called when the entry kind selector changes.
  final ValueChanged<VaultEntryKind> onKindChanged;

  /// Whether the entry is pinned to favorites.
  final bool favorite;

  /// Called when the favorites switch changes.
  final ValueChanged<bool> onFavoriteChanged;

  /// Id of the folder the entry is filed under, or `null` for none.
  final String? folderId;

  /// Called when a different folder is picked for the entry.
  final ValueChanged<String?> onFolderChanged;

  @override
  ConsumerState<EditFormLayout> createState() => _EditFormLayoutState();
}

class _EditFormLayoutState extends ConsumerState<EditFormLayout> {
  bool _obscurePassword = true;
  List<FolderDto> _folders = [];
  late PasswordStrength _strength;

  @override
  void initState() {
    super.initState();
    _strength = PasswordStrength.estimate(widget.controller.password.text);
    unawaited(_loadFolders());
  }

  Future<void> _loadFolders() async {
    try {
      final folders = await ref.read(vaultRepositoryProvider).listFolders();
      if (!mounted) return;
      setState(() => _folders = folders);
    } on Object catch (_) {
      // The picker simply stays empty if folders cannot be loaded.
    }
  }

  String get _folderName {
    final id = widget.folderId;
    if (id == null) return l10nOf(context).entryNoFolder;
    for (final folder in _folders) {
      if (folder.id == id) return folder.name;
    }
    return l10nOf(context).entryFolder;
  }

  Future<void> _chooseFolder() async {
    final selection = await showFolderPicker(
      context: context,
      folders: _folders,
      selectedId: widget.folderId,
    );
    if (selection == null || !mounted) return;
    widget.onFolderChanged(selection.id);
    unawaited(_loadFolders());
  }

  void _refreshStrength() {
    _strength = PasswordStrength.estimate(widget.controller.password.text);
  }

  void _generatePassword() {
    final generated = widget.controller.generatePassword();
    if (generated == null) return;
    setState(() {
      widget.controller.password.text = generated;
      // A freshly generated password stays masked; revealing it is always an
      // explicit tap on the visibility toggle.
      _refreshStrength();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final twoColumns = WindowSizeClass.ofEffective(context).supportsListDetail;

    return KeyelContent(
      maxWidth: twoColumns ? KeyelContentWidth.page : KeyelContentWidth.form,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          context.pageMargin,
          KeyelSpacing.xs,
          context.pageMargin,
          KeyelSpacing.lg,
        ),
        children: [
          if (widget.showKindSelector) ...[
            KeyelSegmentedControl<VaultEntryKind>(
              selected: widget.kind,
              onChanged: widget.kind == VaultEntryKind.passkey
                  ? (_) {}
                  : widget.onKindChanged,
              options: widget.kind == VaultEntryKind.passkey
                  ? [
                      KeyelSegmentOption(
                        value: VaultEntryKind.passkey,
                        label: l10n.entryKindPasskey,
                        icon: Icons.vpn_key_rounded,
                      ),
                    ]
                  : [
                      KeyelSegmentOption(
                        value: VaultEntryKind.login,
                        label: l10n.entryKindLogin,
                        icon: Icons.key_rounded,
                      ),
                      KeyelSegmentOption(
                        value: VaultEntryKind.card,
                        label: l10n.entryKindCard,
                        icon: Icons.credit_card_rounded,
                      ),
                      KeyelSegmentOption(
                        value: VaultEntryKind.note,
                        label: l10n.entryKindNote,
                        icon: Icons.description_rounded,
                      ),
                    ],
            ),
            const SizedBox(height: KeyelSpacing.lg),
          ],
          IdentityCard(
            icon: resolveEntryIcon(widget.controller.iconKey, widget.kind),
            titleController: widget.controller.title,
            autofocusTitle: widget.autofocusTitle,
            onIconTap: () async {
              final selected = await IconPickerSheet.show(
                context,
                currentKey: widget.controller.iconKey,
                kind: widget.kind,
                title: widget.controller.title.text,
              );
              if (selected != null) {
                widget.controller.setIconKey(
                  selected.isEmpty ? null : selected,
                );
              }
            },
          ),
          const SizedBox(height: KeyelSpacing.md),
          if (twoColumns) _buildColumns() else ..._stackedSections(),
          const SizedBox(height: KeyelSpacing.lg),
        ],
      ),
    );
  }

  /// Two side-by-side columns used on expanded windows.
  Widget _buildColumns() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Column(children: _primarySections())),
        const SizedBox(width: KeyelSpacing.md),
        Expanded(child: Column(children: _secondarySections())),
      ],
    );
  }

  /// Sections carrying the entry's core content; the left column.
  List<Widget> _primarySections() => switch (widget.kind) {
    VaultEntryKind.login => [
      _usernameSection(),
      const SizedBox(height: KeyelSpacing.md),
      _passwordSection(),
      const SizedBox(height: KeyelSpacing.md),
      TotpSection(
        onScan: _scanQr,
        onManual: _enterTotpManually,
        onRemove: _removeTotp,
        configured: _totpConfigured,
        summary: _totpSummary,
      ),
    ],
    VaultEntryKind.card => [_cardSection()],
    VaultEntryKind.note => [_noteContentSection()],
    VaultEntryKind.passkey => [_passkeyInfoSection()],
  };

  /// Sections organizing and annotating the entry; the right column.
  List<Widget> _secondarySections() => switch (widget.kind) {
    VaultEntryKind.login => [
      _websiteSection(),
      const SizedBox(height: KeyelSpacing.md),
      _organizationSection(),
      const SizedBox(height: KeyelSpacing.md),
      _customFieldsSection(),
      const SizedBox(height: KeyelSpacing.md),
      _notesSection(),
    ],
    VaultEntryKind.card => [
      _organizationSection(),
      const SizedBox(height: KeyelSpacing.md),
      _customFieldsSection(),
      const SizedBox(height: KeyelSpacing.md),
      _notesSection(),
    ],
    VaultEntryKind.note => [
      _organizationSection(),
      const SizedBox(height: KeyelSpacing.md),
      _customFieldsSection(),
    ],
    VaultEntryKind.passkey => [
      _organizationSection(),
      const SizedBox(height: KeyelSpacing.md),
      _customFieldsSection(),
      const SizedBox(height: KeyelSpacing.md),
      _notesSection(),
    ],
  };

  /// All sections stacked in a single column on narrow windows.
  List<Widget> _stackedSections() => switch (widget.kind) {
    VaultEntryKind.login => [
      LoginFields(
        usernameController: widget.controller.username,
        passwordController: widget.controller.password,
        strength: _strength,
        obscure: _obscurePassword,
        onToggleObscure: _toggleObscure,
        onChanged: (_) => setState(() {}),
        onGenerate: _generatePassword,
        websiteController: widget.controller.website,
        onScan: _scanQr,
        onManual: _enterTotpManually,
        onRemove: _removeTotp,
        totpConfigured: _totpConfigured,
        totpSummary: _totpSummary,
      ),
      const SizedBox(height: KeyelSpacing.md),
      _organizationSection(),
      const SizedBox(height: KeyelSpacing.md),
      _customFieldsSection(),
      const SizedBox(height: KeyelSpacing.md),
      _notesSection(),
    ],
    VaultEntryKind.card => [
      _cardSection(),
      const SizedBox(height: KeyelSpacing.md),
      _organizationSection(),
      const SizedBox(height: KeyelSpacing.md),
      _customFieldsSection(),
      const SizedBox(height: KeyelSpacing.md),
      _notesSection(),
    ],
    VaultEntryKind.note => [
      _noteContentSection(),
      const SizedBox(height: KeyelSpacing.md),
      _organizationSection(),
      const SizedBox(height: KeyelSpacing.md),
      _customFieldsSection(),
    ],
    VaultEntryKind.passkey => [
      _passkeyInfoSection(),
      const SizedBox(height: KeyelSpacing.md),
      _organizationSection(),
      const SizedBox(height: KeyelSpacing.md),
      _customFieldsSection(),
      const SizedBox(height: KeyelSpacing.md),
      _notesSection(),
    ],
  };

  Widget _usernameSection() =>
      UsernameSection(controller: widget.controller.username);

  Widget _passwordSection() => PasswordSection(
    controller: widget.controller.password,
    strength: _strength,
    obscure: _obscurePassword,
    onToggleObscure: _toggleObscure,
    onChanged: (_) => setState(_refreshStrength),
    onGenerate: _generatePassword,
  );

  Widget _websiteSection() =>
      WebsiteSection(controller: widget.controller.website);

  Widget _cardSection() => CardSection(
    numberController: widget.controller.cardNumber,
    expiryController: widget.controller.cardExpiry,
    cardholderController: widget.controller.cardholder,
    cvvController: widget.controller.cardCvv,
    onScan: CardScanService.isSupported ? () => unawaited(_scanCard()) : null,
  );

  Widget _notesSection() => NotesSection(
    controller: widget.controller.notes,
    minLines: 3,
    label: l10nOf(context).entrySecureNotes,
  );

  Widget _noteContentSection() => NotesSection(
    controller: widget.controller.notes,
    minLines: 8,
    label: l10nOf(context).entrySecureNote,
  );

  Widget _organizationSection() => OrganizationSection(
    favorite: widget.favorite,
    folder: _folderName,
    onFavoriteChanged: widget.onFavoriteChanged,
    onFolderTap: () => unawaited(_chooseFolder()),
  );

  Widget _customFieldsSection() =>
      CustomFieldsSection(controller: widget.controller);

  void _toggleObscure() {
    setState(() => _obscurePassword = !_obscurePassword);
  }

  bool get _totpConfigured =>
      widget.controller.totpSecret.text.trim().isNotEmpty;

  String get _totpSummary {
    final alg = switch (widget.controller.totpAlgorithm) {
      TotpAlgorithmDto.sha1 => 'SHA-1',
      TotpAlgorithmDto.sha256 => 'SHA-256',
      TotpAlgorithmDto.sha512 => 'SHA-512',
    };
    return '$alg · ${widget.controller.totpDigits} · ${widget.controller.totpPeriod}s';
  }

  Future<void> _scanQr() async {
    final l10n = l10nOf(context);
    if (!QrScannerScreen.isSupported) {
      showKeyelSnack(
        context,
        l10n.entryQrScanUnavailable,
        icon: Icons.qr_code_scanner_rounded,
      );
      return;
    }

    final result = await QrScannerScreen.show(context);
    if (result == null || !mounted) return;

    switch (result) {
      case QrManualEntryRequested():
        await _enterTotpManually();
      case QrCodeScanned(:final value):
        try {
          final config = await totp_api.parseOtpauth(uri: value);
          if (!mounted) return;
          setState(() => widget.controller.setTotpConfig(config));
          showKeyelSnack(
            context,
            l10n.entryTotpReady,
            icon: Icons.verified_user_rounded,
          );
        } on Object {
          if (!mounted) return;
          showKeyelSnack(
            context,
            l10n.entryQrScanInvalid,
            icon: Icons.error_outline_rounded,
          );
        }
    }
  }

  void _removeTotp() {
    setState(() => widget.controller.totpSecret.clear());
    showKeyelSnack(
      context,
      l10nOf(context).entryTotpRemoved,
      icon: Icons.remove_circle_outline_rounded,
    );
  }

  Future<void> _scanCard() async {
    final scanned = await requestCardScan(context);
    if (scanned == null || !mounted) return;
    final fields = scanned.fields;
    setState(() {
      if (fields.number != null) {
        widget.controller.cardNumber.text = fields.number!;
      }
      if (fields.expiry != null) {
        widget.controller.cardExpiry.text = fields.expiry!;
      }
      if (fields.cardholder != null) {
        widget.controller.cardholder.text = fields.cardholder!;
      }
    });
  }

  Future<void> _enterTotpManually() async {
    final config = await TotpSetupDialog.show(
      context,
      initialValue: widget.controller.totpSecret.text,
      initialAlgorithm: widget.controller.totpAlgorithm,
      initialDigits: widget.controller.totpDigits,
      initialPeriod: widget.controller.totpPeriod,
    );
    if (config == null || !mounted) return;
    setState(() => widget.controller.setTotpConfig(config));
    showKeyelSnack(
      context,
      l10nOf(context).entryTotpReady,
      icon: Icons.verified_user_rounded,
    );
  }

  Widget _passkeyInfoSection() {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(KeyelSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(KeyelRadii.card),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.vpn_key_rounded, color: scheme.primary),
          const SizedBox(width: KeyelSpacing.sm),
          Expanded(
            child: Text(
              l10nOf(context).entryPasskeyInfo,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
