import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/game_kit.dart';
import 'memory_game.dart';

class MemoryDifficultyPage extends StatelessWidget {
  const MemoryDifficultyPage({super.key});

  @override
  Widget build(BuildContext context) {
    Widget levelTile({
      required String title,
      required String subtitle,
      required MemoryDifficulty difficulty,
      required IconData icon,
    }) {
      return Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => MemoryGamePage(difficulty: difficulty),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                GameBadge(icon: icon, size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppText.body),
                      const SizedBox(height: 2),
                      Text(subtitle, style: AppText.caption),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
        ),
      );
    }

    return GameScaffold(
      title: "Hafıza",
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Seviye seç", style: AppText.caption),
          const SizedBox(height: 10),
          levelTile(
            title: "Kolay",
            subtitle: "8 kart · 4 eş · 2 sn önizleme",
            difficulty: MemoryDifficulty.easy,
            icon: Icons.grid_3x3_rounded,
          ),
          const SizedBox(height: 10),
          levelTile(
            title: "Orta",
            subtitle: "16 kart · 8 eş · 4 sn önizleme",
            difficulty: MemoryDifficulty.medium,
            icon: Icons.grid_on_rounded,
          ),
          const SizedBox(height: 10),
          levelTile(
            title: "Zor",
            subtitle: "24 kart · 12 eş · 7 sn önizleme",
            difficulty: MemoryDifficulty.hard,
            icon: Icons.grid_view_rounded,
          ),
          const SizedBox(height: 14),
          const Text(
            "Kartlar önce kısa süre açık kalır, sonra kapanır. "
            "Hızlı bitirmek skora katkı yapar. Her seviyenin skoru ayrı sayılır.",
            style: AppText.caption,
          ),
        ],
      ),
    );
  }
}
