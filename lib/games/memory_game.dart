import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/game_result.dart';
import '../services/auth_service.dart';
import '../services/result_service.dart';
import '../theme/app_theme.dart';
import '../widgets/game_kit.dart';
import 'core/save_helper.dart';
import 'core/score_utils.dart';

enum MemoryDifficulty { easy, medium, hard }

class _CardItem {
  final int pairId;
  final String assetPath;
  bool isFaceUp;
  bool isMatched;

  _CardItem({
    required this.pairId,
    required this.assetPath,
    this.isFaceUp = false,
  }) : isMatched = false;
}

class MemoryGamePage extends StatefulWidget {
  const MemoryGamePage({super.key, required this.difficulty});
  final MemoryDifficulty difficulty;

  @override
  State<MemoryGamePage> createState() => _MemoryGamePageState();
}

class _MemoryGamePageState extends State<MemoryGamePage> {
  final _rng = Random();

  late final int totalCards;
  late final int uniqueImages;

  /// Kartların açık gösterildiği süre: kart sayısı arttıkça uzar.
  late final Duration _preview;

  List<_CardItem> cards = [];
  int attempts = 0;
  int matchedPairs = 0;

  final Stopwatch _sw = Stopwatch();
  Timer? _previewTimer;
  PriorStats? _prior;

  int? firstIndex;
  bool inputLocked = true;

  @override
  void initState() {
    super.initState();
    _configure();
    _startGame();
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    super.dispose();
  }

  void _configure() {
    switch (widget.difficulty) {
      case MemoryDifficulty.easy:
        totalCards = 8;
        uniqueImages = 4;
        _preview = const Duration(seconds: 2);
        break;
      case MemoryDifficulty.medium:
        totalCards = 16;
        uniqueImages = 8;
        _preview = const Duration(seconds: 4);
        break;
      case MemoryDifficulty.hard:
        totalCards = 24;
        uniqueImages = 12;
        _preview = const Duration(seconds: 7);
        break;
    }
  }

  (int rows, int cols) _gridShape() {
    if (totalCards == 8) return (2, 4);
    if (totalCards == 16) return (4, 4);
    return (4, 6);
  }

  List<String> _assetPool(int count) =>
      List.generate(count, (i) => "assets/images/kart${i + 1}.png");

  void _startGame() {
    _previewTimer?.cancel();
    _sw.reset();
    _sw.stop();

    attempts = 0;
    matchedPairs = 0;
    firstIndex = null;
    inputLocked = true;
    _prior = null;

    // Geçmiş oyun BAŞINDA çekilir; böylece yeni sonuç kıyasa karışmaz.
    ResultService()
        .fetchPrior('memory', difficulty: widget.difficulty.name)
        .then((p) {
          if (mounted) setState(() => _prior = p);
        });

    final pool = _assetPool(uniqueImages);

    final temp = <_CardItem>[];
    for (int i = 0; i < uniqueImages; i++) {
      temp.add(_CardItem(pairId: i, assetPath: pool[i], isFaceUp: true));
      temp.add(_CardItem(pairId: i, assetPath: pool[i], isFaceUp: true));
    }
    temp.shuffle(_rng);

    setState(() => cards = temp);

    _previewTimer = Timer(_preview, () {
      if (!mounted) return;
      setState(() {
        for (final c in cards) {
          c.isFaceUp = false;
        }
        inputLocked = false;
      });
      _sw.start();
    });
  }

  Future<void> _tap(int index) async {
    if (inputLocked) return;

    final c = cards[index];
    if (c.isMatched || c.isFaceUp) return;

    setState(() => c.isFaceUp = true);

    if (firstIndex == null) {
      firstIndex = index;
      return;
    }

    attempts += 1;
    inputLocked = true;

    final a = cards[firstIndex!];
    final b = cards[index];

    await Future.delayed(const Duration(milliseconds: 520));
    if (!mounted) return;

    if (a.pairId == b.pairId) {
      setState(() {
        a.isMatched = true;
        b.isMatched = true;
        matchedPairs += 1;
      });
    } else {
      setState(() {
        a.isFaceUp = false;
        b.isFaceUp = false;
      });
    }

    firstIndex = null;
    inputLocked = false;

    if (matchedPairs == uniqueImages) {
      await _showFinished();
    }
  }

  String _fmtDuration(int ms) {
    final s = (ms / 1000).round();
    return s >= 60 ? "${s ~/ 60} dk ${s % 60} sn" : "$s sn";
  }

