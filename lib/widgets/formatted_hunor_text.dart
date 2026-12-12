import 'package:flutter/material.dart';

/// A HUNOR webportál szövegformázójának (`[center]...[/center]`, `[b]...[/b]`,
/// `[lg]...[/lg]`, `[xl]...[/xl]`, `**...**`) és térképhivatkozásainak
/// tiszta, mobilbarát megjelenítője.
class FormattedHunorText extends StatelessWidget {
  const FormattedHunorText(
    this.text, {
    super.key,
    this.baseFontSize = 15.0,
    this.height = 1.6,
    this.color = Colors.white,
    this.selectable = true,
  });

  final String text;
  final double baseFontSize;
  final double height;
  final Color color;
  final bool selectable;

  static final RegExp _markerRegex = RegExp(
    r'\[/?(?:center|b|lg|xl)\]|\*\*([^\n*]+?)\*\*',
    caseSensitive: false,
  );

  static bool hasFormatting(String input) => _markerRegex.hasMatch(input);

  /// Eltávolítja a formázó címkéket kártyás előnézetekhez / kivonatokhoz.
  static String stripMarkers(String input) {
    if (input.isEmpty) return input;
    return input
        .replaceAll(
          RegExp(r'\[/?(?:center|b|lg|xl)\]', caseSensitive: false),
          '',
        )
        .replaceAllMapped(RegExp(r'\*\*([^\n*]+?)\*\*'), (m) => m[1] ?? '')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .trim();
  }

