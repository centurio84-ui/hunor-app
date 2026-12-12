import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/rescue_news.dart';
import '../services/app_store.dart';
import '../theme/hunor_theme.dart';
import '../widgets/formatted_hunor_text.dart';

class NewsFeedPage extends StatelessWidget {
  const NewsFeedPage({super.key});

  static String formatDate(DateTime dt) {
    return '${dt.year}.${dt.month.toString().padLeft(2, '0')}.${dt.day.toString().padLeft(2, '0')}';
  }

  static String categoryLabel(String? cat) {
    switch (cat) {
      case 'earthquake':
        return 'Földrengés';
      case 'weather':
        return 'Időjárás';
      case 'deployment':
        return 'Kiküldetés / Riasztás';
      case 'training':
        return 'Gyakorlat';
      case 'other':
      default:
        return 'Közlemény';
    }
  }

  static IconData categoryIcon(String? cat) {
    switch (cat) {
      case 'earthquake':
        return Icons.warning_amber_rounded;
      case 'weather':
        return Icons.cloud_outlined;
      case 'deployment':
        return Icons.flag_outlined;
      case 'training':
        return Icons.sports_kabaddi_outlined;
      default:
        return Icons.newspaper_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final newsList = store.news;

    if (newsList.isEmpty) {
      return RefreshIndicator(
        onRefresh: store.loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: const [
            SizedBox(height: 80),
            Icon(Icons.newspaper_outlined, size: 54, color: HunorColors.muted),
            SizedBox(height: 16),
            Center(
              child: Text(
                'Nincsenek elérhető hírek ebben a szervezetben.',
                style: TextStyle(fontWeight: FontWeight.w700, color: HunorColors.muted),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: store.loadData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: newsList.length,
        separatorBuilder: (_, __) => const SizedBox(height: 14),
        itemBuilder: (ctx, index) {
          final item = newsList[index];
          final hasCover = item.imageUrls.isNotEmpty;

          return Card(
            elevation: item.isPinned ? 3 : 1,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: item.isPinned
                  ? const BorderSide(color: HunorColors.red, width: 1.5)
                  : BorderSide.none,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _openNewsDetails(ctx, item),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasCover) ...[
                    Stack(
                      children: [
                        Image.network(
                          item.imageUrls.first,
                          height: 190,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                        if (item.imageUrls.length > 1)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.photo_library_outlined, size: 14, color: Colors.white),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${item.imageUrls.length} kép',
                                    style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (item.category != null && item.category!.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: HunorColors.surface2,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(categoryIcon(item.category), size: 12, color: HunorColors.orange),
                                    const SizedBox(width: 4),
                                    Text(
                                      categoryLabel(item.category),
                                      style: const TextStyle(fontSize: 11, color: HunorColors.orange, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (item.isPinned) ...[
                              const Icon(Icons.push_pin, size: 14, color: HunorColors.red),
                              const SizedBox(width: 4),
                              const Text(
                                'Kiemelt',
                                style: TextStyle(fontSize: 11, color: HunorColors.red, fontWeight: FontWeight.bold),
                              ),
                            ],
                            const Spacer(),
                            Text(
                              formatDate(item.publishedAt),
                              style: const TextStyle(fontSize: 12, color: HunorColors.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          item.title,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                        if (item.summary.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            FormattedHunorText.stripMarkers(item.summary),
                            style: const TextStyle(color: Colors.white70, height: 1.4, fontSize: 13.5),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (item.tags.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: item.tags
                                .map(
                                  (tag) => Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: HunorColors.surface2,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '#$tag',
                                      style: const TextStyle(fontSize: 11, color: HunorColors.muted),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openNewsDetails(BuildContext context, RescueNewsItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HunorColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _PinchZoomableNewsSheet(item: item),
    );
  }
}

/// 1. variáció: Természetes kétujjas csippentéses nagyítás (pinch-to-zoom, 85% – 250%)
/// közvetlenül a megnyitott cikken:
/// - Két ujjal széthúzva / összecsippentve a cím, a törzsszöveg és a csatolt elemek
///   fokozatmentesen nagyítódnak és újratördelődnek (nem lógnak ki oldalra a képernyőből).
/// - Egy ujjal a függőleges görgetés teljesen zavartalanul működik.
class _PinchZoomableNewsSheet extends StatefulWidget {
  const _PinchZoomableNewsSheet({required this.item});

  final RescueNewsItem item;

  @override
  State<_PinchZoomableNewsSheet> createState() =>
      _PinchZoomableNewsSheetState();
}

class _PinchZoomableNewsSheetState extends State<_PinchZoomableNewsSheet> {
  static const double _minZoom = 0.85;
  static const double _maxZoom = 2.50;

  double _zoomScale = 1.0;
  double? _pinchBaseScale;
  double? _pinchBaseDistance;
  final Map<int, Offset> _activePointers = <int, Offset>{};

  void _setZoom(double next) {
    final clamped = next.clamp(_minZoom, _maxZoom);
    if ((clamped - _zoomScale).abs() > 0.005) {
      setState(() => _zoomScale = clamped);
    }
  }

  double? _currentPairDistance() {
    if (_activePointers.length < 2) return null;
    final pts = _activePointers.values.take(2).toList();
    return (pts[0] - pts[1]).distance;
  }

  void _onPointerDown(PointerDownEvent event) {
    _activePointers[event.pointer] = event.position;
    if (_activePointers.length == 2) {
      _pinchBaseDistance = _currentPairDistance();
      _pinchBaseScale = _zoomScale;
      setState(() {});
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_activePointers.containsKey(event.pointer)) return;
    _activePointers[event.pointer] = event.position;
    if (_activePointers.length >= 2 &&
        _pinchBaseDistance != null &&
        _pinchBaseDistance! > 12 &&
        _pinchBaseScale != null) {
      final dist = _currentPairDistance();
      if (dist != null) {
        _setZoom(_pinchBaseScale! * (dist / _pinchBaseDistance!));
      }
    }
  }

  void _onPointerUpOrCancel(PointerEvent event) {
    final wasMultiTouch = _activePointers.length >= 2;
    _activePointers.remove(event.pointer);
    if (_activePointers.length < 2) {
      _pinchBaseDistance = null;
      _pinchBaseScale = null;
      if ((_zoomScale - 1.0).abs() < 0.04) {
        _zoomScale = 1.0;
      }
      if (wasMultiTouch && mounted) {
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final zoomPct = (_zoomScale * 100).round();

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      expand: false,
      builder: (_, scrollController) => Listener(
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUpOrCancel,
        onPointerCancel: _onPointerUpOrCancel,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: ListView(
            controller: scrollController,
            physics: _activePointers.length >= 2
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(),
            children: [
              Row(
                children: [
                  const SizedBox(width: 48),
                  Expanded(
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: zoomPct != 100
                        ? Align(
                            alignment: Alignment.centerRight,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () => setState(() => _zoomScale = 1.0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: HunorColors.gold.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: HunorColors.gold.withValues(alpha: 0.6),
                                  ),
                                ),
                                child: Text(
                                  '$zoomPct%',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: HunorColors.gold,
                                  ),
                                ),
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (item.category != null && item.category!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: HunorColors.surface2,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        NewsFeedPage.categoryLabel(item.category),
                        style: TextStyle(
                          fontSize: 11 * _zoomScale,
                          color: HunorColors.orange,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  if (item.authorName != null && item.authorName!.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.account_circle_outlined,
                          size: 16 * _zoomScale,
                          color: HunorColors.muted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          item.authorName!,
                          style: TextStyle(
                            fontSize: 13 * _zoomScale,
                            color: HunorColors.muted,
                          ),
                        ),
                      ],
                    ),
                  Text(
                    NewsFeedPage.formatDate(item.publishedAt),
                    style: TextStyle(
                      fontSize: 13 * _zoomScale,
                      color: HunorColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SelectableText(
                item.title,
                style: TextStyle(
                  fontSize: 22 * _zoomScale,
                  height: 1.28,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const Divider(color: Colors.white12, height: 24),

              // Képek és csatolmányok megjelenítése (levágás nélkül)
              if (item.media.isNotEmpty) ...[
                for (final m in item.media)
                  if (m.url.isNotEmpty && m.kind != 'video') ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        m.url,
                        width: double.infinity,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                    if (m.caption.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          m.caption,
                          style: TextStyle(
                            fontSize: 12 * _zoomScale,
                            color: HunorColors.muted,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                  ],
              ] else if (item.imageUrls.isNotEmpty) ...[
                for (final url in item.imageUrls) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      url,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ],

              // Teljes szöveges tartalom / leírás (kétujjas nagyítással, formázással és újratördeléssel)
              if (item.content.isNotEmpty)
                FormattedHunorText(
                  item.content,
                  baseFontSize: 15 * _zoomScale,
                  height: 1.6,
                  color: Colors.white,
                )
              else if (item.summary.isNotEmpty)
                FormattedHunorText(
                  item.summary,
                  baseFontSize: 15 * _zoomScale,
                  height: 1.6,
                  color: Colors.white,
                ),

              // Helyszín / Térkép
              if (item.mapQuery != null && item.mapQuery!.isNotEmpty) ...[
                () {
                  final loc = FormattedHunorText.resolveMapLocation(
                    item.mapQuery!,
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: HunorColors.surface2,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_on,
                              color: HunorColors.red,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'ESEMÉNY HELYSZÍNE',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: HunorColors.muted,
                                    ),
                                  ),
                                  Text(
                                    loc.displayLabel,
                                    style: TextStyle(
                                      fontSize: 13 * _zoomScale,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                final uri = Uri.tryParse(loc.openUrl);
                                if (uri != null && await canLaunchUrl(uri)) {
                                  await launchUrl(
                                    uri,
                                    mode: LaunchMode.externalApplication,
                                  );
                                }
                              },
                              icon: const Icon(Icons.open_in_new, size: 14),
                              label: const Text(
                                'Térkép',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }(),
              ],

              // Kapcsolódó források és hivatkozások
              if (item.links.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Hivatkozások és források',
                  style: TextStyle(
                    fontSize: 14 * _zoomScale,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                ...item.links.map(
                  (l) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      onPressed: () async {
                        final uri = Uri.tryParse(l.url);
                        if (uri != null && await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: Text(
                        l.label.isNotEmpty ? l.label : l.url,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13 * _zoomScale.clamp(1.0, 1.35)),
                      ),
                    ),
                  ),
                ),
              ],

              if (item.externalUrl != null && item.externalUrl!.isNotEmpty) ...[
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () async {
                    final uri = Uri.tryParse(item.externalUrl!);
                    if (uri != null && await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Hivatkozás megnyitása böngészőben'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