  Future<void> _showFinished() async {
    _sw.stop();

    final level = switch (widget.difficulty) {
      MemoryDifficulty.easy => "Kolay",
      MemoryDifficulty.medium => "Orta",
      MemoryDifficulty.hard => "Zor",
    };

    final signedIn = AuthService.instance.uid != null;
    final durationMs = _sw.elapsedMilliseconds;

    // Doğruluk %80, süre %20 (ScoreUtils.memoryScore; SQL ile aynı formül).
    final score = ScoreUtils.memoryScore(
      attempts: attempts,
      totalPairs: uniqueImages,
      durationMs: durationMs,
    );

    if (signedIn) {
      final result = GameResult(
        gameId: "memory",
        timestamp: DateTime.now(),
        difficulty: widget.difficulty.name, // easy | medium | hard
        durationMs: durationMs,
        metrics: {
          "attempts": attempts,
          "totalCards": totalCards,
          "totalPairs": uniqueImages,
        },
        // Profil ve liderlik tablosu "gameScore" anahtarını okuyor.
        derivedScores: {"gameScore": score, "domain": "memory"},
      );

      saveResultWithFeedback(context: context, result: result);
    }

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text("Tamamlandı · $level"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ResultSummary(score: score, prior: _prior),
              const SizedBox(height: 16),
              StatRow(
                items: [
                  StatRow.stat("Deneme", "$attempts"),
                  StatRow.stat("Süre", _fmtDuration(durationMs)),
                  StatRow.stat("Kart", "$totalCards"),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.muted),
            child: const Text("Çık"),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _startGame();
            },
            child: const Text("Tekrar oyna"),
          ),
        ],
      ),
    );
  }

  String _title() {
    final level = switch (widget.difficulty) {
      MemoryDifficulty.easy => "Kolay",
      MemoryDifficulty.medium => "Orta",
      MemoryDifficulty.hard => "Zor",
    };
    return "Hafıza • $level";
  }

  @override
  Widget build(BuildContext context) {
    final (rows, cols) = _gridShape();

    return GameScaffold(
      title: _title(),
      fill: true,
      maxWidth: 480,
      needsConfirm: () => attempts > 0 && matchedPairs < uniqueImages,
      action: IconButton(
        tooltip: "Yeniden karıştır",
        onPressed: inputLocked ? null : _startGame,
        icon: const Icon(Icons.refresh_rounded, size: 22),
      ),
      child: Column(
        children: [
          StatRow(
            items: [
              StatRow.stat("Deneme", "$attempts"),
              StatRow.stat(
                "Eşleşen",
                "$matchedPairs / $uniqueImages",
                highlight: matchedPairs > 0,
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Izgara tek ekrana sığar: kart boyutu LayoutBuilder ile hesaplanır.
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 8.0;

                final tileW =
                    (constraints.maxWidth - (cols - 1) * spacing) / cols;
                final tileH =
                    (constraints.maxHeight - (rows - 1) * spacing) / rows;
                // Kolay seviyede kartlar tüm yüksekliği doldurup aşırı uzar ve görselleri
                // kırpar; oranı sınırla (en fazla 4:3 dikey), ızgara üstte kalır.
                final aspect = (max(1.0, tileW) / max(1.0, tileH)).clamp(
                  0.75,
                  2.0,
                );

                return GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: cards.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: spacing,
                    mainAxisSpacing: spacing,
                    childAspectRatio: aspect,
                  ),
                  itemBuilder: (_, i) =>
                      _MemoryCard(item: cards[i], onTap: () => _tap(i)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Kart, açılıp kapanırken Y ekseninde döner (yarıda yüz değişir).
class _MemoryCard extends StatelessWidget {
  const _MemoryCard({required this.item, required this.onTap});

  final _CardItem item;
  final VoidCallback onTap;

  Widget _face({required bool up}) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.isMatched ? AppColors.accent : AppColors.border,
          width: item.isMatched ? 1.5 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: up
            ? Image.asset(item.assetPath, fit: BoxFit.cover)
            : const Center(
                child: Icon(
                  Icons.hub_rounded,
                  size: 26,
                  color: AppColors.borderStrong,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final up = item.isFaceUp || item.isMatched;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: up ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeInOut,
        builder: (context, v, _) {
          final showFront = v > 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(v * pi),
            child: showFront
                // Ön yüz aynalanmasın diye yarıdan sonra ters çevrilir.
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(pi),
                    child: _face(up: true),
                  )
                : _face(up: false),
          );
        },
      ),
    );
  }
}
