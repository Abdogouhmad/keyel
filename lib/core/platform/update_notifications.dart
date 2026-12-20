import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:keyel/ui/l10n/l10n.dart';

/// Platform bridge for local "update available" notifications.
///
/// Android implements this natively through `keyel/notifications`; Linux uses
/// the desktop notification daemon through `notify-send`. Other desktop and
/// test environments simply report that notifications are unavailable.
abstract class UpdateNotificationPlatform {
  /// Creates a notification platform adapter.
  const new();

  /// Whether the OS currently allows Keyel to post notifications.
  Future<bool> areNotificationsEnabled();

  /// Asks the OS for notification permission, returning the granted state.
  Future<bool> requestPermission();

  /// Posts a notification for [version] on [channel], returning success.
  Future<bool> showUpdateAvailable({
    required String version,
    required String channel,
  });
}

/// Method-channel implementation backed by the Android notification bridge.
class MethodChannelUpdateNotificationPlatform
    implements UpdateNotificationPlatform {
  /// Creates the bridge with the app's notification channel.
  const new();

  static const _channel = MethodChannel('keyel/notifications');

  @override
  Future<bool> areNotificationsEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('areNotificationsEnabled') ??
          false;
    } on Object catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } on Object catch (_) {
      return false;
    }
  }

  @override
  Future<bool> showUpdateAvailable({
    required String version,
    required String channel,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('showUpdate', <String, Object?>{
            'version': version,
            'channel': channel,
          }) ??
          false;
    } on Object catch (_) {
      return false;
    }
  }
}

/// Result of a spawned command, matching [Process.run] for tests.
typedef NotificationProcessRun = Future<ProcessResult> Function(
  String executable,
  List<String> arguments,
);

/// Linux desktop adapter backed by the freedesktop notification daemon.
///
/// `notify-send` is part of libnotify and available on virtually every Linux
/// desktop. It is invoked with a fixed executable and argument list, so no user
/// or network data can be interpreted by a shell. A missing daemon is harmless:
/// the in-app update banner remains the primary notification surface.
class DesktopUpdateNotificationPlatform implements UpdateNotificationPlatform {
  /// Creates the adapter, allowing tests to replace the process runner.
  const new({this.run = _runProcess, this.isLinux = true});

  /// Spawns a short-lived command.
  final NotificationProcessRun run;

  /// Whether the current target supports desktop notifications.
  final bool isLinux;

  static Future<ProcessResult> _runProcess(
    String executable,
    List<String> arguments,
  ) => Process.run(executable, arguments);

  @override
  Future<bool> areNotificationsEnabled() async {
    if (!isLinux) return false;
    try {
      // Fixed command: no user or network data reaches a shell.
      final result = await run('sh', <String>[
        '-c',
        'command -v notify-send >/dev/null 2>&1',
      ]);
      return result.exitCode == 0;
    } on Object catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async => isLinux;

  @override
  Future<bool> showUpdateAvailable({
    required String version,
    required String channel,
  }) async {
    if (!isLinux) return false;
    try {
      final result = await run('notify-send', <String>[
        '-a',
        'Keyel',
        currentL10n.otaUpdateAvailableTitle,
        currentL10n.otaAvailableSubtitle(version, channel),
      ]);
      return result.exitCode == 0;
    } on Object catch (_) {
      return false;
    }
  }
}

/// Injectable notification adapter used by the OTA notifier and tests.
final updateNotificationProvider = Provider<UpdateNotificationPlatform>((ref) {
  if (Platform.isAndroid) {
    return const MethodChannelUpdateNotificationPlatform();
  }
  return DesktopUpdateNotificationPlatform(isLinux: Platform.isLinux);
});
