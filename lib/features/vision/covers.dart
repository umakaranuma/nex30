import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/option_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../services/vision_photos.dart';

/// A built-in cover. Drawn in code, so it costs no download or storage.
class Cover {
  const Cover(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;
}

const covers = <Cover>[
  Cover('preset_fitness_01', 'Morning run', Icons.directions_run),
  Cover('preset_fitness_02', 'Strength', Icons.fitness_center),
  Cover('preset_health_01', 'Fresh air', Icons.air),
  Cover('preset_health_02', 'Good food', Icons.restaurant),
  Cover('preset_health_03', 'Rest', Icons.bedtime),
  Cover('preset_calm_01', 'Phone away', Icons.mobile_off),
  Cover('preset_calm_02', 'Quiet mind', Icons.self_improvement),
  Cover('preset_learn_01', 'Reading', Icons.menu_book),
  Cover('preset_learn_02', 'Language', Icons.translate),
  Cover('preset_money_01', 'Savings', Icons.savings),
  Cover('preset_money_02', 'Growth', Icons.trending_up),
  Cover('preset_work_01', 'Side project', Icons.laptop_mac),
  Cover('preset_people_01', 'Together', Icons.groups),
  Cover('preset_style_01', 'Confidence', Icons.checkroom),
  Cover('preset_world_01', 'Adventure', Icons.flight_takeoff),
];

Cover defaultCover(LifeArea area) => covers.firstWhere(
  (c) =>
      c.id ==
      switch (area) {
        LifeArea.digital => 'preset_calm_01',
        LifeArea.learning => 'preset_learn_01',
        LifeArea.confidence => 'preset_style_01',
        LifeArea.money => 'preset_money_01',
        LifeArea.wellbeing => 'preset_health_01',
        LifeArea.fitness => 'preset_fitness_02',
        LifeArea.relationships => 'preset_people_01',
        LifeArea.career => 'preset_work_01',
        LifeArea.other => 'preset_world_01',
      },
);

/// A resolution's own scene: its colour and its picture.
Cover resolutionCover(String id, String title, LifeArea area) {
  final (icon, _) = resolutionArt(id, title, area);
  return Cover('resolution', title, icon);
}

/// A card's picture: their photo, the cover they chose, or one for its area
/// (as when the photo is on another phone).
class CoverImage extends ConsumerWidget {
  const CoverImage({
    super.key,
    required this.image,
    required this.area,
    this.fallback,
  });

  final String? image;
  final LifeArea area;

  /// Shown when there is no photo or chosen cover.
  final Cover? fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = covers.where((c) => c.id == image).firstOrNull;
    final art = CoverArt(cover ?? fallback ?? defaultCover(area));
    final photo = ref.watch(visionPhotosProvider).file(image);
    if (photo == null) return art;
    return Image.file(
      photo,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: 800,
      errorBuilder: (_, _, _) => art,
    );
  }
}

class CoverArt extends StatelessWidget {
  const CoverArt(this.cover, {super.key});

  final Cover cover;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      painter: _Scene(
        cover,
        context.colors.primary,
        Color.alphaBlend(
          context.colors.primary.withValues(alpha: 0.2),
          context.colors.card,
        ),
      ),
      child: LayoutBuilder(
        builder: (_, box) => Center(
          child: Icon(
            cover.icon,
            size: box.biggest.shortestSide * 0.38,
            color: Colors.white.withValues(alpha: 0.95),
          ),
        ),
      ),
    ),
  );
}

/// A sky, a low sun and two hills.
class _Scene extends CustomPainter {
  const _Scene(this.cover, this.top, this.bottom);

  final Cover cover;
  final Color top;
  final Color bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect),
    );
    canvas.drawCircle(
      Offset(w * 0.74, h * 0.34),
      size.shortestSide * 0.17,
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
    final far = Path()
      ..moveTo(0, h * 0.74)
      ..quadraticBezierTo(w * 0.28, h * 0.54, w * 0.62, h * 0.74)
      ..quadraticBezierTo(w * 0.84, h * 0.86, w, h * 0.7)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    final near = Path()
      ..moveTo(0, h * 0.9)
      ..quadraticBezierTo(w * 0.45, h * 0.72, w, h * 0.92)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(far, Paint()..color = Colors.black.withValues(alpha: 0.18));
    canvas.drawPath(
      near,
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );
  }

  @override
  bool shouldRepaint(_Scene old) =>
      old.cover.id != cover.id || old.top != top || old.bottom != bottom;
}
