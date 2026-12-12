import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/game_result.dart';
import '../services/result_service.dart';
import '../theme/app_theme.dart';
import '../widgets/game_kit.dart';
import 'core/save_helper.dart';
import 'core/score_utils.dart';

enum StroopPhase { intro, playing, finished }

class StroopPage extends StatefulWidget {
  const StroopPage({super.key});

  @override
  State<StroopPage> createState() => _StroopPageState();
}

class _StroopPageState extends State<StroopPage> {
  /// Puana sayılan soru sayısı. Yarım düzineden çok soru, tek bir yanlış
  /// basışın skoru fazla sallamasını önler.
  static const int totalRounds = 20;

  /// Bunların %25'i "uyumlu" (kelime = renk): taban çizgisi. Uyumlu ve uyumsuz
  /// sorular arasındaki süre farkı Stroop etkisinin gerçek ölçüsüdür.
  static const int congruentRounds = 5;

  /// Puana sayılmayan ısınma soruları.
  static const int practiceRounds = 2;

  static const Duration _feedbackFor = Duration(milliseconds: 260);

  final Random _rng = Random();

  StroopPhase phase = StroopPhase.intro;

  // Tüm soru planı baştan hazırlanır: practice + puanlı (uyumlu/uyumsuz karışık).
  late List<bool> _plan; // true = uyumlu
  int _step = 0; // _plan içindeki sıra

  int correctCount = 0;
  int wrongCount = 0;
  final List<int> _correctRts = [];
  final List<int> _congruentRts = [];
  final List<int> _incongruentRts = [];

  bool _savedThisFinish = false;
  final Stopwatch _gameSw = Stopwatch();
  final Stopwatch _roundSw = Stopwatch();
  PriorStats? _prior;

  // Geri bildirim durumu
  String? _picked;
  bool _pickedOk = false;
  Timer? _nextTimer;

  // Koyu zeminde okunur ve renk körlüğünde ayırt edilebilir tonlar
  // (Okabe–Ito paletine yakın). Turuncu ve mor, kırmızı/pembe ile karıştığı için yok.
  static const List<_ColorItem> pool = [
    _ColorItem("Kırmızı", Color(0xFFD55E00)),
    _ColorItem("Mavi", Color(0xFF56B4E9)),
    _ColorItem("Yeşil", Color(0xFF00B386)),
    _ColorItem("Sarı", Color(0xFFF0E442)),
    _ColorItem("Pembe", Color(0xFFCC79A7)),
    _ColorItem("Beyaz", Color(0xFFF3F4F6)),
  ];

  late _ColorItem ink;
  late _ColorItem wordText;
  late List<String> options;

  bool get _isPractice => _step < practiceRounds;
  int get _scoredIndex => max(0, _step - practiceRounds);
  bool get _isCongruent => _plan[_step];

  @override
  void initState() {
    super.initState();
    _plan = [true, false];
    _generateRound();
  }

  @override
  void dispose() {
    _nextTimer?.cancel();
    super.dispose();
  }

  List<bool> _makePlan() {
    final scored = [
      ...List.filled(congruentRounds, true),
      ...List.filled(totalRounds - congruentRounds, false),
    ]..shuffle(_rng);
    // Isınma: biri uyumlu, biri uyumsuz; sırası rastgele.
    final warmup = [true, false]..shuffle(_rng);
    return [...warmup, ...scored];
  }

