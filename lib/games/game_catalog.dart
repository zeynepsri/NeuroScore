import 'package:flutter/material.dart';

import 'memory_difficulty_page.dart';
import 'odd_one_out_page.dart';
import 'reaction_time_page.dart';
import 'stroop_page.dart';

/// Bir oyunun uygulamadaki tek tanımı. Ana ekran, profil ve sıralama
/// başlıkları buradan okur; yeni oyun eklemek bu listeye bir satır eklemektir.
class GameInfo {
  const GameInfo({
    required this.id,
    required this.title,
    required this.domain,
    required this.description,
    required this.icon,
    this.builder,
  });

  /// Veritabanındaki `games.id` ile aynı olmalı.
  final String id;
  final String title;

  /// Ölçülen bilişsel alan (kısa etiket).
  final String domain;
  final String description;
  final IconData icon;

  /// null ise oyun henüz yazılmamıştır ("yolda").
  final WidgetBuilder? builder;

  bool get ready => builder != null;
}

final List<GameInfo> gameCatalog = [
  GameInfo(
    id: 'reaction_time',
    title: 'Refleks',
    domain: 'Hız',
    description: 'Ekran yeşile dönünce olabildiğince hızlı dokun.',
    icon: Icons.bolt_rounded,
    builder: (_) => const ReactionTimePage(),
  ),
  GameInfo(
    id: 'memory',
    title: 'Hafıza',
    domain: 'Bellek',
    description: 'Kartların yerini aklında tut ve eşleri bul.',
    icon: Icons.grid_view_rounded,
    builder: (_) => const MemoryDifficultyPage(),
  ),
  GameInfo(
    id: 'stroop',
    title: 'Odak',
    domain: 'Dikkat',
    description: 'Kelimeyi değil, yazının rengini seç.',
    icon: Icons.center_focus_strong_rounded,
    builder: (_) => const StroopPage(),
  ),
  GameInfo(
    id: 'odd_one_out',
    title: 'Farklıyı bul',
    domain: 'Algı',
    description: '9 sembolün içinden farklı olanı bul.',
    icon: Icons.search_rounded,
    builder: (_) => const OddOneOutPage(),
  ),
  const GameInfo(
    id: 'color_match',
    title: 'Renk eşle',
    domain: 'Algı',
    description: 'Yolda.',
    icon: Icons.palette_rounded,
  ),
  const GameInfo(
    id: 'quick_pick',
    title: 'Hızlı seç',
    domain: 'Hız',
    description: 'Yolda.',
    icon: Icons.touch_app_rounded,
  ),
  const GameInfo(
    id: 'logic',
    title: 'Mantık',
    domain: 'Akıl yürütme',
    description: 'Yolda.',
    icon: Icons.psychology_rounded,
  ),
  const GameInfo(
    id: 'attention',
    title: 'Dikkat',
    domain: 'Dikkat',
    description: 'Yolda.',
    icon: Icons.visibility_rounded,
  ),
  const GameInfo(
    id: 'puzzle',
    title: 'Puzzle',
    domain: 'Akıl yürütme',
    description: 'Yolda.',
    icon: Icons.extension_rounded,
  ),
];

String gameTitleOf(String id) => gameCatalog
    .firstWhere(
      (g) => g.id == id,
      orElse: () => GameInfo(
        id: id,
        title: id,
        domain: '',
        description: '',
        icon: Icons.help_outline,
      ),
    )
    .title;
