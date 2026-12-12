import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/game_result.dart';

class LeaderboardEntry {
  final String name;
  final int totalScore;

  /// Sunucu hesaplar; başkalarının kullanıcı kimliği istemciye verilmez.
  final bool isMe;

  const LeaderboardEntry({
    required this.name,
    required this.totalScore,
    required this.isMe,
  });
}

class BestScore {
  final String gameId;
  final int bestScore;
  final int plays;
  final int avgScore;

  const BestScore({
    required this.gameId,
    required this.bestScore,
    required this.plays,
    required this.avgScore,
  });
}

/// Bir oyunun geçmişi: sonuç ekranında "önceki rekor" ve eğilim için.
/// Oyun BAŞLARKEN çekilir; böylece yeni sonuç geçmişe karışmaz.
class PriorStats {
  /// Bu oyun (ve zorluk) için önceki en iyi skor; hiç oynanmadıysa null.
  final int? best;

  /// En yeni skor sonda olacak şekilde, en çok 8 skor.
  final List<int> recent;

  const PriorStats({this.best, this.recent = const []});
}

/// Oyun sonuçları ve sıralama için veri erişimi (Supabase).
class ResultService {
  SupabaseClient get _db => Supabase.instance.client;

  /// Sonucu sunucuya gönderir. Skor sunucuda ham metriklerden yeniden
  /// hesaplanır; dönen değer sunucunun hesapladığı skordur.
  Future<int> submit(GameResult result) async {
    final score = await _db.rpc(
      'submit_result',
      params: {
        'p_game_id': result.gameId,
        'p_difficulty': result.difficulty,
        'p_duration_ms': result.durationMs,
        'p_metrics': result.metrics,
      },
    );
    return (score as num).toInt();
  }

  Future<List<LeaderboardEntry>> fetchLeaderboard() async {
    final rows = await _db
        .from('leaderboard')
        .select('display_name, total_score, is_me')
        .order('total_score', ascending: false)
        .limit(50);

    return rows
        .map(
          (r) => LeaderboardEntry(
            name: (r['display_name'] as String?) ?? 'Anonim',
            totalScore: (r['total_score'] as num).toInt(),
            isMe: r['is_me'] == true,
          ),
        )
        .toList();
  }

  Future<List<BestScore>> fetchMyBests() async {
    final rows = await _db
        .from('my_bests')
        .select('game_id, best_score, plays, avg_score')
        .order('best_score', ascending: false);

    return rows
        .map(
          (r) => BestScore(
            gameId: r['game_id'] as String,
            bestScore: (r['best_score'] as num).toInt(),
            plays: (r['plays'] as num).toInt(),
            avgScore: (r['avg_score'] as num).toInt(),
          ),
        )
        .toList();
  }

  /// [difficulty] verilirse yalnızca o zorluğun geçmişi (Hafıza için).
  /// Hata olursa null döner: sonuç ekranı çalışır, yalnızca kıyas göstermez.
  Future<PriorStats?> fetchPrior(String gameId, {String? difficulty}) async {
    try {
      PostgrestFilterBuilder<List<Map<String, dynamic>>> base() {
        final q = _db
            .from('game_results')
            .select('game_score')
            .eq('game_id', gameId);
        return difficulty == null ? q : q.eq('difficulty', difficulty);
      }

      final recentRows = await base()
          .order('created_at', ascending: false)
          .limit(8);
      if (recentRows.isEmpty) return const PriorStats();
      final bestRows = await base()
          .order('game_score', ascending: false)
          .limit(1);

      int score(Map<String, dynamic> r) => (r['game_score'] as num).toInt();
      return PriorStats(
        best: score(bestRows.first),
        recent: recentRows.map(score).toList().reversed.toList(),
      );
    } catch (_) {
      return null;
    }
  }
}
