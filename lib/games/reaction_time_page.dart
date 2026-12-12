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

enum GamePhase { intro, waiting, green, tooEarly, tooSlow, result, finished }

class ReactionTimePage extends StatefulWidget {
  const ReactionTimePage({super.key});

  @override
  State<ReactionTimePage> createState() => _ReactionTimePageState();
}

class _ReactionTimePageState extends State<ReactionTimePage> {
  static const int totalTrials = 5;

  /// Yeşilden sonra bu kadar içinde dokunulmazsa tur "çok yavaş" sayılır.
  static const int slowLimitMs = 2000;

  /// Bundan kısa süre insan tepkisi olamaz (önceden tahmin); erken dokunuş sayılır.
  static const int minValidMs = 100;

  GamePhase phase = GamePhase.intro;

  /// Puana sayılan, tamamlanmış deneme sayısı.
  int trialIndex = 0;

  /// İlk tur deneme turudur: puana ve istatistiğe girmez.
  bool _practiceDone = false;
  bool _lastWasPractice = false;
  int _lastMs = 0;

  final List<int> reactionTimes = [];
  int falseStartCount = 0;
  int slowCount = 0;

  Timer? _waitTimer;
  Timer? _slowTimer;
  final Random _rng = Random();

  // Süre Stopwatch ile ölçülür (sistem saatinin değişmesinden etkilenmez).
  final Stopwatch _trialSw = Stopwatch();
  final Stopwatch _gameSw = Stopwatch();

  /// Yeşil ekran gerçekten çizildi ve süre sayacı başladı.
  bool _armed = false;

  bool _savedThisFinish = false;
  PriorStats? _prior;

  bool get _isPractice => !_practiceDone;

  @override
  void dispose() {
    _waitTimer?.cancel();
    _slowTimer?.cancel();
    super.dispose();
  }

