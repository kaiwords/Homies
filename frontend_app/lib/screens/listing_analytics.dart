import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/avatar.dart';
import '../widgets/ui_kit.dart';

/// Per-listing analytics — a headline stat row, a chats-over-time trend chart,
/// and a recent-conversations list. Reached by tapping a listing on the
/// business dashboard. Deliberately listing-type-agnostic: the caller hands
/// over display fields and an [onOpenThread] callback so this screen never
/// needs to know which listing model or thread screen it's dealing with.
class ListingAnalyticsScreen extends StatelessWidget {
  final String listingId;
  final String title;
  final String subtitle;
  final IconData icon;
  final String? postedAt;
  final List<String> viewedBy;
  final String ownerId;
  final void Function(BuildContext context, String otherUserId) onOpenThread;
  // Distinct clients who've booked this listing.
  final int? bookings;

  const ListingAnalyticsScreen({
    super.key,
    required this.listingId,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.postedAt,
    required this.viewedBy,
    required this.ownerId,
    required this.onOpenThread,
    this.bookings,
  });

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final messages =
        state.postMessages
            .where((m) => m.listingId == listingId)
            .toList()
          ..sort(
            (a, b) => (parseIso(a.at) ?? DateTime(0)).compareTo(
              parseIso(b.at) ?? DateTime(0),
            ),
          );

    // Distinct conversations, most recent first — same "who's messaged the
    // owner" scoping as inquiriesForListing, but keeps the last message + count.
    final convos = <String, _Convo>{};
    for (final m in messages) {
      String? other;
      if (m.from == ownerId && m.to.isNotEmpty) other = m.to;
      if (m.to == ownerId && m.from.isNotEmpty) other = m.from;
      if (other == null) continue;
      final c = convos.putIfAbsent(other, () => _Convo(other!));
      c.count++;
      c.lastMessage = m.text;
      c.lastAt = m.at;
    }
    final conversations = convos.values.toList()
      ..sort(
        (a, b) => (parseIso(b.lastAt) ?? DateTime(0)).compareTo(
          parseIso(a.lastAt) ?? DateTime(0),
        ),
      );

    // Bucket messages by day for the trend chart.
    final byDay = <DateTime, int>{};
    for (final m in messages) {
      final d = parseIso(m.at);
      if (d == null) continue;
      final day = DateTime(d.year, d.month, d.day);
      byDay[day] = (byDay[day] ?? 0) + 1;
    }
    final days = byDay.keys.toList()..sort();
    final points = [for (final d in days) _Point(d, byDay[d]!)];

    final postedD = parseIso(postedAt);
    final postedDays = postedD == null
        ? null
        : DateTime.now().difference(postedD).inDays;

