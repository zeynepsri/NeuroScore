import 'dart:math';

import 'package:flutter/material.dart';

import 'games/game_catalog.dart';
import 'services/result_service.dart';
import 'theme/app_theme.dart';
import 'widgets/game_kit.dart';

/// Ana ekran: oyunlar bir ağın düğümleri. Oynanan düğümler yanar.
class GamesPage extends StatefulWidget {
  const GamesPage({super.key});

  @override
  State<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends State<GamesPage> {
  final _results = ResultService();

  Map<String, BestScore> _bests = {};
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final list = await _results.fetchMyBests();
      if (!mounted) return;
      setState(() {
        _bests = {for (final b in list) b.gameId: b};
        _loading = false;
      });
    } catch (e) {
      debugPrint('Rekorlar yüklenemedi: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  int get _total => _bests.values.fold(0, (a, b) => a + b.bestScore);

  List<GameInfo> get _ready => gameCatalog.where((g) => g.ready).toList();

  Future<void> _play(GameInfo g) async {
    await Navigator.push(context, MaterialPageRoute(builder: g.builder!));
    if (mounted) _load();
  }

  void _openSheet(GameInfo g) {
    final best = _bests[g.id];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  GameBadge(icon: g.icon, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g.title, style: AppText.title),
                        Text(
                          g.ready ? g.description : 'Bu oyun yolda.',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(g.domain, style: AppText.caption),
                  ),
                ],
              ),
              if (g.ready) ...[
                const SizedBox(height: 16),
                StatRow(
                  items: [
                    StatRow.stat(
                      'En iyi',
                      best == null ? '--' : '${best.bestScore}',
                      highlight: best != null,
                    ),
                    StatRow.stat(
                      'Ortalama',
                      best == null ? '--' : '${best.avgScore}',
                    ),
                    StatRow.stat('Oynanan', '${best?.plays ?? 0}'),
                  ],
                ),
                if (best != null) ...[
                  const SizedBox(height: 14),
                  FutureBuilder<PriorStats?>(
                    future: _results.fetchPrior(g.id),
                    builder: (context, snap) {
                      final recent = snap.data?.recent ?? const <int>[];
                      if (recent.length < 2) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TrendSpark(values: recent),
                          const SizedBox(height: 4),
                          Text(
                            'Son ${recent.length} oyun',
                            style: AppText.caption,
                          ),
                        ],
                      );
                    },
                  ),
                ],
                const SizedBox(height: 16),
                GameButton(
                  label: 'Oyna',
                  onPressed: () {
                    Navigator.pop(ctx);
                    _play(g);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _ready;
    final played = ready.where((g) => _bests.containsKey(g.id)).length;
    final nextUp = ready.where((g) => !_bests.containsKey(g.id)).firstOrNull;
    final missingPct = ready.isEmpty
        ? 0
        : ((ready.length - played) / ready.length * 100).round();

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Bilişsel ağ', style: AppText.caption),
                        const Text('NeuroScore', style: AppText.title),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      '$played / ${gameCatalog.length} düğüm',
                      style: AppText.number(
                        size: 12,
                        color: AppColors.accent,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: _NetworkMap(
                  ready: ready,
                  locked: gameCatalog.where((g) => !g.ready).toList(),
                  bests: _bests,
                  total: _loading || _failed ? null : _total,
                  onTap: _openSheet,
                ),
              ),
              _HintCard(
                failed: _failed,
                nextUp: nextUp,
                missingPct: missingPct,
                onTap: _failed
                    ? _load
                    : (nextUp == null ? null : () => _openSheet(nextUp)),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'Eğlence ve gelişim takibi içindir; tıbbi test değildir.',
                  textAlign: TextAlign.center,
                  style: AppText.caption,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HintCard extends StatelessWidget {
  const _HintCard({
    required this.failed,
    required this.nextUp,
    required this.missingPct,
    required this.onTap,
  });

  final bool failed;
  final GameInfo? nextUp;
  final int missingPct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String sub;
    final IconData icon;

    if (failed) {
      title = 'Skorlar yüklenemedi';
      sub = 'Yeniden denemek için dokun';
      icon = Icons.refresh_rounded;
    } else if (nextUp != null) {
      title = '${nextUp!.title} düğümünü aç';
      sub = 'Ağın yüzde $missingPct\'i eksik';
      icon = nextUp!.icon;
    } else {
      title = 'Tüm düğümler yanıyor';
      sub = 'Yeni oyunlar yolda';
      icon = Icons.check_rounded;
    }

    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.accent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.body),
                    Text(sub, style: AppText.caption),
                  ],
                ),
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Düğümler yerleşimi: hazır oyunlar dış halkada eşit aralıkla,
/// yolda olanlar iç halkada küçük noktalar olarak.
class _NetworkMap extends StatelessWidget {
  const _NetworkMap({
    required this.ready,
    required this.locked,
    required this.bests,
    required this.total,
    required this.onTap,
  });

  final List<GameInfo> ready;
  final List<GameInfo> locked;
  final Map<String, BestScore> bests;
  final int? total;
  final void Function(GameInfo) onTap;

  static const double _nodeR = 22;
  static const double _centerR = 28;
  static const double _ghostR = 7;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final center = Offset(c.maxWidth / 2, c.maxHeight / 2);
        final ring = max(60.0, min(c.maxWidth, c.maxHeight) / 2 - 44);

        Offset at(double angle, double radius) =>
            center + Offset(cos(angle), sin(angle)) * radius;

        final readyPos = [
          for (var i = 0; i < ready.length; i++)
            at(-pi / 2 + 2 * pi * i / ready.length, ring),
        ];
        final lockedPos = [
          for (var j = 0; j < locked.length; j++)
            at(-pi / 2 + 2 * pi * (j + 0.5) / locked.length, ring * 0.6),
        ];

        final painter = _MapPainter(
          center: center,
          readyPos: readyPos,
          readyPlayed: [for (final g in ready) bests.containsKey(g.id)],
          lockedPos: lockedPos,
        );

        return Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: painter)),

