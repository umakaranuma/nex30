import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../state/app_controller.dart';
import 'vision_board.dart';

class VisionScreen extends ConsumerWidget {
  const VisionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(appProvider.select((d) => d.today));
    return Scaffold(
      appBar: AppBar(title: const Text('Vision Board')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.xl),
          children: [
            // Late in the year, the year being planned is the next one.
            VisionBoard(year: today.month >= 11 ? today.year + 1 : today.year),
          ],
        ),
      ),
    );
  }
}