    return Scaffold(
      appBar: AppBar(title: const Text('Listing analytics')),
      body: SafeArea(
        child: FadeSlideIn(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              HomiesCard(
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: HomiesColors.accentSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Icon(icon, size: 20, color: HomiesColors.accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: HomiesColors.text,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: HomiesColors.textDim,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              StatRow(
                tiles: [
                  StatTile(label: 'Views', value: '${viewedBy.length}'),
                  StatTile(label: 'Chats', value: '${conversations.length}'),
                  if (bookings != null)
                    StatTile(label: 'Bookings', value: '$bookings'),
                  if (postedDays != null)
                    StatTile(
                      label: 'Listed',
                      value: postedDays <= 0 ? 'Today' : '${postedDays}d ago',
                    ),
                ],
              ),
              const SizedBox(height: 24),
              const _SectionLabel('CHATS OVER TIME'),
              const SizedBox(height: 10),
              HomiesCard(
                child: points.length < 2
                    ? const _ChartEmptyState()
                    : SizedBox(height: 170, child: _TrendChart(points: points)),
              ),
              const SizedBox(height: 24),
              const _SectionLabel('RECENT CONVERSATIONS'),
              const SizedBox(height: 10),
              if (conversations.isEmpty)
                const EmptyState(
                  title: 'No conversations yet',
                  body:
                      'When someone messages you about this listing, it\'ll show up here.',
                )
              else
                for (final c in conversations)
                  _ConversationRow(
                    convo: c,
                    onTap: () => onOpenThread(context, c.otherUserId),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Convo {
  final String otherUserId;
  int count = 0;
  String lastMessage = '';
  String lastAt = '';
  _Convo(this.otherUserId);
}

class _Point {
  final DateTime day;
  final int value;
  const _Point(this.day, this.value);
}

// ─── Section label ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        color: HomiesColors.textFaint,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
      ),
    );
  }
}

// ─── Conversation row ─────────────────────────────────────────────────────────

class _ConversationRow extends StatelessWidget {
  final _Convo convo;
  final VoidCallback onTap;
  const _ConversationRow({required this.convo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final user = state.findUser(convo.otherUserId);
    return HomiesCard(
      onTap: onTap,
      child: Row(
        children: [
          Avatar.sm(user),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user?.name ?? 'Someone',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: HomiesColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  convo.lastMessage,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: HomiesColors.textDim,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                fmtRelative(convo.lastAt),
                style: const TextStyle(
                  fontSize: 10.5,
                  color: HomiesColors.textFaint,
                ),
              ),
              const SizedBox(height: 4),
              const Icon(
                Icons.chevron_right,
                size: 16,
                color: HomiesColors.textFaint,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Trend chart ──────────────────────────────────────────────────────────────

class _ChartEmptyState extends StatelessWidget {
  const _ChartEmptyState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Text(
          'Not enough activity yet for a trend — check back once a few chats come in.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: HomiesColors.textFaint),
        ),
      ),
    );
  }
}

class _TrendChart extends StatelessWidget {
  final List<_Point> points;
  const _TrendChart({required this.points});

  @override
  Widget build(BuildContext context) {
    final maxV = points.map((p) => p.value).reduce((a, b) => a > b ? a : b);
    final mid = points[points.length ~/ 2];
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 2),
      child: Column(
        children: [
          Expanded(
            child: CustomPaint(
              painter: _TrendChartPainter(points: points, maxValue: maxV),
              size: Size.infinite,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                fmtDateShort(points.first.day.toIso8601String()),
                style: const TextStyle(
                  fontSize: 10,
                  color: HomiesColors.textFaint,
                ),
              ),
              if (points.length > 2)
                Text(
                  fmtDateShort(mid.day.toIso8601String()),
                  style: const TextStyle(
                    fontSize: 10,
                    color: HomiesColors.textFaint,
                  ),
                ),
              Text(
                fmtDateShort(points.last.day.toIso8601String()),
                style: const TextStyle(
                  fontSize: 10,
                  color: HomiesColors.textFaint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrendChartPainter extends CustomPainter {
  final List<_Point> points;
  final int maxValue;
  const _TrendChartPainter({required this.points, required this.maxValue});

  Offset _pointAt(int i, Size size) {
    final n = points.length;
    final maxV = maxValue == 0 ? 1 : maxValue;
    final x = n == 1 ? size.width / 2 : size.width * i / (n - 1);
    final y = (size.height - (points[i].value / maxV) * size.height).clamp(
      2.0,
      size.height - 2.0,
    );
    return Offset(x, y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = HomiesColors.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final n = points.length;
    final linePath = Path();
    final fillPath = Path();
    for (var i = 0; i < n; i++) {
      final p = _pointAt(i, size);
      if (i == 0) {
        linePath.moveTo(p.dx, p.dy);
        fillPath.moveTo(p.dx, size.height);
        fillPath.lineTo(p.dx, p.dy);
      } else {
        linePath.lineTo(p.dx, p.dy);
        fillPath.lineTo(p.dx, p.dy);
      }
    }
    fillPath.lineTo(_pointAt(n - 1, size).dx, size.height);
    fillPath.close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            HomiesColors.accent.withValues(alpha: 0.16),
            HomiesColors.accent.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..color = HomiesColors.accent
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Peak dot — the point with the most chats that day.
    var peakIdx = 0;
    for (var i = 1; i < n; i++) {
      if (points[i].value > points[peakIdx].value) peakIdx = i;
    }
    final peak = _pointAt(peakIdx, size);
    canvas.drawCircle(peak, 4.5, Paint()..color = Colors.white);
    canvas.drawCircle(
      peak,
      4.5,
      Paint()
        ..color = HomiesColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.maxValue != maxValue;
}
