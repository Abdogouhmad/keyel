import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:keyel/features/entry/widgets/edit/section.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// Multi-line secure notes field with a live character count and a
/// distraction-free full-screen editor.
class NotesSection extends StatefulWidget {
  /// Creates the notes section.
  const new({
    required this.controller,
    required this.minLines,
    required this.label,
    super.key,
  });

  /// Controller for the notes field.
  final TextEditingController controller;

  /// Minimum visible lines of the notes field.
  final int minLines;

  /// Label shown on the notes field.
  final String label;

  @override
  State<NotesSection> createState() => _NotesSectionState();
}

class _NotesSectionState extends State<NotesSection> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant NotesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _openFullScreenEditor() async {
    await showDialog<void>(
      context: context,
      builder: (_) =>
          _NoteEditorDialog(controller: widget.controller, label: widget.label),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = l10nOf(context);
    final length = widget.controller.text.characters.length;

    return EditSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.notes_rounded,
                  size: 17,
                  color: scheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: KeyelSpacing.sm + 2),
              Expanded(
                child: Text(
                  widget.label,
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                l10n.entryNoteCharacters(length),
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: KeyelSpacing.xs),
              KeyelIconHull(
                icon: Icons.open_in_full_rounded,
                tooltip: l10n.entryNoteExpand,
                onPressed: _openFullScreenEditor,
                size: 36,
                iconSize: 17,
              ),
            ],
          ),
          const SizedBox(height: KeyelSpacing.sm + 2),
          TextField(
            controller: widget.controller,
            minLines: widget.minLines,
            maxLines: math.max(widget.minLines + 4, 12),
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            style: textTheme.bodyLarge?.copyWith(height: 1.5),
            decoration: InputDecoration(
              hintText: l10n.entryNotesHint,
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen distraction-free notes editor.
class _NoteEditorDialog extends StatefulWidget {
  const new({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  State<_NoteEditorDialog> createState() => _NoteEditorDialogState();
}

class _NoteEditorDialogState extends State<_NoteEditorDialog> {
  late final TextEditingController _controller = widget.controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = l10nOf(context);
    final length = _controller.text.characters.length;

    return Dialog.fullscreen(
      backgroundColor: scheme.surface,
      child: Scaffold(
        backgroundColor: scheme.surface,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  KeyelSpacing.md,
                  KeyelSpacing.xs,
                  KeyelSpacing.sm,
                  KeyelSpacing.xs,
                ),
                child: Row(
                  children: [
                    Icon(Icons.notes_rounded, size: 20, color: scheme.primary),
                    const SizedBox(width: KeyelSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.label,
                            style: textTheme.titleMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            l10n.entryNoteCharacters(length),
                            style: textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    KeyelPillButton(
                      label: l10n.entryNoteDone,
                      icon: Icons.check_rounded,
                      height: 42,
                      expand: false,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: scheme.outlineVariant),
              Expanded(
                child: KeyelContent(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.pageMargin,
                      KeyelSpacing.md,
                      context.pageMargin,
                      KeyelSpacing.md,
                    ),
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      expands: true,
                      maxLines: null,
                      textAlignVertical: TextAlignVertical.top,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      style: textTheme.bodyLarge?.copyWith(height: 1.55),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                        hintText: l10n.entryNoteEditorHint,
                        hintStyle: textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
