import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:keyel/ui/l10n/l10n.dart';

/// Platform bridge for update installation.
class OtaPlatform {
  /// Default constructor.
  const new();

  static const MethodChannel _channel = MethodChannel('keyel/platform');

  /// Whether in-app package installation is supported on this platform.
  bool get supportsInAppInstall => !kIsWeb && Platform.isAndroid;

  /// A human label for the current OS.
  String get currentOsLabel {
    if (kIsWeb) return 'Web';
    if (Platform.isAndroid) return 'Android';
    if (Platform.isIOS) return 'iOS';
    if (Platform.isLinux) return 'Linux';
    if (Platform.isMacOS) return 'macOS';
    if (Platform.isWindows) return 'Windows';
    return Platform.operatingSystem;
  }

  /// Preferred release asset extension/name hint for this OS.
  String get preferredAssetHint {
    if (kIsWeb) return '';
    if (Platform.isAndroid) return '.apk';
    if (Platform.isLinux) return '.AppImage';
    if (Platform.isMacOS) return '.dmg';
    if (Platform.isWindows) return '.exe';
    return '';
  }

  /// Checks if Keyel has been granted permission to install unknown apps (Android 8.0+).
  Future<bool> canInstallPackages() async {
    if (!supportsInAppInstall) return false;
    try {
      final res = await _channel.invokeMethod<bool>('canInstallPackages');
      return res ?? true;
    } on PlatformException {
      return true;
    } on MissingPluginException {
      return true;
    }
  }

  /// Opens the Android system settings screen allowing the user to grant
  /// install-unknown-apps permission for Keyel.
  Future<void> openInstallPermissionSettings() async {
    if (!supportsInAppInstall) return;
    try {
      await _channel.invokeMethod<void>('openInstallPermissionSettings');
    } on PlatformException {
      // Best effort
    } on MissingPluginException {
      // Ignored
    }
  }

  /// Hands off the downloaded APK file to Android's PackageInstaller via Intent.
  Future<bool> installApk(String filePath) async {
    if (!supportsInAppInstall) {
      throw UnsupportedError(currentL10n.otaPlatformNotSupported);
    }
    try {
      final res = await _channel.invokeMethod<bool>('installApk', {
        'filePath': filePath,
      });
      return res ?? false;
    } on PlatformException catch (e) {
      throw StateError(e.message ?? currentL10n.otaInstallerUnavailable);
    } on MissingPluginException {
      throw UnsupportedError(currentL10n.otaPlatformNotSupported);
    }
  }
}
