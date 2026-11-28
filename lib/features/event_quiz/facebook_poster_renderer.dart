import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:qr_flutter/qr_flutter.dart';

import 'event_quiz_models.dart';

/// Renders a crisp 1200x630 (`1.91:1`) Open Graph poster banner for Facebook, Messenger,
/// Viber, and LinkedIn link shares so Facebook displays the FULL illustrated poster
/// (rescue heroes + event title + CTA button + scannable QR code) with ZERO cropping,
/// and turns the entire image into a clickable link to the quiz.
Future<Uint8List> renderFacebookClickableCardPng({
  required QuizEvent event,
  Uint8List? backgroundImageBytes,
}) async {
  const double width = 1200;
  const double height = 630;

  final Uint8List bgBytes = backgroundImageBytes ??
      (await rootBundle.load('assets/images/quiz_poster_bg.jpg'))
          .buffer
          .asUint8List();
  final ui.Codec codec = await ui.instantiateImageCodec(bgBytes);
  final ui.FrameInfo frame = await codec.getNextFrame();
  final ui.Image bgImage = frame.image;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, width, height));

  // 1. Deep navy background base
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, width, height),
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        const Offset(width, height),
        const [Color(0xFF0A121E), Color(0xFF0F1B2C), Color(0xFF09101B)],
        const [0.0, 0.55, 1.0],
      ),
  );

  // 2. Draw illustrated rescue heroes on left side (x: 0..640) from the clean vertical template
  // In quiz_poster_bg.jpg (896x1200), the heroes + snowy pines + market lights sit around y: 250..1120.
  final double srcTop = bgImage.height * 0.22;
  final double srcBottom = bgImage.height * 0.94;
  final Rect srcRect = Rect.fromLTRB(
    0,
    srcTop,
    bgImage.width.toDouble(),
    srcBottom,
  );
  const Rect dstRect = Rect.fromLTWH(0, 18, 650, height - 36);
  canvas.drawImageRect(
    bgImage,
    srcRect,
    dstRect,
    Paint()..filterQuality = FilterQuality.high,
  );

  // Smooth horizontal fade from left illustration into dark right info panel
  canvas.drawRect(
    const Rect.fromLTWH(340, 0, 340, height),
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(340, 0),
        const Offset(655, 0),
        const [
          Color(0x000D1724),
          Color(0xAA0D1724),
          Color(0xF20D1724),
          Color(0xFF0D1724),
        ],
        const [0.0, 0.48, 0.82, 1.0],
      ),
  );
  canvas.drawRect(
    const Rect.fromLTWH(645, 0, width - 645, height),
    Paint()..color = const Color(0xFF0D1724),
  );

  // Warm ambient orange glow behind right panel
  canvas.drawCircle(
    const Offset(910, 315),
    290,
    Paint()
      ..shader = ui.Gradient.radial(
        const Offset(910, 315),
        290,
        const [Color(0x28EA580C), Color(0x00EA580C)],
      ),
  );

  // 3. Top & Bottom Diagonal Hazard Stripes (signature look)
  _drawHazardBar(canvas, const Rect.fromLTWH(0, 0, width, 20));
  _drawHazardBar(canvas, const Rect.fromLTWH(0, height - 20, width, 20));

  // 4. Right Panel Content (x: 475..1162, center X = 818)
  const double panelLeft = 475;
  const double panelRight = 1162;
  const double panelWidth = panelRight - panelLeft;
  const double panelCenterX = panelLeft + panelWidth / 2;

  // 4a. Top Orange Pill Badge: "VÉSZHELYZETI KVÍZ"
  const Rect badgeRect = Rect.fromLTWH(panelCenterX - 148, 42, 296, 38);
  final RRect badgeRRect =
      RRect.fromRectAndRadius(badgeRect, const Radius.circular(999));
  canvas.drawRRect(
    badgeRRect.shift(const Offset(0, 3)),
    Paint()
      ..color = const Color(0x88000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
  );
  canvas.drawRRect(
    badgeRRect,
    Paint()
      ..shader = ui.Gradient.linear(
        badgeRect.centerLeft,
        badgeRect.centerRight,
        const [Color(0xFFD94A12), Color(0xFFEA580C), Color(0xFFD94A12)],
        const [0.0, 0.5, 1.0],
      ),
  );
  canvas.drawRRect(
    badgeRRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = const Color(0x99FFB07A),
  );
  _drawText(
    canvas,
    text: '❓  VÉSZHELYZETI KVÍZ',
    center: badgeRect.center,
    maxWidth: 280,
    style: const TextStyle(
      color: Color(0xFFFFFFFF),
      fontSize: 17,
      fontWeight: FontWeight.w900,
      letterSpacing: 1.2,
    ),
  );

  // 4b. Dynamic Multi-Tone Event Title (1 or 2 lines, auto-scaled to fit width)
  final double titleBottomY = _drawDynamicTitle(
    canvas,
    rawTitle: event.title,
    centerX: panelCenterX,
    topY: 94,
    maxWidth: panelWidth,
  );

  // Glowing horizontal laser flare below title
  final double flareY = titleBottomY + 14;
  canvas.drawRect(
    Rect.fromCenter(
      center: Offset(panelCenterX, flareY),
      width: 420,
      height: 3,
    ),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset(panelCenterX - 210, flareY),
        Offset(panelCenterX + 210, flareY),
        const [
          Color(0x00EA580C),
          Color(0xFFEA580C),
          Color(0xFFFDE68A),
          Color(0xFFEA580C),
          Color(0x00EA580C),
        ],
        const [0.0, 0.25, 0.5, 0.75, 1.0],
      ),
  );

  // 5. Lower Right Split: Callout + Orange CTA Button (left) & Glowing QR Card (right)
  final double contentTopY = (flareY + 22).clamp(236.0, 272.0);

  // 5a. Callout Card (x: 475..888)
  final Rect calloutRect = Rect.fromLTWH(475, contentTopY, 412, 146);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(calloutRect.left - 5, calloutRect.top + 12, 12, 122),
      const Radius.circular(6),
    ),
    Paint()..color = const Color(0xFFEA580C),
  );
  final RRect calloutRRect =
      RRect.fromRectAndRadius(calloutRect, const Radius.circular(16));
  canvas.drawRRect(
    calloutRRect,
    Paint()
      ..shader = ui.Gradient.linear(
        calloutRect.topLeft,
        calloutRect.bottomRight,
        const [Color(0xEE131F2E), Color(0xEE1B2A3D)],
      ),
  );
  canvas.drawRRect(
    calloutRRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = const Color(0x44FFFFFF),
  );

  final calloutTp = TextPainter(
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    text: const TextSpan(
      style: TextStyle(
        fontSize: 22.5,
        fontWeight: FontWeight.w800,
        height: 1.32,
        color: Color(0xFFFFFFFF),
      ),
      children: [
        TextSpan(text: 'Kattints erre a képre,\nvagy olvasd be a QR-kódot,\n'),
        TextSpan(
          text: 'és töltsd ki a kvízt!',
          style: TextStyle(
            color: Color(0xFFF5B841),
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  )..layout(maxWidth: calloutRect.width - 28);
  calloutTp.paint(
    canvas,
    Offset(
      calloutRect.center.dx - calloutTp.width / 2,
      calloutRect.center.dy - calloutTp.height / 2,
    ),
  );

  // 5b. Prominent Clickable-Look CTA Pill Button below Callout
  final Rect ctaRect = Rect.fromLTWH(475, calloutRect.bottom + 18, 412, 58);
  final RRect ctaRRect =
      RRect.fromRectAndRadius(ctaRect, const Radius.circular(999));
  canvas.drawRRect(
    ctaRRect.shift(const Offset(0, 4)),
    Paint()
      ..color = const Color(0x77EA580C)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
  );
  canvas.drawRRect(
    ctaRRect,
    Paint()
      ..shader = ui.Gradient.linear(
        ctaRect.centerLeft,
        ctaRect.centerRight,
        const [Color(0xFFEA580C), Color(0xFFF97316), Color(0xFFD94A12)],
        const [0.0, 0.5, 1.0],
      ),
  );
  canvas.drawRRect(
    ctaRRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFFFFD8B4),
  );
  _drawText(
    canvas,
    text: '▶  KATTINTS A KVÍZ INDÍTÁSÁHOZ!',
    center: ctaRect.center,
    maxWidth: ctaRect.width - 24,
    style: const TextStyle(
      color: Color(0xFFFFFFFF),
      fontSize: 19.5,
      fontWeight: FontWeight.w900,
      letterSpacing: 0.6,
    ),
  );

  // 5c. Glowing White/Orange QR Code Card on the right (x: 912..1156)
  final Rect qrCardRect = Rect.fromLTWH(912, contentTopY - 4, 244, 244);
  final RRect qrCardRRect =
      RRect.fromRectAndRadius(qrCardRect, const Radius.circular(24));
  canvas.drawRRect(
    qrCardRRect,
    Paint()
      ..color = const Color(0x99EA580C)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
  );
  canvas.drawRRect(qrCardRRect, Paint()..color = const Color(0xFFFFFFFF));
  canvas.drawRRect(
    qrCardRRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..color = const Color(0xFFF97316),
  );

  final qrPainter = QrPainter(
    data: event.qrDeepLink,
    version: QrVersions.auto,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
    eyeStyle: const QrEyeStyle(
      eyeShape: QrEyeShape.square,
      color: Color(0xFF0B111A),
    ),
    dataModuleStyle: const QrDataModuleStyle(
      dataModuleShape: QrDataModuleShape.square,
      color: Color(0xFF0B111A),
    ),
  );
  const double qrInnerSize = 196;
  canvas.save();
  canvas.translate(
    qrCardRect.center.dx - qrInnerSize / 2,
    qrCardRect.top + 18,
  );
  qrPainter.paint(canvas, const Size(qrInnerSize, qrInnerSize));
  canvas.restore();

  // Small pill at bottom of QR card: "IRÁNYÍTSD RÁ A KAMERÁD!"
  final Rect camPill = Rect.fromCenter(
    center: Offset(qrCardRect.center.dx, qrCardRect.bottom - 2),
    width: 206,
    height: 28,
  );
  final RRect camRRect =
      RRect.fromRectAndRadius(camPill, const Radius.circular(999));
  canvas.drawRRect(camRRect, Paint()..color = const Color(0xFFEA580C));
  _drawText(
    canvas,
    text: '📱 IRÁNYÍTSD RÁ A KAMERÁD!',
    center: camPill.center,
    maxWidth: 196,
    style: const TextStyle(
      color: Color(0xFFFFFFFF),
      fontSize: 11.5,
      fontWeight: FontWeight.w900,
      letterSpacing: 0.4,
    ),
  );

  // 6. Bottom Feature Strip across right panel (y: 568)
  final footerTp = TextPainter(
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    text: TextSpan(
      style: const TextStyle(
        fontSize: 17.5,
        fontWeight: FontWeight.w900,
        color: Color(0xFFFFFFFF),
      ),
      children: [
        TextSpan(text: '${event.questionCount} gyors kérdés'),
        const TextSpan(
          text: '  •  ',
          style: TextStyle(color: Color(0xFFF5B841)),
        ),
        const TextSpan(
          text: 'Azonnali',
          style: TextStyle(color: Color(0xFFF59E0B)),
        ),
        const TextSpan(text: ' magyarázat'),
        const TextSpan(
          text: '  •  ',
          style: TextStyle(color: Color(0xFFF5B841)),
        ),
        const TextSpan(
          text: 'Regisztráció nélkül!',
          style: TextStyle(color: Color(0xFFEF5B16)),
        ),
      ],
    ),
  )..layout(maxWidth: panelWidth);
  footerTp.paint(
    canvas,
    Offset(panelCenterX - footerTp.width / 2, height - 56),
  );

  final ui.Picture picture = recorder.endRecording();
  final ui.Image outImage =
      await picture.toImage(width.toInt(), height.toInt());
  final ByteData? pngData =
      await outImage.toByteData(format: ui.ImageByteFormat.png);
  if (pngData == null) {
    throw StateError('Nem sikerült a Facebook kártyakép előállítása.');
  }
  return pngData.buffer.asUint8List();
}

void _drawHazardBar(Canvas canvas, Rect rect) {
  canvas.save();
  canvas.clipRect(rect);
  canvas.drawRect(rect, Paint()..color = const Color(0xFF0A0F18));
  final stripePaint = Paint()..color = const Color(0xFFE05314);
  const double stripeW = 24;
  for (double x = -rect.height * 2; x < rect.width + rect.height * 2; x += stripeW * 2) {
    final path = Path()
      ..moveTo(x, rect.bottom)
      ..lineTo(x + stripeW, rect.bottom)
      ..lineTo(x + stripeW + rect.height, rect.top)
      ..lineTo(x + rect.height, rect.top)
      ..close();
    canvas.drawPath(path, stripePaint);
  }
  canvas.restore();
}

void _drawText(
  Canvas canvas, {
  required String text,
  required Offset center,
  required double maxWidth,
  required TextStyle style,
}) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();

  double scale = 1.0;
  if (tp.width > maxWidth && tp.width > 0) {
    scale = maxWidth / tp.width;
  }
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(scale, scale);
  tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  canvas.restore();
}

double _drawDynamicTitle(
  Canvas canvas, {
  required String rawTitle,
  required double centerX,
  required double topY,
  required double maxWidth,
}) {
  final cleaned = rawTitle.trim().toUpperCase();
  final words = cleaned.isEmpty
      ? <String>['VÉSZHELYZETI', 'KVÍZ']
      : cleaned.split(RegExp(r'\s+'));
  final hasTrailingYear =
      words.length >= 2 && RegExp(r'^\d{4}$').hasMatch(words.last);

  late final List<String> line1Words;
  late final List<String> line2Words;
  if (words.length <= 2) {
    line1Words = words;
    line2Words = const [];
  } else if (words.length == 3) {
    line1Words = words.sublist(0, 2);
    line2Words = words.sublist(2);
  } else {
    final splitAt = (words.length / 2).ceil();
    line1Words = words.sublist(0, splitAt);
    line2Words = words.sublist(splitAt);
  }

  Color colorForWord(int globalIndex) {
    if (hasTrailingYear && globalIndex == words.length - 1) {
      return const Color(0xFFF3C35F);
    }
    if (words.length >= 2 && globalIndex == 1) {
      return const Color(0xFFEF5B16);
    }
    return const Color(0xFFFFFFFF);
  }

  double curY = topY;
  double paintLine(List<String> lineWords, int startIdx) {
    final tp = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      text: TextSpan(
        style: const TextStyle(
          fontSize: 50,
          fontWeight: FontWeight.w900,
          height: 1.08,
          letterSpacing: 1.0,
          shadows: [
            Shadow(
              color: Color(0xDD000000),
              offset: Offset(0, 4),
              blurRadius: 10,
            ),
          ],
        ),
        children: [
          for (var i = 0; i < lineWords.length; i++)
            TextSpan(
              text: i == 0 ? lineWords[i] : ' ${lineWords[i]}',
              style: TextStyle(color: colorForWord(startIdx + i)),
            ),
        ],
      ),
    )..layout();

    final double scale =
        (tp.width > maxWidth && tp.width > 0) ? (maxWidth / tp.width) : 1.0;
    final double scaledH = tp.height * scale;
    canvas.save();
    canvas.translate(centerX, curY + scaledH / 2);
    canvas.scale(scale, scale);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
    return scaledH;
  }

  curY += paintLine(line1Words, 0);
  if (line2Words.isNotEmpty) {
    curY += 4;
    curY += paintLine(line2Words, line1Words.length);
  }
  return curY;
}
