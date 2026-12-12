import 'package:flutter/material.dart';

import 'theme/app_theme.dart';

import 'games/game_catalog.dart';
import 'services/auth_service.dart';
import 'services/result_service.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const Color bg = AppColors.bg;
  static const Color card = AppColors.card;
  static const Color border = AppColors.border;
  static const Color accent = AppColors.accent;
  static const Color muted = AppColors.muted;

  final _auth = AuthService.instance;
  final _results = ResultService();

  late Future<List<BestScore>> _bests;

  @override
  void initState() {
    super.initState();
    _bests = _results.fetchMyBests();
  }

  void _refresh() {
    setState(() => _bests = _results.fetchMyBests());
  }

  // Yönlendirmeyi main.dart'taki oturum akışı yapar.
  Future<void> _signOut() => _auth.signOut();

  @override
  Widget build(BuildContext context) {
    final email = _auth.currentUser?.email ?? "-";
    final name = _auth.displayName.isNotEmpty ? _auth.displayName : "-";

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: const Text(
          "Profil",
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
            color: card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Hesap Bilgileri",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Ad Soyad: $name",
                style: const TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "E-posta: $email",
                style: const TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Divider(color: border.withValues(alpha: 0.9)),
              const SizedBox(height: 12),
              const Text(
                "Rekorlarım",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: FutureBuilder<List<BestScore>>(
                  future: _bests,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return const Center(
                        child: Text(
                          "Rekorlar yüklenemedi.",
                          style: TextStyle(color: muted),
                        ),
                      );
                    }

                    final records = snap.data ?? [];
                    if (records.isEmpty) {
                      return const Center(
                        child: Text(
                          "Henüz kayıtlı sonuç yok.",
                          style: TextStyle(color: muted),
                        ),
                      );
                    }

                    return ListView.builder(
                      itemCount: records.length,
                      itemBuilder: (context, i) {
                        final r = records[i];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.inset,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  gameTitleOf(r.gameId),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                "${r.bestScore} / 100",
                                style: const TextStyle(
                                  color: accent,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "Skorlar eğlence ve kendi gelişimini izlemek içindir; tıbbi ya da "
                "bilimsel bir test değildir. Her oyunun ölçeği ayrıdır, toplam bir "
                "tanı değildir.",
                style: TextStyle(color: muted, fontSize: 12),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _signOut,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    "Çıkış Yap",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
