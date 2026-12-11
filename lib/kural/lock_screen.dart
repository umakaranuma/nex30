import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum LockScreenStatus {
  /// This platform has no lock screen card; iPhone uses a widget instead.
  unavailable,
  off,
  on,

  /// Turned on, but notifications are blocked for the app.
  blocked,
}

/// Today's thought as a silent card on an Android lock screen. The native side
/// is `LockScreenThought.kt`.
class LockScreen {
  static const _channel = MethodChannel('com.fynux.nex30/lock_screen');

  bool get supported => !kIsWeb && Platform.isAndroid;

  Future<LockScreenStatus> status() => _call('status');

  /// Shows the system's permission question when it is needed.
  Future<LockScreenStatus> enable() => _call('enable');

  Future<LockScreenStatus> disable() => _call('disable');

  /// Posts the newest thought, if the reader turned the card on.
  Future<void> refresh() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<Object?>('refresh');
    } on MissingPluginException {
      // The background refresh has no activity; the native alarm covers it.
    }
  }

  /// True when notifications are already allowed, so nothing will be asked.
  Future<bool> allowed() async {
    if (!supported) return false;
    final result = await _channel.invokeMapMethod<String, bool>('status');
    return result?['allowed'] ?? false;
  }

  Future<void> openSettings() async {
    if (supported) await _channel.invokeMethod<void>('openSettings');
  }

  /// Where the phone chooses between full cards and icons only.
  Future<void> openLockScreenSettings() async {
    if (supported) {
      await _channel.invokeMethod<void>('openLockScreenSettings');
    }
  }

  Future<LockScreenStatus> _call(String method) async {
    if (!supported) return LockScreenStatus.unavailable;
    final result = await _channel.invokeMapMethod<String, bool>(method);
    if (result?['enabled'] != true) return LockScreenStatus.off;
    return result?['allowed'] == true
        ? LockScreenStatus.on
        : LockScreenStatus.blocked;
  }
}
