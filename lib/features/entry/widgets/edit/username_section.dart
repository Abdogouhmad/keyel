import 'package:flutter/material.dart';

import 'package:keyel/features/entry/widgets/edit/section.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// Username field for login entries.
class UsernameSection extends StatelessWidget {
  /// Creates the username section.
  const new({required this.controller, super.key});

  /// Controller for the username field.
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = l10nOf(context);

    return EditSection(
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(
          labelText: l10n.entryUsernameOrEmail,
          hintText: 'username@domain.com',
          suffixIcon: Icon(
            Icons.alternate_email_rounded,
            size: 18,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
