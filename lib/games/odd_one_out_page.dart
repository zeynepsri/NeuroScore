import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/game_result.dart';
import '../services/auth_service.dart';
import '../services/result_service.dart';
import '../theme/app_theme.dart';
import '../widgets/game_kit.dart';
import 'core/save_helper.dart';
import 'core/score_utils.dart';

enum OddPhase { intro, playing, finished }

typedef _Stimulus = ({IconData icon, Color color});

class OddOneOutPage extends StatefulWidget {
  const OddOneOutPage({super.key});

  @override
  State<OddOneOutPage> createState() => _OddOneOutPageState();
}

class _OddOneOutPageState extends State<OddOneOutPage> {
  /// Puana sayılan tur sayısı.
  static const int totalRounds = 15;

  /// Puana sayılmayan ısınma turları (hep en kolay seviyede).
  static const int practiceRounds = 2;

  /// Izgara kenar uzunluğu, seviyeye göre: 3x3, 4x4, 5x5.
  static const List<int> levelGrid = [3, 4, 5];

  /// Art arda bu kadar doğru → bir üst seviye. Yanlış/zaman aşımı → bir alt.
  static const int streakToLevelUp = 2;

  /// Bir tur için süre sınırı. Dolunca tur yanlış sayılır.
  static const int roundLimitMs = 8000;

  final Random _rng = Random();
  bool _savedThisFinish = false;

  OddPhase phase = OddPhase.intro;

  int _step = 0; // practice + puanlı turlar boyunca sıra
  int correct = 0;
  int wrong = 0;
  int timeouts = 0;

  int level = 0;
  int peakLevel = 0;
  int _streak = 0;

  final Stopwatch _gameSw = Stopwatch();
  final Stopwatch _roundSw = Stopwatch();

  final List<int> responseTimesMs = [];
  PriorStats? _prior;

  late List<_Stimulus> cells;
  late int oddIndex;

  int? lastTappedIndex;
  bool? lastWasCorrect;
  bool revealOdd = false;
  Timer? _nextTimer;
  Timer? _limitTimer;

  bool get _isPractice => _step < practiceRounds;
  int get _scoredIndex => max(0, _step - practiceRounds);

  /// Ekrandaki turun ızgara kenarı. Seviye tur sonunda değişir ama ekrandaki
  /// ızgara bir sonraki tura kadar eski boyutta kalmalı; o yüzden ayrı tutulur.
  int _side = 3;
  int get gridSide => _side;
  int get gridCount => _side * _side;

  /// Ayırt edilebilirliği yüksek, birbirine benzemeyen şekiller.
  /// (Önceden `flash_on` ve `bolt` neredeyse aynıydı: haksız turlara yol açıyordu.)
  static const List<IconData> _icons = [
    Icons.circle,
    Icons.square_rounded,
    Icons.change_history_rounded,
    Icons.star_rounded,
    Icons.favorite_rounded,
    Icons.pentagon_rounded,
    Icons.hexagon_rounded,
  ];

  /// Okabe–Ito: yaygın renk körlüğü türlerinde de ayırt edilebilen renkler.
  static const List<Color> _colors = [
    Color(0xFFE69F00),
    Color(0xFF56B4E9),
    Color(0xFF009E73),
    Color(0xFFF0E442),
    Color(0xFFD55E00),
    Color(0xFFCC79A7),
  ];

  @override
  void dispose() {
    _nextTimer?.cancel();
    _limitTimer?.cancel();
    super.dispose();
  }

  void _reset() {
    _nextTimer?.cancel();
    _limitTimer?.cancel();
    _gameSw
      ..stop()
      ..reset();
    setState(() {
      phase = OddPhase.intro;
      _step = 0;
      correct = 0;
      wrong = 0;
      timeouts = 0;
      level = 0;
      peakLevel = 0;
      _streak = 0;
      responseTimesMs.clear();
      lastTappedIndex = null;
      lastWasCorrect = null;
      revealOdd = false;
      _savedThisFinish = false;
      _prior = null;
    });
  }

  void _start() {
    _nextTimer?.cancel();
    _limitTimer?.cancel();
    setState(() {
      phase = OddPhase.playing;
      _step = 0;
      correct = 0;
      wrong = 0;
      timeouts = 0;
      level = 0;
      peakLevel = 0;
      _streak = 0;
      responseTimesMs.clear();
      _savedThisFinish = false;
      _prior = null;
    });
    _gameSw
      ..reset()
      ..start();

    // Geçmiş oyun BAŞINDA çekilir; böylece yeni sonuç kıyasa karışmaz.
    ResultService().fetchPrior('odd_one_out').then((p) {
      if (mounted) setState(() => _prior = p);
    });

    _newRound();
  }