  void startTrial() {
    if (!_gameSw.isRunning && trialIndex == 0 && reactionTimes.isEmpty) {
      _gameSw
        ..reset()
        ..start();
      // Geçmiş oyun BAŞINDA çekilir; böylece yeni sonuç kıyasa karışmaz.
      ResultService().fetchPrior('reaction_time').then((p) {
        if (mounted) setState(() => _prior = p);
      });
    }

    _slowTimer?.cancel();
    _trialSw.stop();
    _armed = false;
    setState(() => phase = GamePhase.waiting);

    final delayMs = 2000 + _rng.nextInt(2001);
    _waitTimer?.cancel();
    _waitTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted || phase != GamePhase.waiting) return;
      setState(() => phase = GamePhase.green);
      // Sayaç, yeşil ilk çizildiği karede başlar; zamanlayıcının tetiklendiği
      // anda değil (aradaki 1–2 kare her denemeye haksız gecikme eklerdi).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || phase != GamePhase.green) return;
        _trialSw
          ..reset()
          ..start();
        _armed = true;
        _slowTimer = Timer(const Duration(milliseconds: slowLimitMs), _onSlow);
      });
    });
  }

  void _onSlow() {
    if (!mounted || phase != GamePhase.green) return;
    _trialSw.stop();
    _armed = false;
    _finishTrial(slowLimitMs, slow: true);
  }

  void handleTap() {
    if (phase == GamePhase.waiting) {
      _waitTimer?.cancel();
      if (!_isPractice) falseStartCount++;
      HapticFeedback.mediumImpact();
      setState(() => phase = GamePhase.tooEarly);
      return;
    }

    if (phase == GamePhase.green && _armed) {
      final rt = _trialSw.elapsedMilliseconds;
      _trialSw.stop();
      _slowTimer?.cancel();
      _armed = false;

      if (rt < minValidMs) {
        // Yeşili görmeden tahminle dokunmuş: erken dokunuş say.
        if (!_isPractice) falseStartCount++;
        HapticFeedback.mediumImpact();
        setState(() => phase = GamePhase.tooEarly);
        return;
      }
      HapticFeedback.lightImpact();
      _finishTrial(rt, slow: false);
    }
  }

  void _finishTrial(int ms, {required bool slow}) {
    _lastMs = ms;
    _lastWasPractice = _isPractice;

    if (_isPractice) {
      _practiceDone = true;
      setState(() => phase = slow ? GamePhase.tooSlow : GamePhase.result);
      return;
    }

    reactionTimes.add(ms);
    if (slow) slowCount++;
    trialIndex++;

    setState(() {
      phase = trialIndex >= totalTrials
          ? GamePhase.finished
          : (slow ? GamePhase.tooSlow : GamePhase.result);
    });
    _saveIfFinishedOnce();
  }

  void resetGame() {
    _waitTimer?.cancel();
    _slowTimer?.cancel();
    _trialSw.stop();
    _gameSw
      ..stop()
      ..reset();
    _armed = false;
    setState(() {
      phase = GamePhase.intro;
      trialIndex = 0;
      reactionTimes.clear();
      falseStartCount = 0;
      slowCount = 0;
      _savedThisFinish = false;
      _prior = null;
    });
  }

  /// Skor ortalamayla değil ORTANCAYLA hesaplanır: tek bir dalgınlık
  /// (örn. 800 ms) bütün oyunun skorunu bozmasın.
  int get _median => ScoreUtils.median(reactionTimes);

  int get _avg => reactionTimes.isEmpty
      ? 0
      : reactionTimes.reduce((a, b) => a + b) ~/ reactionTimes.length;

  int get _best =>
      reactionTimes.isEmpty ? 0 : reactionTimes.reduce((a, b) => a < b ? a : b);

  int get _score => reactionTimes.isEmpty
      ? 0
      : ScoreUtils.reactionTimeScore(
          typicalMs: _median,
          falseStartCount: falseStartCount,
        );

  void _saveIfFinishedOnce() {
    if (phase != GamePhase.finished) return;
    if (_savedThisFinish) return;
    _savedThisFinish = true;
    _gameSw.stop();

    final result = GameResult(
      gameId: "reaction_time",
      timestamp: DateTime.now(),
      difficulty: "easy",
      durationMs: _gameSw.elapsedMilliseconds,
      metrics: {
        "trialCount": reactionTimes.length,
        "reactionTimesMs": reactionTimes,
        "medianReactionMs": _median,
        "avgReactionMs": _avg,
        "bestReactionMs": _best,
        "falseStartCount": falseStartCount,
        "slowCount": slowCount,
      },
      derivedScores: {"gameScore": _score, "domain": "speed_attention"},
    );

    saveResultWithFeedback(context: context, result: result);
  }

  String _subtitle() {
    switch (phase) {
      case GamePhase.intro:
        return "Ekran yeşile dönünce dokun.\nErken dokunursan puan düşer.";
      case GamePhase.waiting:
        return "Hazır ol…";
      case GamePhase.green:
        return "Şimdi dokun!";
      case GamePhase.tooEarly:
        return "Çok erken";
      case GamePhase.tooSlow:
        return "Çok yavaş";
      case GamePhase.result:
        return "$_lastMs ms";
      case GamePhase.finished:
        return "";
    }
  }

  String? _note() {
    switch (phase) {
      case GamePhase.intro:
        return "İlk tur deneme turu: puana sayılmaz.";
      case GamePhase.waiting:
      case GamePhase.green:
      case GamePhase.tooEarly:
        return _isPractice ? "Deneme turu · puana sayılmaz" : null;
      case GamePhase.tooSlow:
      case GamePhase.result:
        return _lastWasPractice
            ? "Deneme turu bitti · şimdi puanlı turlar"
            : null;
      case GamePhase.finished:
        return null;
    }
  }

  String _buttonText() {
    switch (phase) {
      case GamePhase.intro:
        return "Başla";
      case GamePhase.waiting:
        return "Bekle…";
      case GamePhase.green:
        return "Dokun";
      case GamePhase.tooEarly:
      case GamePhase.tooSlow:
      case GamePhase.result:
        return "Devam";
      case GamePhase.finished:
        return "Yeniden başla";
    }
  }

  VoidCallback _buttonAction() {
    switch (phase) {
      case GamePhase.intro:
        return startTrial;
      case GamePhase.waiting:
      case GamePhase.green:
        return handleTap;
      case GamePhase.tooEarly:
      case GamePhase.tooSlow:
      case GamePhase.result:
        return startTrial;
      case GamePhase.finished:
        return resetGame;
    }
  }

  IconData _icon() {
    switch (phase) {
      case GamePhase.green:
        return Icons.touch_app_rounded;
      case GamePhase.waiting:
        return Icons.hourglass_bottom_rounded;
      case GamePhase.tooEarly:
        return Icons.priority_high_rounded;
      case GamePhase.tooSlow:
        return Icons.timer_off_rounded;
      case GamePhase.result:
        return Icons.check_rounded;
      case GamePhase.finished:
        return Icons.emoji_events_rounded;
      case GamePhase.intro:
        return Icons.bolt_rounded;
    }
  }

  Widget _badge() {
    switch (phase) {
      case GamePhase.green:
        return GameBadge(icon: _icon(), filled: true, size: 96);
      case GamePhase.tooEarly:
      case GamePhase.tooSlow:
        return GameBadge(icon: _icon(), color: AppColors.danger, size: 96);
      default:
        return GameBadge(icon: _icon(), size: 96);
    }
  }

  Widget _stats() {
    if (phase == GamePhase.finished) {
      return StatRow(
        items: [
          StatRow.stat("Ortanca", "$_median ms"),
          StatRow.stat("En iyi", "$_best ms"),
          StatRow.stat("Erken", "$falseStartCount"),
        ],
      );
    }
    return StatRow(
      items: [
        StatRow.stat("Deneme", "$trialIndex / $totalTrials"),
        StatRow.stat("Erken", "$falseStartCount"),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final inRound = phase == GamePhase.waiting || phase == GamePhase.green;
    final note = _note();

    return GameScaffold(
      title: "Refleks",
      needsConfirm: () =>
          phase != GamePhase.intro && phase != GamePhase.finished,
      // Tur sırasında ekranın her yerine dokunmak yeterli.
      onBackgroundTap: inRound ? handleTap : null,
      child: GameCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (phase == GamePhase.finished)
              ResultSummary(score: _score, prior: _prior)
            else ...[
              _badge(),
              const SizedBox(height: 16),
              Text(
                _subtitle(),
                textAlign: TextAlign.center,
                style: phase == GamePhase.result
                    ? AppText.number(size: 32)
                    : AppText.title.copyWith(
                        color:
                            phase == GamePhase.tooEarly ||
                                phase == GamePhase.tooSlow
                            ? AppColors.danger
                            : AppColors.text,
                      ),
              ),
              if (note != null) ...[
                const SizedBox(height: 6),
                Text(note, textAlign: TextAlign.center, style: AppText.caption),
              ],
            ],
            const SizedBox(height: 16),
            _stats(),
            const SizedBox(height: 16),
            GameButton(label: _buttonText(), onPressed: _buttonAction()),
          ],
        ),
      ),
    );
  }
}
