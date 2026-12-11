import 'package:flutter/material.dart';

import '../../core/widgets/ui.dart';
import 'notes_view.dart';

class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My notes')),
    body: const PageWidth(child: NotesView()),
  );
}
