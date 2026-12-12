import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/game_result.dart';
import '../../services/result_service.dart';

/// Tüm oyunların ortak kaydetme noktası.
///
/// - Arayüzü bloklamaz.
/// - Hata olursa kullanıcıya SnackBar ile haber verir; sessizce yutmaz.
/// - Skor sunucuda yeniden hesaplanır; ekrandaki skor yerel hesaptır.
void saveResultWithFeedback({
  required BuildContext context,
  required GameResult result,
  ResultService? service,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);

  () async {
    try {
      await (service ?? ResultService())
          .submit(result)
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      debugPrint('Kayıt zaman aşımına uğradı.');
      messenger?.showSnackBar(
        const SnackBar(content: Text('Sonuç kaydedilemedi (zaman aşımı).')),
      );
    } catch (e) {
      debugPrint('Sonuç kaydetme hatası: $e');
      messenger?.showSnackBar(
        const SnackBar(content: Text('Sonuç kaydedilemedi.')),
      );
    }
  }();
}