  /// Feloldja a térképmezőben megadott Google Maps / OpenStreetMap URL-t,
  /// `<iframe src="...">` kódot, koordinátát vagy címet tiszta megjelenítendő
  /// névvé és pontos megnyitási URL-lé.
  static ({String displayLabel, String openUrl}) resolveMapLocation(
    String rawInput,
  ) {
    var raw = rawInput.trim();
    if (raw.isEmpty) {
      return (displayLabel: '', openUrl: '');
    }

    final iframeMatch = RegExp(
      r'''<iframe[^>]+src=["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(raw);
    if (iframeMatch != null) {
      raw = (iframeMatch.group(1) ?? '').replaceAll('&amp;', '&').trim();
    }

    final labeledCoord = RegExp(
      r'^(.+?)\s*\(\s*([+-]?\d{1,2}\.\d+)\s*,\s*([+-]?\d{1,3}\.\d+)\s*\)$',
    ).firstMatch(raw);
    if (labeledCoord != null && !raw.startsWith('http')) {
      final label = (labeledCoord.group(1) ?? '').trim();
      final lat = labeledCoord.group(2)!;
      final lng = labeledCoord.group(3)!;
      return (
        displayLabel: label,
        openUrl:
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$lat,$lng')}',
      );
    }

    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      final bang = RegExp(
        r'!3d([+-]?\d+\.\d+)!4d([+-]?\d+\.\d+)',
      ).firstMatch(raw);
      final placeMatch = RegExp(
        r'/maps/(?:place|search)/([^/?#]+)',
        caseSensitive: false,
      ).firstMatch(raw);
      final placeName = placeMatch != null
          ? Uri.decodeComponent(
              (placeMatch.group(1) ?? '').replaceAll('+', ' '),
            ).trim()
          : '';
      if (bang != null) {
        final lat = bang.group(1)!;
        final lng = bang.group(2)!;
        return (
          displayLabel: placeName.isNotEmpty ? placeName : '$lat, $lng',
          openUrl:
              'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$lat,$lng')}',
        );
      }
      final atMatch = RegExp(
        r'/@([+-]?\d+\.\d+),([+-]?\d+\.\d+)',
      ).firstMatch(raw);
      if (atMatch != null) {
        final lat = atMatch.group(1)!;
        final lng = atMatch.group(2)!;
        return (
          displayLabel: placeName.isNotEmpty ? placeName : '$lat, $lng',
          openUrl:
              'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$lat,$lng')}',
        );
      }
      return (
        displayLabel:
            placeName.isNotEmpty ? placeName : 'Megnyitás térképen',
        openUrl: raw,
      );
    }

    return (
      displayLabel: raw,
      openUrl:
          'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(raw)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontSize: baseFontSize,
      height: height,
      color: color,
    );

    // Ha nincs benne formázó címke, egyetlen tiszta SelectableText / Text marad.
    if (!hasFormatting(text)) {
      return selectable
          ? SelectableText(text, style: baseStyle)
          : Text(text, style: baseStyle);
    }

    final blocks = _parseBlocks(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) SizedBox(height: baseFontSize * 0.75),
          _buildBlock(blocks[i], baseStyle),
        ],
      ],
    );
  }

  Widget _buildBlock(_FormattedBlock block, TextStyle baseStyle) {
    final span = TextSpan(
      style: baseStyle,
      children: _parseInlineSpans(block.text, baseStyle),
    );
    final align = block.centered ? TextAlign.center : TextAlign.start;
    if (selectable) {
      return SelectableText.rich(span, textAlign: align);
    }
    return Text.rich(span, textAlign: align);
  }

  List<_FormattedBlock> _parseBlocks(String raw) {
    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
    if (normalized.isEmpty) return const [];

    final centerRe = RegExp(
      r'\[center\]([\s\S]*?)\[/center\]',
      caseSensitive: false,
    );
    final segments = <({bool centered, String content})>[];
    var cursor = 0;
    for (final m in centerRe.allMatches(normalized)) {
      if (m.start > cursor) {
        segments.add((
          centered: false,
          content: normalized.substring(cursor, m.start),
        ));
      }
      segments.add((centered: true, content: m.group(1) ?? ''));
      cursor = m.end;
    }
    if (cursor < normalized.length) {
      segments.add((centered: false, content: normalized.substring(cursor)));
    }

    final result = <_FormattedBlock>[];
    final emptyLineSplit = RegExp(r'\n\s*\n');
    final strayCenter = RegExp(r'\[/?center\]', caseSensitive: false);
    for (final seg in segments) {
      final cleaned = seg.content.replaceAll(strayCenter, '').trim();
      if (cleaned.isEmpty) continue;
      for (final para in cleaned.split(emptyLineSplit)) {
        final trimmed = para.trim();
        if (trimmed.isNotEmpty) {
          result.add(_FormattedBlock(text: trimmed, centered: seg.centered));
        }
      }
    }
    return result;
  }

  List<InlineSpan> _parseInlineSpans(String input, TextStyle baseStyle) {
    final normalized = input.replaceAllMapped(
      RegExp(r'\*\*([^\n*]+?)\*\*'),
      (m) => '[b]${m[1]}[/b]',
    );
    final tokenRe = RegExp(r'\[(/?)(b|lg|xl)\]', caseSensitive: false);
    final spans = <InlineSpan>[];
    final stack = <String>[];
    var last = 0;

    TextStyle currentStyle() {
      var isBold = false;
      var scale = 1.0;
      for (final tag in stack) {
        if (tag == 'b') isBold = true;
        if (tag == 'lg' && scale < 1.22) scale = 1.22;
        if (tag == 'xl' && scale < 1.48) scale = 1.48;
      }
      return baseStyle.copyWith(
        fontSize: baseFontSize * scale,
        fontWeight: isBold ? FontWeight.w800 : baseStyle.fontWeight,
        height: scale > 1.3 ? 1.35 : height,
      );
    }

    for (final m in tokenRe.allMatches(normalized)) {
      if (m.start > last) {
        spans.add(
          TextSpan(
            text: normalized.substring(last, m.start),
            style: currentStyle(),
          ),
        );
      }
      last = m.end;
      final isClose = m.group(1) == '/';
      final tag = (m.group(2) ?? '').toLowerCase();
      if (!isClose) {
        stack.add(tag);
      } else {
        final idx = stack.lastIndexOf(tag);
        if (idx != -1) stack.removeAt(idx);
      }
    }
    if (last < normalized.length) {
      spans.add(
        TextSpan(text: normalized.substring(last), style: currentStyle()),
      );
    }
    return spans;
  }
}

class _FormattedBlock {
  const _FormattedBlock({required this.text, required this.centered});

  final String text;
  final bool centered;
}
