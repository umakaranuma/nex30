import 'package:flutter_riverpod/misc.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/services/notification_service.dart';
import 'package:nex30/state/app_controller.dart';

class TestClock {
  TestClock(this.now);
  DateTime now;
}

class SilentNotifications extends NotificationService {
  List<Reminder> scheduled = const [];

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> reschedule(List<Reminder> reminders) async =>
      scheduled = reminders;
}

List<Override> overrides(
  LocalStore store,
  TestClock clock, [
  SilentNotifications? notifications,
]) => [
  localStoreProvider.overrideWithValue(store),
  clockProvider.overrideWithValue(() => clock.now),
  notificationProvider.overrideWithValue(
    notifications ?? SilentNotifications(),
  ),
];
