import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:keyel/core/platform/update_notifications.dart';

void main() {
  test(
    'Linux update notification uses notify-send with localized copy',
    () async {
      final calls = <(String, List<String>)>[];
      final platform = DesktopUpdateNotificationPlatform(
        run: (executable, arguments) async {
          calls.add((executable, arguments));
          return ProcessResult(1, 0, '', '');
        },
      );

      expect(await platform.areNotificationsEnabled(), isTrue);
      expect(await platform.requestPermission(), isTrue);
      expect(
        await platform.showUpdateAvailable(version: '3.3.0', channel: 'Stable'),
        isTrue,
      );

      expect(calls, hasLength(2));
      expect(calls.first.$1, equals('sh'));
      final post = calls.last;
      expect(post.$1, equals('notify-send'));
      final body = post.$2.join(' ');
      expect(body, contains('Update available'));
      expect(body, contains('3.3.0'));
      expect(body, contains('Stable'));
    },
  );

  test('desktop notification fails closed on unsupported targets', () async {
    var called = false;
    final platform = DesktopUpdateNotificationPlatform(
      isLinux: false,
      run: (executable, arguments) async {
        called = true;
        return ProcessResult(1, 0, '', '');
      },
    );

    expect(await platform.areNotificationsEnabled(), isFalse);
    expect(await platform.requestPermission(), isFalse);
    expect(
      await platform.showUpdateAvailable(version: '3.3.0', channel: 'Stable'),
      isFalse,
    );
    expect(called, isFalse);
  });

  test('a failing notification command is reported as unavailable', () async {
    final platform = DesktopUpdateNotificationPlatform(
      run: (executable, arguments) async {
        return ProcessResult(1, 1, '', 'notify-send unavailable');
      },
    );

    expect(
      await platform.showUpdateAvailable(version: '3.3.0', channel: 'Stable'),
      isFalse,
    );
  });
}