  _Stimulus _randomBase() {
    return (
      icon: _icons[_rng.nextInt(_icons.length)],
      color: _colors[_rng.nextInt(_colors.length)],
    );
  }

  _Stimulus _randomDifferentFrom(_Stimulus base) {
    final changeIcon = _rng.nextBool();
    IconData icon = base.icon;
    Color color = base.color;

    if (changeIcon) {
      do {
        icon = _icons[_rng.nextInt(_icons.length)];
      } while (icon == base.icon);
    } else {
      do {
        color = _colors[_rng.nextInt(_colors.length)];
      } while (color == base.color);
    }

    return (icon: icon, color: color);
  }

  void _newRound() {
    // Isınma turları hep 3x3; sonra uyarlanan seviye.
    if (_isPractice) level = 0;
    _side = levelGrid[level];

    final base = _randomBase();
    final odd = _randomDifferentFrom(base);

    final list = List<_Stimulus>.filled(gridCount, base);
    final idx = _rng.nextInt(gridCount);
    list[idx] = odd;

    setState(() {
      cells = list;
      oddIndex = idx;
      lastTappedIndex = null;
      lastWasCorrect = null;
      revealOdd = false;
    });

    // Süre, yeni ızgara ilk çizildiği karede başlar.
    _roundSw.stop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || phase != OddPhase.playing) return;
      _roundSw
        ..reset()
        ..start();
      _limitTimer?.cancel();
      _limitTimer = Timer(
        const Duration(milliseconds: roundLimitMs),
        () => _resolve(tapped: null),
      );
    });
  }

  void _tapCell(int idx) => _resolve(tapped: idx);

  /// [tapped] null ise süre doldu.
  void _resolve({required int? tapped}) {
    if (phase != OddPhase.playing) return;
    if (lastWasCorrect != null) return; // bu tur zaten çözüldü
    if (!_roundSw.isRunning) return; // ızgara henüz çizilmedi

    _limitTimer?.cancel();
    final rt = tapped == null
        ? roundLimitMs
        : ScoreUtils.clampInt(_roundSw.elapsedMilliseconds, 100, roundLimitMs);
    _roundSw.stop();

    final ok = tapped != null && tapped == oddIndex;
    HapticFeedback.selectionClick();

    if (!_isPractice) {
      responseTimesMs.add(rt);
      if (ok) {
        correct++;
      } else {
        wrong++;
        if (tapped == null) timeouts++;
      }
    }

    // Uyarlanır zorluk (ısınmada değişmez).
    if (!_isPractice) {
      if (ok) {
        _streak++;
        if (_streak >= streakToLevelUp && level < levelGrid.length - 1) {
          level++;
          _streak = 0;
          peakLevel = max(peakLevel, level);
        }
      } else {
        _streak = 0;
        if (level > 0) level--;
      }
    }

    setState(() {
      lastTappedIndex = tapped;
      lastWasCorrect = ok;
      revealOdd = !ok; // yanlışta doğru hücre gösterilir
    });

    _nextTimer?.cancel();
    _nextTimer = Timer(Duration(milliseconds: ok ? 180 : 650), () {
      if (!mounted) return;

      _step++;
      if (_step >= practiceRounds + totalRounds) {
        _gameSw.stop();
        setState(() => phase = OddPhase.finished);
        _saveIfNeeded();
        return;
      }
      _newRound();
    });
  }

  int get _avgRt => responseTimesMs.isEmpty
      ? 0
      : responseTimesMs.reduce((a, b) => a + b) ~/ responseTimesMs.length;

  int _calcScore() => ScoreUtils.oddOneOutScore(
    total: totalRounds,
    correct: correct,
    avgRtMs: _avgRt,
    peakLevel: peakLevel,
  );

  Future<void> _saveIfNeeded() async {
    if (_savedThisFinish) return;
    _savedThisFinish = true;

    if (AuthService.instance.uid == null) {
      debugPrint('Kullanıcı giriş yapmamış, sonuç kaydedilmedi.');
      return;
    }

    final bestRt = responseTimesMs.isEmpty
        ? 0
        : responseTimesMs.reduce((a, b) => a < b ? a : b);

    final result = GameResult(
      gameId: 'odd_one_out',
      timestamp: DateTime.now(),
      difficulty: 'easy',
      durationMs: _gameSw.elapsedMilliseconds,
      metrics: {
        'roundCount': totalRounds,
        'correctCount': correct,
        'wrongCount': wrong,
        'timeoutCount': timeouts,
        'peakLevel': peakLevel,
        'avgResponseMs': _avgRt,
        'bestResponseMs': bestRt,
        'responseTimesMs': responseTimesMs,
      },
      derivedScores: {'gameScore': _calcScore(), 'domain': 'attention'},
    );

    if (!mounted) return;
    saveResultWithFeedback(context: context, result: result);
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Farklıyı bul',
      needsConfirm: () => phase == OddPhase.playing,
      child: switch (phase) {
        OddPhase.intro => _intro(),
        OddPhase.playing => _playing(),
        OddPhase.finished => _finished(),
      },
    );
  }

  Widget _intro() {
    return GameCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GameBadge(icon: Icons.search_rounded, size: 96),
          const SizedBox(height: 16),
          const Text(
            'Aralarından farklı\nolanı bul.',
            textAlign: TextAlign.center,
            style: AppText.title,
          ),
          const SizedBox(height: 6),
          const Text(
            '$practiceRounds deneme + $totalRounds tur\n'
            'Doğru bildikçe ızgara büyür. Tur başına 8 sn.',
            textAlign: TextAlign.center,
            style: AppText.caption,
          ),
          const SizedBox(height: 16),
          GameButton(label: 'Başla', onPressed: _start),
        ],
      ),
    );
  }

  Widget _playing() {
    final practice = _isPractice;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GameProgress(value: practice ? 0 : _scoredIndex / totalRounds),
        const SizedBox(height: 12),
        StatRow(
          items: [
            StatRow.stat(
              'Tur',
              practice ? 'Deneme' : '${_scoredIndex + 1} / $totalRounds',
            ),
            StatRow.stat('Doğru', '$correct', highlight: true),
            StatRow.stat('Seviye', '${level + 1}'),
          ],
        ),
        const SizedBox(height: 12),
        GameCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              // Tur süresi: dolunca tur yanlış sayılır.
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_step),
                  tween: Tween(begin: 1.0, end: 0.0),
                  duration: const Duration(milliseconds: roundLimitMs),
                  builder: (_, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 3,
                    backgroundColor: AppColors.border,
                    color: v < 0.25 ? AppColors.danger : AppColors.muted,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) {
                  const spacing = 10.0;
                  final side = gridSide;
                  final cell = (c.maxWidth - (side - 1) * spacing) / side;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: gridCount,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: side,
                      mainAxisSpacing: spacing,
                      crossAxisSpacing: spacing,
                    ),
                    itemBuilder: (context, i) {
                      final s = cells[i];
                      final isTapped = lastTappedIndex == i;
                      final showOk = isTapped && (lastWasCorrect == true);
                      final showBad = isTapped && (lastWasCorrect == false);
                      final showAnswer = revealOdd && i == oddIndex && !showBad;

                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _tapCell(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          decoration: BoxDecoration(
                            color: AppColors.inset,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: showOk || showAnswer
                                  ? AppColors.accent
                                  : showBad
                                  ? AppColors.danger
                                  : AppColors.border,
                              width: showOk || showBad || showAnswer ? 2 : 1,
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              s.icon,
                              color: s.color,
                              size: cell * 0.5,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
        if (practice) ...[
          const SizedBox(height: 10),
          const Text('Deneme turu · puana sayılmaz', style: AppText.caption),
        ],
      ],
    );
  }

  Widget _finished() {
    return GameCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ResultSummary(score: _calcScore(), prior: _prior),
          const SizedBox(height: 16),
          StatRow(
            items: [
              StatRow.stat('Doğru', '$correct / $totalRounds', highlight: true),
              StatRow.stat('Ortalama', '$_avgRt ms'),
              StatRow.stat('Seviye', '${peakLevel + 1} / ${levelGrid.length}'),
            ],
          ),
          const SizedBox(height: 16),
          GameButton(label: 'Yeniden başla', onPressed: _reset),
          const SizedBox(height: 8),
          GameButton(
            label: 'Geri',
            secondary: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
