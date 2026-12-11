import 'package:flutter/material.dart';

import 'kural_controller.dart';
import 'quote_actions.dart';
import 'sheets.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key, required this.controller});
  final KuralController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final saved = controller.allVisible.where(controller.isFavorite).toList();
      return Scaffold(
        appBar: AppBar(title: const Text('Saved thoughts')),
        body: saved.isEmpty
            ? const EmptyNote(
                icon: Icons.favorite_border_rounded,
                text:
                    'Tap the heart on any quote and it will wait for you '
                    'here.',
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                itemCount: saved.length,
                itemBuilder: (context, i) => Padding(
                  key: ValueKey(saved[i].id),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: QuoteTile(quote: saved[i], controller: controller),
                ),
              ),
      );
    },
  );
}
