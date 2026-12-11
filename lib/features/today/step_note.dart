import 'package:flutter/material.dart';

import '../../core/widgets/pickers.dart';
import '../../domain/sprint.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';

/// Asks for, or changes, the note on one step for one day.
Future<void> editNote(
  BuildContext context,
  AppController app,
  GoalAction action,
  DateTime date, {
  String initial = '',
}) async {
  final note = await askText(
    context,
    title: 'Note: ${action.title}',
    initial: initial,
    maxLength: 200,
  );
  if (note != null) await app.addNote(action, note, date: date);
}

/// The note recorded for a day, or empty. The marker for a made-up day is not
/// something the person wrote.
String noteOf(ActionLog? log) {
  final note = log?.note ?? '';
  return note == recoveredNote ? '' : note;
}
