import 'package:flutter/material.dart';

import '../services/result_service.dart';
import '../theme/app_theme.dart';

/// Oyun ekranlarının ortak iskeleti: başlık, geri düğmesi, çıkış onayı ve
/// ortalanmış içerik. Oyunlar yalnızca kendi içeriğini yazar.
class GameScaffold extends StatelessWidget {
  const GameScaffold({
    super.key,
    required this.title,
    required this.child,
    this.needsConfirm,
    this.action,
    this.fill = false,
    this.maxWidth = 420,
    this.onBackgroundTap,
  });

  final String title;
  final Widget child;

  /// true dönerse geri/çıkışta onay sorulur (oyun sürerken).
  final bool Function()? needsConfirm;

  /// Başlığın sağındaki isteğe bağlı eylem (örn. yenile).
  final Widget? action;

  /// true: içerik tüm yüksekliği kullanır (ızgara oyunları).
  /// false: içerik dikeyde ortalanır.
  final bool fill;

  final double maxWidth;

  /// Ekranın herhangi bir yerine dokunma (Refleks oyunu için).
  final VoidCallback? onBackgroundTap;

  Future<void> _onPop(BuildContext context, bool didPop) async {
    if (didPop) return;
    final navigator = Navigator.of(context);
    final ok = !(needsConfirm?.call() ?? false) || await confirmExit(context);
    if (!context.mounted) return;
    if (ok) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final body = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _onPop(context, didPop),
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: onBackgroundTap,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      _BackButton(onTap: () => Navigator.maybePop(context)),
                      Expanded(
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: AppText.title,
                        ),
                      ),
                      SizedBox(width: 40, child: action),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: fill
                        ? Align(alignment: Alignment.topCenter, child: body)
                        : Center(child: SingleChildScrollView(child: body)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Geri',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: const Icon(
            Icons.arrow_back_rounded,
            size: 20,
            color: AppColors.text,
          ),
        ),
      ),
    );
  }
}

Future<bool> confirmExit(BuildContext context) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Çıkış'),
      content: const Text('Oyunu bitirmeden çıkarsan sonuç kaydedilmez.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Devam et'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Çık'),
        ),
      ],
    ),
  );
  return res ?? false;
}

/// Düz, gölgesiz kart yüzeyi.
class GameCard extends StatelessWidget {
  const GameCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// Yuvarlak, çerçeveli simge rozeti (düğüm görünümü).
class GameBadge extends StatelessWidget {
  const GameBadge({
    super.key,
    required this.icon,
    this.color = AppColors.accent,
    this.filled = false,
    this.size = 72,
  });

  final IconData icon;
  final Color color;

  /// Dolu zemin (örn. "şimdi dokun" durumu).
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? color : AppColors.inset,
        border: Border.all(color: color, width: 1.5),
      ),
      child: Icon(
        icon,
        size: size * 0.46,
        color: filled ? AppColors.onAccent : color,
      ),
    );
  }
}

/// Etiket + mono rakam kutuları yan yana.
class StatRow extends StatelessWidget {
  const StatRow({super.key, required this.items});

  final List<({String label, String value, bool highlight})> items;

  static ({String label, String value, bool highlight}) stat(
    String label,
    String value, {
    bool highlight = false,
  }) => (label: label, value: value, highlight: highlight);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.inset,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(items[i].label, style: AppText.caption),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      items[i].value,
                      style: AppText.number(
                        color: items[i].highlight
                            ? AppColors.accent
                            : AppColors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// İnce ilerleme çubuğu.
class GameProgress extends StatelessWidget {
  const GameProgress({super.key, required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: 4,
        backgroundColor: AppColors.border,
        color: AppColors.accent,
      ),
    );
  }
}

/// Tam genişlikli ana / ikincil düğme.
class GameButton extends StatelessWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: secondary
          ? OutlinedButton(onPressed: onPressed, child: Text(label))
          : ElevatedButton(onPressed: onPressed, child: Text(label)),
    );
  }
}

/// Sonuç ekranı özeti: skor, önceki rekorla kıyas ve son oyunların eğilimi.
/// [prior] oyun başında çekilir; yüklenemediyse (null/boş) yalnızca skor görünür.
class ResultSummary extends StatelessWidget {
  const ResultSummary({super.key, required this.score, this.prior});

  final int score;
  final PriorStats? prior;

  @override
  Widget build(BuildContext context) {
    final best = prior?.best;
    final String? line;
    var highlight = false;
    if (prior == null) {
      line = null;
    } else if (best == null) {
      line = 'İlk sonucun';
      highlight = true;
    } else if (score > best) {
      line = 'Yeni rekor · önceki $best';
      highlight = true;
    } else if (score == best) {
      line = 'Rekora eşit · $best';
    } else {
      line = 'Rekorun $best · ${best - score} puan altında';
    }

    final trend = [...?prior?.recent, score];

    return Column(
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '$score', style: AppText.number(size: 44)),
              const TextSpan(text: ' / 100', style: AppText.caption),
            ],
          ),
        ),
        if (line != null) ...[
          const SizedBox(height: 4),
          Text(
            line,
            style: AppText.caption.copyWith(
              color: highlight ? AppColors.accent : AppColors.muted,
            ),
          ),
        ],
        if (trend.length > 1) ...[
          const SizedBox(height: 14),
          SizedBox(
            height: 36,
            width: double.infinity,
            child: CustomPaint(painter: _TrendPainter(trend)),
          ),
          const SizedBox(height: 4),
          Text('Son ${trend.length} oyun', style: AppText.caption),
        ],
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.values);
  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce((a, b) => a < b ? a : b);
    final hi = values.reduce((a, b) => a > b ? a : b);
    final span = (hi - lo).clamp(10, 100);
    const pad = 4.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;

    Offset at(int i) => Offset(
      pad + w * i / (values.length - 1),
      pad + h * (1 - (values[i] - lo) / span),
    );

    final line = Paint()
      ..color = AppColors.borderStrong
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(path, line);

    for (var i = 0; i < values.length - 1; i++) {
      canvas.drawCircle(at(i), 2.5, Paint()..color = AppColors.borderStrong);
    }
    canvas.drawCircle(
      at(values.length - 1),
      4,
      Paint()..color = AppColors.accent,
    );
  }

  @override
  bool shouldRepaint(_TrendPainter old) => old.values != values;
}

/// Küçük eğilim çizgisi (en yeni değer sağda, vurgulu).
class TrendSpark extends StatelessWidget {
  const TrendSpark({super.key, required this.values, this.height = 36});

  final List<int> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _TrendPainter(values)),
    );
  }
}