            // Merkez: toplam skor.
            Positioned(
              left: center.dx - _centerR,
              top: center.dy - _centerR,
              width: _centerR * 2,
              height: _centerR * 2,
              child: Semantics(
                label: 'Toplam skor ${total ?? "yükleniyor"}',
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        total == null ? '--' : '$total',
                        style: AppText.number(size: 17),
                      ),
                      const Text(
                        'toplam',
                        style: TextStyle(fontSize: 10, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            for (var i = 0; i < ready.length; i++)
              ..._readyNode(ready[i], readyPos[i], center),

            for (var j = 0; j < locked.length; j++)
              Positioned(
                left: lockedPos[j].dx - 18,
                top: lockedPos[j].dy - 18,
                width: 36,
                height: 36,
                child: Semantics(
                  button: true,
                  label: '${locked[j].title}, yolda',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => onTap(locked[j]),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  List<Widget> _readyNode(GameInfo g, Offset pos, Offset center) {
    final best = bests[g.id];
    final below = pos.dy >= center.dy - 1;

    return [
      Positioned(
        left: pos.dx - _nodeR - 4,
        top: pos.dy - _nodeR - 4,
        width: (_nodeR + 4) * 2,
        height: (_nodeR + 4) * 2,
        child: Semantics(
          button: true,
          label: best == null
              ? '${g.title}, henüz oynanmadı'
              : '${g.title}, en iyi skor ${best.bestScore}',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => onTap(g),
            child: Center(
              child: best == null
                  ? const Icon(Icons.add, color: AppColors.muted, size: 20)
                  : Text(
                      '${best.bestScore}',
                      style: AppText.number(size: 14, color: AppColors.accent),
                    ),
            ),
          ),
        ),
      ),
      Positioned(
        left: pos.dx - 46,
        width: 92,
        top: below ? pos.dy + _nodeR + 6 : pos.dy - _nodeR - 22,
        child: Text(
          g.title,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.caption,
        ),
      ),
    ];
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.center,
    required this.readyPos,
    required this.readyPlayed,
    required this.lockedPos,
  });

  final Offset center;
  final List<Offset> readyPos;
  final List<bool> readyPlayed;
  final List<Offset> lockedPos;

  @override
  void paint(Canvas canvas, Size size) {
    final hair = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final active = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final idle = Paint()
      ..color = AppColors.borderStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Dış halka: hazır düğümleri birbirine bağlar.
    if (readyPos.length > 2) {
      final ring = Path()..addPolygon(readyPos, true);
      canvas.drawPath(ring, hair);
    }

    // Yolda olan oyunlar: merkeze soluk noktalı bağ.
    for (final p in lockedPos) {
      _dashedLine(canvas, center, p, hair, 2, 4);
    }

    // Hazır düğümlerin bağları: oynanmış = dolu yeşil, oynanmamış = kesikli.
    for (var i = 0; i < readyPos.length; i++) {
      if (readyPlayed[i]) {
        canvas.drawLine(center, readyPos[i], active);
      } else {
        _dashedLine(canvas, center, readyPos[i], idle, 4, 4);
      }
    }

    final fill = Paint()..color = AppColors.bg;
    final cardFill = Paint()..color = AppColors.card;

    for (final p in lockedPos) {
      canvas.drawCircle(p, _NetworkMap._ghostR, fill);
      canvas.drawCircle(p, _NetworkMap._ghostR, idle);
    }

    canvas.drawCircle(center, _NetworkMap._centerR, cardFill);
    canvas.drawCircle(center, _NetworkMap._centerR, active);

    for (var i = 0; i < readyPos.length; i++) {
      canvas.drawCircle(readyPos[i], _NetworkMap._nodeR, cardFill);
      if (readyPlayed[i]) {
        canvas.drawCircle(readyPos[i], _NetworkMap._nodeR, active);
      } else {
        final path = Path()
          ..addOval(
            Rect.fromCircle(center: readyPos[i], radius: _NetworkMap._nodeR),
          );
        _dashedPath(canvas, path, idle..strokeWidth = 1.5, 4, 3);
      }
    }
  }

  void _dashedLine(
    Canvas canvas,
    Offset a,
    Offset b,
    Paint paint,
    double dash,
    double gap,
  ) {
    _dashedPath(
      canvas,
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy),
      paint,
      dash,
      gap,
    );
  }

  void _dashedPath(
    Canvas canvas,
    Path path,
    Paint paint,
    double dash,
    double gap,
  ) {
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        final end = min(d + dash, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.center != center ||
      old.readyPos != readyPos ||
      old.lockedPos != lockedPos ||
      old.readyPlayed.toString() != readyPlayed.toString();
}
