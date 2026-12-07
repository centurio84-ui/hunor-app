import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hunor_app/api/mock_rescue_platform_api.dart';
import 'package:hunor_app/models/rescue_event.dart';
import 'package:hunor_app/models/rescue_news.dart';
import 'package:hunor_app/services/app_store.dart';
import 'package:hunor_app/theme/hunor_theme.dart';
import 'package:hunor_app/views/calendar_page.dart';
import 'package:hunor_app/views/news_feed_page.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
      'Naptár: a közelgő események legelöl jelennek meg, a lejártak az Archív fülre kerülnek',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final store = AppStore(api: MockRescuePlatformApi());
    await store.initialize();

    final now = DateTime.now();
    store.events = [
      RescueEvent(
        id: 'past-old',
        organizationId: MockRescuePlatformApi.orgAId,
        title: 'Régi Őszi Gyakorlat',
        description: 'Már lezajlott.',
        location: 'Budapest',
        startsAt: now.subtract(const Duration(days: 45)),
        endsAt: now.subtract(const Duration(days: 45, hours: -4)),
      ),
      RescueEvent(
        id: 'future-later',
        organizationId: MockRescuePlatformApi.orgAId,
        title: 'Későbbi Nyári Tábor',
        description: 'Jövőbeli 2.',
        location: 'Mátra',
        startsAt: now.add(const Duration(days: 30)),
      ),
      RescueEvent(
        id: 'future-next',
        organizationId: MockRescuePlatformApi.orgAId,
        title: 'Soron Következő Riasztási Gyakorlat',
        description: 'Jövőbeli 1.',
        location: 'Debrecen',
        startsAt: now.add(const Duration(days: 3)),
      ),
    ];

    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: store,
        child: MaterialApp(
          theme: HunorTheme.dark,
          home: const Scaffold(body: CalendarPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Alapból a Közelgő fül aktív: csak a jövőbeli események látszanak, a legközelebbi legfelül!
    expect(find.text('Közelgő (2)'), findsOneWidget);
    expect(find.text('Archív (1)'), findsOneWidget);
    expect(find.text('Soron Következő Riasztási Gyakorlat'), findsOneWidget);
    expect(find.text('Későbbi Nyári Tábor'), findsOneWidget);
    expect(find.text('Régi Őszi Gyakorlat'), findsNothing);

    final nextY = tester
        .getTopLeft(find.text('Soron Következő Riasztási Gyakorlat'))
        .dy;
    final laterY = tester.getTopLeft(find.text('Későbbi Nyári Tábor')).dy;
    expect(nextY, lessThan(laterY));

    // Átváltás az Archív fülre: megjelenik a lejárt esemény
    await tester.tap(find.text('Archív (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Régi Őszi Gyakorlat'), findsOneWidget);
    expect(find.text('Soron Következő Riasztási Gyakorlat'), findsNothing);
  });

  testWidgets('Hírek: megnyitott cikk kétujjas csippentéssel (pinch-to-zoom) nagyítható',
      (tester) async {
    final store = AppStore(api: MockRescuePlatformApi());
    await store.initialize();
    store.news = [
      RescueNewsItem(
        id: 'news-1',
        organizationId: MockRescuePlatformApi.orgAId,
        title: 'Nemzetközi USAR Minősítő Gyakorlat',
        summary: 'Rövid összefoglaló a cikkhez.',
        content: 'Részletes beszámoló a kétnapos gyakorlat eredményeiről.',
        publishedAt: DateTime(2026, 12, 1),
      ),
    ];

    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: store,
        child: MaterialApp(
          theme: HunorTheme.dark,
          home: const Scaffold(body: NewsFeedPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Hír megnyitása
    await tester.tap(find.text('Nemzetközi USAR Minősítő Gyakorlat'));
    await tester.pumpAndSettle();

    final bodyFinder = find.text(
      'Részletes beszámoló a kétnapos gyakorlat eredményeiről.',
    );
    expect(bodyFinder, findsOneWidget);

    final SelectableText beforeText = tester.widget<SelectableText>(bodyFinder);
    expect(beforeText.style?.fontSize, 15.0);

    // Kétujjas széthúzás (pinch-to-zoom) szimulálása a megnyitott cikken
    final center = tester.getCenter(bodyFinder);
    final g1 = await tester.startGesture(center - const Offset(30, 0));
    final g2 = await tester.startGesture(center + const Offset(30, 0));
    await tester.pump();

    await g1.moveTo(center - const Offset(90, 0));
    await g2.moveTo(center + const Offset(90, 0));
    await tester.pump();

    await g1.up();
    await g2.up();
    await tester.pumpAndSettle();

    final SelectableText afterText = tester.widget<SelectableText>(bodyFinder);
    expect(afterText.style!.fontSize!, greaterThan(20.0));
  });
}
