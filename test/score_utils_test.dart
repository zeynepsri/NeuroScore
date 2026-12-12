import 'package:flutter_test/flutter_test.dart';
import 'package:neuroscore/games/core/score_utils.dart';

// Beklenen değerler, formülün sözlü tanımından kesirli sayılarla ("yarıyı
// yukarı yuvarla") bağımsız hesaplandı. AYNI vakalar supabase/test_scores.sql
// içinde de var: Dart ve SQL aynı sonucu vermek zorunda (sunucu skoru
// yeniden hesaplıyor).
void main() {
  group('yardımcılar', () {
    test('roundDiv yarıyı yukarı yuvarlar', () {
      expect(ScoreUtils.roundDiv(1, 2), 1); // 0.5 -> 1
      expect(ScoreUtils.roundDiv(1, 3), 0);
      expect(ScoreUtils.roundDiv(2, 3), 1);
      expect(ScoreUtils.roundDiv(5, 10), 1);
      expect(ScoreUtils.roundDiv(0, 7), 0);
    });

    test('mapRangeTo0_100 sınırları sıkıştırır', () {
      expect(ScoreUtils.mapRangeTo0_100(v: 100, min: 200, max: 500), 0);
      expect(ScoreUtils.mapRangeTo0_100(v: 200, min: 200, max: 500), 0);
      expect(ScoreUtils.mapRangeTo0_100(v: 350, min: 200, max: 500), 50);
      expect(ScoreUtils.mapRangeTo0_100(v: 900, min: 200, max: 500), 100);
      expect(ScoreUtils.mapRangeTo0_100(v: 5, min: 10, max: 10), 0);
    });

    test('median tek ve çift sayıda eleman', () {
      expect(ScoreUtils.median([300, 250, 900, 310, 280]), 300);
      expect(ScoreUtils.median([100, 200, 300, 401]), 250); // (200+300)/2
      expect(ScoreUtils.median([7]), 7);
      expect(ScoreUtils.median([]), 0);
    });

    test('median tek bir dalgınlığa dayanıklı, ortalama değil', () {
      final times = [250, 260, 255, 258, 800];
      final avg = times.reduce((a, b) => a + b) ~/ times.length;
      expect(ScoreUtils.median(times), 258);
      expect(avg, greaterThan(350));
    });
  });

  group('Refleks', () {
    final cases = <(int, int, int)>[
      (200, 0, 100),
      (250, 0, 83),
      (300, 1, 59),
      (350, 2, 34),
      (500, 0, 0),
      (800, 3, 0),
      (375, 0, 42),
      (225, 0, 92),
    ];
    for (final (ms, early, want) in cases) {
      test('ortanca $ms ms, $early erken -> $want', () {
        expect(
          ScoreUtils.reactionTimeScore(typicalMs: ms, falseStartCount: early),
          want,
        );
      });
    }
  });

  group('Odak (Stroop)', () {
    final cases = <(int, int, int, int)>[
      (20, 20, 600, 100),
      (20, 20, 1000, 94),
      (20, 15, 1500, 69),
      (20, 0, 0, 0),
      (20, 10, 2500, 35),
      (20, 19, 700, 96),
      (20, 13, 1234, 66),
    ];
    for (final (total, ok, rt, want) in cases) {
      test('$ok/$total doğru, ort. $rt ms -> $want', () {
        expect(
          ScoreUtils.stroopScore(total: total, correct: ok, avgCorrectRtMs: rt),
          want,
        );
      });
    }

    test('yavaş ama hatasız oynayan artık 100 almaz', () {
      expect(
        ScoreUtils.stroopScore(total: 20, correct: 20, avgCorrectRtMs: 2500),
        lessThan(80),
      );
    });
  });

  group('Hafıza', () {
    final cases = <(int, int, int, int)>[
      (4, 4, 10000, 100),
      (4, 4, 20000, 93),
      (6, 4, 40000, 64),
      (12, 8, 25000, 66),
      (30, 12, 60000, 13),
      (12, 12, 30000, 100),
      (15, 12, 90000, 63),
    ];
    for (final (att, pairs, ms, want) in cases) {
      test('$att deneme, $pairs eş, $ms ms -> $want', () {
        expect(
          ScoreUtils.memoryScore(
            attempts: att,
            totalPairs: pairs,
            durationMs: ms,
          ),
          want,
        );
      });
    }

    test('aynı denemede daha hızlı oyun daha yüksek skor alır', () {
      int s(int ms) =>
          ScoreUtils.memoryScore(attempts: 6, totalPairs: 4, durationMs: ms);
      expect(s(12000), greaterThan(s(30000)));
    });
  });

  group('Farklıyı bul', () {
    final cases = <(int, int, int, int, int)>[
      (15, 15, 400, 2, 100),
      (15, 15, 1000, 1, 85),
      (15, 10, 1800, 0, 49),
      (15, 0, 3000, 0, 0),
      (15, 12, 2000, 2, 76),
      (15, 14, 777, 1, 83),
    ];
    for (final (total, ok, rt, peak, want) in cases) {
      test('$ok/$total doğru, $rt ms, seviye $peak -> $want', () {
        expect(
          ScoreUtils.oddOneOutScore(
            total: total,
            correct: ok,
            avgRtMs: rt,
            peakLevel: peak,
          ),
          want,
        );
      });
    }
  });
}
