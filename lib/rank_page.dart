import 'package:flutter/material.dart';

import 'theme/app_theme.dart';

import 'services/result_service.dart';

class RankPage extends StatefulWidget {
  const RankPage({super.key});

  static const Color bg = AppColors.bg;
  static const Color card = AppColors.card;
  static const Color border = AppColors.border;
  static const Color accent = AppColors.accent;
  static const Color muted = AppColors.muted;

  @override
  State<RankPage> createState() => _RankPageState();
}

class _RankPageState extends State<RankPage> {
  final _results = ResultService();
  late Future<List<LeaderboardEntry>> _board;

  @override
  void initState() {
    super.initState();
    _board = _results.fetchLeaderboard();
  }

  void _refresh() {
    setState(() => _board = _results.fetchLeaderboard());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RankPage.bg,
      appBar: AppBar(
        backgroundColor: RankPage.bg,
        elevation: 0,
        title: const Text(
          "Rank",
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: "Yenile",
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: RankPage.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: RankPage.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Liderlik Tablosu",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                "Her oyundaki en iyi skorun toplamı",
                style: TextStyle(
                  color: RankPage.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<List<LeaderboardEntry>>(
                  future: _board,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return const Center(
                        child: Text(
                          "Liderlik tablosu yüklenemedi.",
                          style: TextStyle(color: RankPage.muted),
                        ),
                      );
                    }

                    final entries = snap.data ?? [];
                    if (entries.isEmpty) {
                      return const Center(
                        child: Text(
                          "Henüz skor yok. İlk oyunu sen oyna!",
                          style: TextStyle(color: RankPage.muted),
                        ),
                      );
                    }

                    return ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, i) => _RankRow(
                        rank: i + 1,
                        name: entries[i].name,
                        total: entries[i].totalScore,
                        isMe: entries[i].isMe,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  final int rank;
  final String name;
  final int total;
  final bool isMe;

  const _RankRow({
    required this.rank,
    required this.name,
    required this.total,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    final medal = switch (rank) {
      1 => const Color(0xFFFFD700),
      2 => const Color(0xFFC0C0C0),
      3 => const Color(0xFFCD7F32),
      _ => RankPage.muted,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.inset,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isMe ? RankPage.accent : RankPage.border,
          width: isMe ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              "#$rank",
              style: TextStyle(color: medal, fontWeight: FontWeight.w900),
            ),
          ),
          Expanded(
            child: Text(
              isMe ? "$name (Sen)" : name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            "$total",
            style: const TextStyle(
              color: RankPage.accent,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}
