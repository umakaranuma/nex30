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

/// Shown after ticking a step: a note is one tap away, and never required.
///
/// Call it with a context taken before the step was recorded, because the card
/// that was ticked leaves the list.
void offerNote(
  ScaffoldMessengerState messenger,
  NavigatorState navigator,
  AppController app,
  GoalAction action,
  DateTime date,
) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        // Kept short, so large text never buries the screen.
        content: Text(
          'Done: ${action.title}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        duration: const Duration(seconds: 4),
        persist: false,
        action: SnackBarAction(
          label: 'Add note',
          onPressed: () {
            if (navigator.mounted) {
              editNote(navigator.context, app, action, date);
            }
          },
        ),
      ),
    );
}

/// The note recorded for a day, or empty. The marker for a made-up day is not
/// something the person wrote.
String noteOf(ActionLog? log) {
  final note = log?.note ?? '';
  return note == recoveredNote ? '' : note;
}
