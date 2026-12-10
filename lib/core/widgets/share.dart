import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

/// Shares what a [RepaintBoundary] with this key is showing, as a picture.
Future<void> shareImage(GlobalKey boundaryKey, String fileName) async {
  final boundary =
      boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) return;
  final image = await boundary.toImage(pixelRatio: 3);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (bytes == null) return;
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(bytes.buffer.asUint8List(), mimeType: 'image/png'),
      ],
      fileNameOverrides: [fileName],
    ),
  );
}
