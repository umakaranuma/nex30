import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'quote.dart';

/// A look for the home screen widget. Android draws the background from the
/// matching `kural_widget_<id>.xml`; iOS and the text colours come from here.
class WidgetDesign {
  const WidgetDesign({
    required this.id,
    required this.name,
    required this.start,
    required this.middle,
    required this.end,
    required this.border,
    this.text = const Color(0xFFF5F8FB),
    this.muted = const Color(0xFFB8C7D6),
    this.accent = const Color(0xFF59D2CC),
    this.lightLook,
  });

  /// Stored in the reader's settings and checked by the database.
  final String id;
  final String name;

  /// The background blends from the top corner, through [middle], to the
  /// bottom one, as the "Today's thought" card does.
  final Color start;
  final Color middle;
  final Color end;

  List<Color> get colors => [start, middle, end];
  final Color border;
  final Color text;
  final Color muted;
  final Color accent;

  /// What the design turns into when the app is light. Most designs are a
  /// colour of the reader's choosing and look the same either way.
  final WidgetDesign? lightLook;

  WidgetDesign on(Brightness brightness) =>
      brightness == Brightness.light ? lightLook ?? this : this;

  /// Only the first design is free.
  bool get pro => id != widgetDesigns.first.id;
}

const widgetDesigns = <WidgetDesign>[
  WidgetDesign(
    id: 'glass_dark',
    name: 'Deep glass',
    start: Color(0xFF1E4453),
    middle: Color(0xFF17283F),
    end: Color(0xFF24334B),
    border: Color(0xFF416A76),
    lightLook: WidgetDesign(
      id: 'glass_dark',
      name: 'Deep glass',
      start: Color(0xFFE0F3F1),
      middle: Color(0xFFEAF2FA),
      end: Color(0xFFF1F0FA),
      border: Color(0xFFA7D3CF),
      text: Color(0xFF101C2B),
      muted: Color(0xFF46586E),
      accent: Color(0xFF0B736E),
    ),
  ),
  WidgetDesign(
    id: 'midnight',
    name: 'Midnight',
    start: Color(0xFF1B2742),
    middle: Color(0xFF0F1830),
    end: Color(0xFF1F1D42),
    border: Color(0xFF344968),
    accent: Color(0xFF9DB4FF),
  ),
  WidgetDesign(
    id: 'teal',
    name: 'Ocean',
    start: Color(0xFF17525C),
    middle: Color(0xFF0C2F38),
    end: Color(0xFF173E56),
    border: Color(0xFF62D2CB),
    accent: Color(0xFF8CEBE3),
  ),
  WidgetDesign(
    id: 'sunrise',
    name: 'Sunrise',
    start: Color(0xFF8A3B52),
    middle: Color(0xFF52294F),
    end: Color(0xFF3F2A63),
    border: Color(0xFFE8A27C),
    muted: Color(0xFFF0D3D0),
    accent: Color(0xFFFFC59B),
  ),
  WidgetDesign(
    id: 'forest',
    name: 'Forest',
    start: Color(0xFF1F4D3A),
    middle: Color(0xFF122F25),
    end: Color(0xFF1D3F44),
    border: Color(0xFF6FBF8F),
    muted: Color(0xFFC3DACD),
    accent: Color(0xFF9BE3B4),
  ),
  WidgetDesign(
    id: 'rose',
    name: 'Rose dusk',
    start: Color(0xFF6D2F55),
    middle: Color(0xFF3B1F40),
    end: Color(0xFF422A58),
    border: Color(0xFFE58DB4),
    muted: Color(0xFFE9CBDB),
    accent: Color(0xFFFFB0D2),
  ),
  WidgetDesign(
    id: 'paper',
    name: 'Palm leaf',
    start: Color(0xFFFBF1D6),
    middle: Color(0xFFF3E4BC),
    end: Color(0xFFF2DCC2),
    border: Color(0xFFB98F4E),
    text: Color(0xFF3A2708),
    muted: Color(0xFF65491C),
    accent: Color(0xFF824F12),
  ),
  WidgetDesign(
    id: 'ink',
    name: 'Pure black',
    start: Color(0xFF000000),
    middle: Color(0xFF000000),
    end: Color(0xFF000000),
    border: Color(0xFF3A3A3A),
    muted: Color(0xFFB0B0B0),
    accent: Color(0xFFFFFFFF),
  ),
];

WidgetDesign designById(String id) => widgetDesigns.firstWhere(
  (design) => design.id == id,
  orElse: () => widgetDesigns.first,
);

