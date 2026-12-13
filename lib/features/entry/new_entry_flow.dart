import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:keyel/core/router/keyel_routes.dart';
import 'package:keyel/features/entry/scan/card_scan_flow.dart';
import 'package:keyel/features/entry/widgets/new_entry_sheet.dart';

/// Shows the type picker and opens the matching editor.
///
/// The future completes when the editor closes, so callers can refresh their
/// list exactly once the user is done.
Future<void> openNewEntryFlow(BuildContext context) async {
  final choice = await showNewEntrySheet(context);
  if (choice == null || !context.mounted) return;

  switch (choice) {
    case NewEntryChoice.login:
    case NewEntryChoice.card:
    case NewEntryChoice.note:
      await context.push('${KeyelRoutes.newEntry}?kind=${choice.name}');
    case NewEntryChoice.scanCard:
      await startCardScanAndEdit(context);
    case NewEntryChoice.scanCardFromGallery:
      await startCardScanAndEdit(context, source: ImageSource.gallery);
  }
}
