import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/models.dart';
import '../../services/vision_photos.dart';

/// A built-in cover. Drawn in code, so it costs no download or storage.
class Cover {
  const Cover(this.id, this.label, this.icon, this.top, this.bottom);

  final String id;
  final String label;
  final IconData icon;
  final Color top;
  final Color bottom;
}

const covers = <Cover>[
  Cover(
    'preset_fitness_01',
    'Morning run',
    Icons.directions_run,
    Color(0xFFF59E0B),
    Color(0xFF7C2D12),
  ),
  Cover(
    'preset_fitness_02',
    'Strength',
    Icons.fitness_center,
    Color(0xFF10B981),
    Color(0xFF064E3B),
  ),
  Cover(
    'preset_health_01',
    'Fresh air',
    Icons.air,
    Color(0xFF38BDF8),
    Color(0xFF0C4A6E),
  ),
  Cover(
    'preset_health_02',
    'Good food',
    Icons.restaurant,
    Color(0xFF84CC16),
    Color(0xFF365314),
  ),
  Cover(
    'preset_health_03',
    'Rest',
    Icons.bedtime,
    Color(0xFF6366F1),
    Color(0xFF1E1B4B),
  ),
  Cover(
    'preset_calm_01',
    'Phone away',
    Icons.mobile_off,
    Color(0xFF14B8A6),
    Color(0xFF134E4A),
  ),
  Cover(
    'preset_calm_02',
    'Quiet mind',
    Icons.self_improvement,
    Color(0xFFA78BFA),
    Color(0xFF3B0764),
  ),
  Cover(
    'preset_learn_01',
    'Reading',
    Icons.menu_book,
    Color(0xFFFB923C),
    Color(0xFF431407),
  ),
  Cover(
    'preset_learn_02',
    'Language',
    Icons.translate,
    Color(0xFF06B6D4),
    Color(0xFF164E63),
  ),
  Cover(
    'preset_money_01',
    'Savings',
    Icons.savings,
    Color(0xFF34D399),
    Color(0xFF022C22),
  ),
  Cover(
    'preset_money_02',
    'Growth',
    Icons.trending_up,
    Color(0xFF22C55E),
    Color(0xFF052E16),
  ),
  Cover(
    'preset_work_01',
    'Side project',
    Icons.laptop_mac,
    Color(0xFF3B82F6),
    Color(0xFF172554),
  ),
  Cover(
    'preset_people_01',
    'Together',
    Icons.groups,
    Color(0xFFF472B6),
    Color(0xFF500724),
  ),
  Cover(
    'preset_style_01',
    'Confidence',
    Icons.checkroom,
    Color(0xFFF43F5E),
    Color(0xFF4C0519),
  ),
  Cover(
    'preset_world_01',
    'Adventure',
    Icons.flight_takeoff,
    Color(0xFF0EA5E9),
    Color(0xFF1E3A8A),
  ),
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

/// A card's picture: their photo, the cover they chose, or one for its area
/// (as when the photo is on another phone).
class CoverImage extends ConsumerWidget {
  const CoverImage({super.key, required this.image, required this.area});

  final String? image;
  final LifeArea area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = covers.where((c) => c.id == image).firstOrNull;
    final art = CoverArt(cover ?? defaultCover(area));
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
      painter: _Scene(cover),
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
  const _Scene(this.cover);

  final Cover cover;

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
          colors: [cover.top, cover.bottom],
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
  bool shouldRepaint(_Scene old) => old.cover.id != cover.id;
}
