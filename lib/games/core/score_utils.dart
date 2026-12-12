/// Tüm oyun skorları burada, TAMSAYI aritmetiğiyle hesaplanır.
///
/// Neden tamsayı: Supabase'deki `submit_result` fonksiyonu (supabase/schema.sql)
/// aynı formülleri `numeric` ile hesaplar. Kayan noktalı yuvarlama (x.5 durumları)
/// iki tarafta farklı çıkabileceği için ikisi de "yarıyı yukarı yuvarla" kuralına
/// sahip tamsayı bölmesi kullanır. Bir formülü değiştirirsen SQL'i de değiştir
/// ve `test/score_utils_test.dart` ile `supabase/test_submit_result.sql`
/// dosyalarını güncelle.
class ScoreUtils {
  ScoreUtils._();

  static int clampInt(int v, int min, int max) {
    if (v < min) return min;
    if (v > max) return max;
    return v;
  }

  /// Negatif olmayan sayılar için yarıyı yukarı yuvarlayan tamsayı bölmesi.
  /// SQL'deki `round(a::numeric / b)` ile aynı sonucu verir.
  static int roundDiv(int numerator, int denominator) =>
      (2 * numerator + denominator) ~/ (2 * denominator);

  /// [v] değerini [min, max] aralığına sıkıştırıp 0–100'e çevirir.
  static int mapRangeTo0_100({
    required int v,
    required int min,
    required int max,
  }) {
    if (max <= min) return 0;
    final x = clampInt(v, min, max) - min;
    return roundDiv(x * 100, max - min);
  }

  /// Ortanca. Çift sayıda eleman varsa ortadaki ikisinin ortalaması (aşağı).
  static int median(List<int> values) {
    final s = [...values]..sort();
    final n = s.length;
    if (n == 0) return 0;
    return n.isOdd ? s[n ~/ 2] : (s[n ~/ 2 - 1] + s[n ~/ 2]) ~/ 2;
  }

  // ---------------------------------------------------------------- Refleks

  /// [typicalMs]: denemelerin ortancası. Ortalama yerine ortanca kullanılır,
  /// tek bir dalgınlık skoru bozmasın diye.
  static int reactionTimeScore({
    required int typicalMs,
    required int falseStartCount,
    int minMs = 200,
    int maxMs = 500,
  }) {
    final direct = mapRangeTo0_100(v: typicalMs, min: minMs, max: maxMs);
    return clampInt(100 - direct - falseStartCount * 8, 0, 100);
  }

  // ------------------------------------------------------------------- Odak

  /// Doğruluk %70, hız %30. Hız yalnızca doğru cevapların ortalama süresinden.
  static int stroopScore({
    required int total,
    required int correct,
    required int avgCorrectRtMs,
  }) {
    if (total <= 0) return 0;
    final accPart = roundDiv(correct * 70, total);
    final speed = correct == 0
        ? 0
        : 100 - mapRangeTo0_100(v: avgCorrectRtMs, min: 600, max: 2500);
    return clampInt(accPart + roundDiv(speed * 3, 10), 0, 100);
  }

  // ----------------------------------------------------------------- Hafıza

  /// Doğruluk %80 (fazla deneme başına -10), süre %20.
  /// Süre, eş sayısına göre ölçeklenen bir "hedef süre"yle kıyaslanır.
  static int memoryScore({
    required int attempts,
    required int totalPairs,
    required int durationMs,
  }) {
    final acc = clampInt(100 - (attempts - totalPairs) * 10, 0, 100);
    final par = totalPairs * 2500;
    final speed = 100 - mapRangeTo0_100(v: durationMs, min: par, max: par * 4);
    return clampInt(
      roundDiv(acc * 80, 100) + roundDiv(speed * 20, 100),
      0,
      100,
    );
  }

  // ----------------------------------------------------------- Farklıyı bul

  /// Doğruluk %60, hız %20, ulaşılan en yüksek seviye %20 (0, 1 ya da 2).
  static int oddOneOutScore({
    required int total,
    required int correct,
    required int avgRtMs,
    required int peakLevel,
  }) {
    if (total <= 0) return 0;
    final accPart = roundDiv(correct * 60, total);
    final speed = 100 - mapRangeTo0_100(v: avgRtMs, min: 400, max: 3000);
    final levelPart = clampInt(peakLevel, 0, 2) * 10;
    return clampInt(accPart + roundDiv(speed * 20, 100) + levelPart, 0, 100);
  }
}
