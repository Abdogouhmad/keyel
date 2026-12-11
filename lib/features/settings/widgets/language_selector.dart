import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:keyel/features/settings/widgets/settings_dialogs.dart';
import 'package:keyel/features/settings/widgets/settings_widgets.dart';
import 'package:keyel/l10n/generated/app_localizations.dart';
import 'package:keyel/ui/l10n/l10n.dart';
import 'package:keyel/ui/l10n/locale_provider.dart';

const _languageOptions = ['system', 'en', 'fr'];

/// Human-readable label for the active [locale].
String currentLanguageLabel(AppLocalizations l10n, Locale? locale) {
  if (locale == null) return l10n.languageFollowSystem;
  return locale.languageCode == 'fr'
      ? l10n.languageFrench
      : l10n.languageEnglish;
}

/// Shows the language picker dialog and updates [localeProvider].
Future<void> showLanguagePickerDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = l10nOf(context);
  final locale = ref.read(localeProvider);
  final selected = await showKeyelRadioDialog<String>(
    context: context,
    title: l10n.settingsLanguageTitle,
    current: locale?.languageCode ?? 'system',
    options: _languageOptions,
    label: (dialogContext, id) => _optionLabel(l10nOf(dialogContext), id),
  );
  if (selected == null || !context.mounted) return;
  ref.read(localeProvider.notifier).setLocaleId(selected);
}

String _optionLabel(AppLocalizations l10n, String id) => switch (id) {
  'en' => l10n.languageEnglish,
  'fr' => l10n.languageFrench,
  _ => l10n.languageFollowSystem,
};

/// Settings row that switches the app language without a restart.
class LanguageSelector extends ConsumerWidget {
  /// Creates the language row.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final locale = ref.watch(localeProvider);

    return SettingsRow(
      icon: Icons.language_rounded,
      title: l10n.settingsLanguageTitle,
      subtitle: l10n.settingsLanguageSubtitle,
      trailing: Text(currentLanguageLabel(l10n, locale)),
      onTap: () => showLanguagePickerDialog(context, ref),
    );
  }
}
