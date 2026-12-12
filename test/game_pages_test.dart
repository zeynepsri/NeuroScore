import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neuroscore/games/odd_one_out_page.dart';
import 'package:neuroscore/games/reaction_time_page.dart';
import 'package:neuroscore/games/stroop_page.dart';
import 'package:neuroscore/theme/app_theme.dart';

Widget _host(Widget page) => MaterialApp(theme: AppTheme.dark(), home: page);

Finder cells() =>
    find.descendant(of: find.byType(GridView), matching: find.byType(InkWell));

void main() {
  // Supabase başlatılmadığı için geçmiş sorgusu sessizce null döner;
  // oyun akışı bundan etkilenmemeli.
  testWidgets('Refleks: giriş ekranı ve deneme turu notu', (tester) async {
    await tester.pumpWidget(_host(const ReactionTimePage()));
    expect(find.text('Refleks'), findsOneWidget);
    expect(find.textContaining('deneme turu'), findsOneWidget);

    await tester.tap(find.text('Başla'));
    await tester.pump();
    expect(find.text('Hazır ol…'), findsOneWidget);
    expect(find.textContaining('Deneme turu'), findsOneWidget);

    // Bekleme sırasında dokunmak erken dokunuştur; deneme turunda sayılmaz.
    await tester.tap(find.text('Bekle…'));
    await tester.pump();
    expect(find.text('Çok erken'), findsOneWidget);
    expect(find.text('Erken'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Odak: 2 deneme + 20 soru, geri bildirim sonrası ilerler', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const StroopPage()));
    await tester.tap(find.text('Başla'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Yazının rengi hangisi?'), findsNothing);
    expect(find.textContaining('Deneme'), findsWidgets);

    // 2 deneme + 20 puanlı soru: her birinde ilk şıkka bas.
    for (var i = 0; i < 22; i++) {
      final buttons = find.byType(OutlinedButton);
      expect(buttons, findsNWidgets(4));
      await tester.tap(buttons.first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.text('Yeniden başla'), findsOneWidget);
    expect(find.textContaining('/ 100'), findsOneWidget);
    expect(find.textContaining('/ 20'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Farklıyı bul: 3x3 ile başlar, süre dolunca tur yanlış sayılır', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const OddOneOutPage()));
    await tester.tap(find.text('Başla'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(cells(), findsNWidgets(9));
    expect(find.text('Deneme'), findsOneWidget);

    // 8 sn dolunca tur çözülür ve sonraki tura geçilir; uygulama çökmemeli.
    await tester.pump(const Duration(milliseconds: 8100));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 50));
    expect(cells(), findsNWidgets(9));

    await tester.pumpWidget(const SizedBox());
  });
}