  void _generateRound() {
    ink = pool[_rng.nextInt(pool.length)];

    if (_isCongruent) {
      wordText = ink;
    } else {
      _ColorItem candidate;
      do {
        candidate = pool[_rng.nextInt(pool.length)];
      } while (candidate.name == ink.name);
      wordText = candidate;
    }

    final labels = <String>{ink.name};
    while (labels.length < 4) {
      labels.add(pool[_rng.nextInt(pool.length)].name);
    }
    options = labels.toList()..shuffle(_rng);

    _picked = null;
    // Süre, soru ekrana ilk çizildiği karda başlar.
    _roundSw.stop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || phase != StroopPhase.playing) return;
      _roundSw
        ..reset()
        ..start();
    });
  }

  void _startGame() {
    _nextTimer?.cancel();
    _plan = _makePlan();
    _step = 0;
    correctCount = 0;
    wrongCount = 0;
    _correctRts.clear();
    _congruentRts.clear();
    _incongruentRts.clear();
    _savedThisFinish = false;
    _prior = null;
    _gameSw
      ..reset()
      ..start();

    // Geçmiş oyun BAŞINDA çekilir; böylece yeni sonuç kıyasa karışmaz.
    ResultService().fetchPrior('stroop').then((p) {
      if (mounted) setState(() => _prior = p);
    });

    setState(() => phase = StroopPhase.playing);
    _generateRound();
  }

  void _answer(String picked) {
    if (phase != StroopPhase.playing || _picked != null) return;

    final rt = max(100, _roundSw.elapsedMilliseconds);
    _roundSw.stop();
    final isCorrect = picked == ink.name;
    final congruent = _isCongruent;
    final practice = _isPractice;

    HapticFeedback.selectionClick();

    if (!practice) {
      if (isCorrect) {
        correctCount++;
        _correctRts.add(rt);
        (congruent ? _congruentRts : _incongruentRts).add(rt);
      } else {
        wrongCount++;
      }
    }

    setState(() {
      _picked = picked;
      _pickedOk = isCorrect;
    });

    _nextTimer?.cancel();
    _nextTimer = Timer(_feedbackFor, () {
      if (!mounted) return;
      _step++;
      if (_step >= practiceRounds + totalRounds) {
        _gameSw.stop();
        setState(() => phase = StroopPhase.finished);
        _saveIfFinishedOnce();
      } else {
        setState(_generateRound);
      }
    });
  }

  int get _avgCorrectRt => _correctRts.isEmpty
      ? 0
      : _correctRts.reduce((a, b) => a + b) ~/ _correctRts.length;

  int _score() => ScoreUtils.stroopScore(
    total: totalRounds,
    correct: correctCount,
    avgCorrectRtMs: _avgCorrectRt,
  );

  /// Uyumsuz − uyumlu ortalama süre (ms). Yalnızca iki grupta da doğru cevap varsa.
  int? get _interferenceMs {
    if (_congruentRts.isEmpty || _incongruentRts.isEmpty) return null;
    int avg(List<int> l) => l.reduce((a, b) => a + b) ~/ l.length;
    return avg(_incongruentRts) - avg(_congruentRts);
  }

  void _saveIfFinishedOnce() {
    if (_savedThisFinish) return;
    _savedThisFinish = true;

    final result = GameResult(
      gameId: "stroop",
      timestamp: DateTime.now(),
      difficulty: "easy",
      durationMs: _gameSw.elapsedMilliseconds,
      metrics: {
        "totalRounds": totalRounds,
        "correctCount": correctCount,
        "wrongCount": wrongCount,
        "accuracy": correctCount / totalRounds,
        "correctResponseTimesMs": _correctRts,
        "avgCorrectResponseMs": _avgCorrectRt,
        "congruentRounds": congruentRounds,
        "interferenceMs": ?_interferenceMs,
      },
      derivedScores: {"gameScore": _score(), "domain": "attention_inhibition"},
    );

    saveResultWithFeedback(context: context, result: result);
  }

  Widget _intro() {
    return GameCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GameBadge(icon: Icons.center_focus_strong_rounded, size: 96),
          const SizedBox(height: 16),
          const Text(
            "Kelimeye değil,\nyazının rengine göre seç.",
            textAlign: TextAlign.center,
            style: AppText.title,
          ),
          const SizedBox(height: 6),
          const Text(
            "$practiceRounds deneme + $totalRounds soru\nSkor doğruluğa ve hıza bağlı.",
            textAlign: TextAlign.center,
            style: AppText.caption,
          ),
          const SizedBox(height: 16),
          GameButton(label: "Başla", onPressed: _startGame),
        ],
      ),
    );
  }

  ButtonStyle _optionStyle(String label) {
    Color? side;
    if (_picked != null) {
      if (label == _picked) {
        side = _pickedOk ? AppColors.accent : AppColors.danger;
      } else if (!_pickedOk && label == ink.name) {
        side = AppColors.accent; // doğru cevabı göster
      }
    }
    return OutlinedButton.styleFrom(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      side: side == null ? null : BorderSide(color: side, width: 2),
    );
  }

  Widget _playing() {
    final practice = _isPractice;

    return GameCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GameProgress(value: practice ? 0 : _scoredIndex / totalRounds),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              color: AppColors.inset,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  wordText.name,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    color: ink.color,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  practice
                      ? "Deneme · puana sayılmaz"
                      : "Yazının rengi hangisi?",
                  style: AppText.caption,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          StatRow(
            items: [
              StatRow.stat(
                "Soru",
                practice ? "Deneme" : "${_scoredIndex + 1} / $totalRounds",
              ),
              StatRow.stat("Doğru", "$correctCount", highlight: true),
              StatRow.stat("Yanlış", "$wrongCount"),
            ],
          ),
          const SizedBox(height: 12),
          for (final label in options) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _picked == null ? () => _answer(label) : null,
                style: _optionStyle(label),
                child: Text(label),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _finished() {
    final interference = _interferenceMs;
    return GameCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ResultSummary(score: _score(), prior: _prior),
          const SizedBox(height: 16),
          StatRow(
            items: [
              StatRow.stat(
                "Doğru",
                "$correctCount / $totalRounds",
                highlight: true,
              ),
              StatRow.stat("Ort. süre", "$_avgCorrectRt ms"),
              StatRow.stat(
                "Zorluk farkı",
                interference == null
                    ? "–"
                    : "${interference >= 0 ? '+' : ''}$interference ms",
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            "Zorluk farkı: uyumsuz sorularda uyumlulara göre ne kadar yavaşladığın.",
            textAlign: TextAlign.center,
            style: AppText.caption,
          ),
          const SizedBox(height: 16),
          GameButton(label: "Yeniden başla", onPressed: _startGame),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: "Odak",
      needsConfirm: () => phase == StroopPhase.playing,
      child: switch (phase) {
        StroopPhase.intro => _intro(),
        StroopPhase.playing => _playing(),
        StroopPhase.finished => _finished(),
      },
    );
  }
}

class _ColorItem {
  final String name;
  final Color color;
  const _ColorItem(this.name, this.color);
}