/// "#RRGGBB", the form both native widgets read.
String hexColor(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
        .toUpperCase();

/// The widget as it will look, for the studio and the design gallery.
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({
    super.key,
    required this.design,
    required this.tamil,
    required this.english,
    required this.language,
    this.author = '',
    this.mood,
    this.fontFamily = 'NotoSansTamil',
    this.compact = false,
  });

  final WidgetDesign design;
  final String tamil;
  final String english;
  final String author;
  final String language;

  /// The mood a Pro reader's widget names beside Nex30.
  final String? mood;
  final String fontFamily;

  /// A thumbnail in the gallery.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final englishOnly = language == 'english';
    final line = englishOnly ? english : tamil;
    final look = design.on(Theme.of(context).brightness);
    // As on the home screen: the shorter the thought, the bigger it is set.
    final size = line.length <= 30
        ? 26.0
        : line.length <= 60
        ? 21.0
        : 17.0;
    final art = compact ? 76.0 : 140.0;
    // A picture of the widget, so its words keep their place at any text size.
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: double.infinity,
        height: compact ? null : 200,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: look.colors,
          ),
          border: Border.all(color: look.border),
          borderRadius: BorderRadius.circular(compact ? 14 : 20),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: -art / 4,
              bottom: -art / 4,
              width: art,
              height: art,
              child: CustomPaint(
                painter: _KolamPainter(look.accent.withValues(alpha: 0.2)),
              ),
            ),
            Padding(
              padding: compact
                  ? const EdgeInsets.all(10)
                  : const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          mood == null || compact
                              ? '✦  Nex30'
                              : '✦  Nex30  ·  ${moodEmoji(mood!)} '
                                    '${moodLabel(mood!)}',
                          style: TextStyle(
                            fontSize: compact ? 8 : 12,
                            color: look.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!compact)
                        Text(
                          _today(),
                          style: TextStyle(fontSize: 11, color: look.muted),
                        ),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: LayoutBuilder(
                        builder: (context, box) => FittedBox(
                          fit: BoxFit.scaleDown,
                          // A couplet keeps its own lines, set smaller.
                          child: SizedBox(
                            width: line.contains('\n') ? null : box.maxWidth,
                            child: Text(
                              line,
                              maxLines: compact ? 2 : 4,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: englishOnly
                                    ? 'PlusJakartaSans'
                                    : fontFamily,
                                fontSize: compact ? 11 : size,
                                height: 1.4,
                                color: look.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!compact) ...[
                    CustomPaint(
                      size: const Size(72, 10),
                      painter: _DividerPainter(look.accent),
                    ),
                    const SizedBox(height: 4),
                    if (language == 'bilingual' && english.isNotEmpty)
                      Text(
                        english,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: look.muted),
                      ),
                    if (author.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: look.text.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10, color: look.muted),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "Fri, 11 Dec", as the home screen widget writes it.
  static String _today() {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final now = DateTime.now();
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
  }
}

/// The kolam in the widget's corner, the shape of kural_widget_kolam.xml.
class _KolamPainter extends CustomPainter {
  const _KolamPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    final dot = Paint()..color = color;
    // Drawn on a 100 by 100 sheet, then fitted to the space.
    canvas.scale(size.shortestSide / 100);
    canvas.drawCircle(const Offset(50, 50), 9, line);
    canvas.drawCircle(const Offset(50, 50), 47, line);
    final petal = Path()
      ..moveTo(50, 50)
      ..cubicTo(40, 36, 40, 18, 50, 6)
      ..cubicTo(60, 18, 60, 36, 50, 50);
    for (var i = 0; i < 8; i++) {
      canvas.drawPath(petal, line);
      canvas.save();
      _turn(canvas, math.pi / 8);
      canvas.drawCircle(const Offset(50, 15), 2.4, dot);
      canvas.restore();
      _turn(canvas, math.pi / 4);
    }
  }

  void _turn(Canvas canvas, double angle) {
    canvas
      ..translate(50, 50)
      ..rotate(angle)
      ..translate(-50, -50);
  }

  @override
  bool shouldRepaint(_KolamPainter old) => old.color != color;
}

/// A short line broken by a diamond, between the thought and its meaning.
class _DividerPainter extends CustomPainter {
  const _DividerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(6, 5), const Offset(28, 5), paint);
    canvas.drawLine(const Offset(44, 5), const Offset(66, 5), paint);
    canvas.drawPath(
      Path()
        ..moveTo(36, 1)
        ..lineTo(40, 5)
        ..lineTo(36, 9)
        ..lineTo(32, 5)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_DividerPainter old) => old.color != color;
}
