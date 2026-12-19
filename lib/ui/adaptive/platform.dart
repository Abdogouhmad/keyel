import 'package:flutter/material.dart';

/// Whether the current app UI is running on a desktop target.
///
/// This reads the resolved [ThemeData.platform] instead of the host OS so the
/// behaviour is explicit and testable: a desktop-styled surface can opt in,
/// while the default phone/tablet UI never shows desktop-only chrome.
bool isDesktopTarget(BuildContext context) =>
    switch (Theme.of(context).platform) {
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => true,
      _ => false,
    };
