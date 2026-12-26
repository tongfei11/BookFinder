import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/ui/components/app_navigation_bar.dart';
import 'package:openlib/ui/themes.dart';

Future<void> pumpBar(
  WidgetTester tester,
  List<int> selected, {
  Locale? locale,
  ThemeData? theme,
}) async {
  var index = 0;
  await tester.pumpWidget(MaterialApp(
    locale: locale,
    theme: theme ?? lightTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: StatefulBuilder(
      builder: (context, update) => Scaffold(
        body: const SizedBox.expand(key: ValueKey('page-content')),
        bottomNavigationBar: AppNavigationBar(
          selectedIndex: index,
          onSelected: (value) => update(() {
            index = value;
            selected.add(value);
          }),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('bottom bar leaves the page body visible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(385, 834));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpBar(tester, []);
    final body = tester.getRect(find.byKey(const ValueKey('page-content')));
    final bar = tester.getRect(find.byType(AppNavigationBar));
    expect(body.height, greaterThan(700));
    expect(bar.height, lessThan(120));
    expect(body.bottom, bar.top);
  });

  testWidgets('fits compact phone widths without overflowing', (tester) async {
    for (final width in [320.0, 360.0]) {
      await tester.binding.setSurfaceSize(Size(width, 640));
      await pumpBar(tester, []);
      expect(tester.takeException(), isNull, reason: 'width $width');
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('renders 3 MD3 destinations in English and Chinese with visible labels',
      (tester) async {
    await pumpBar(tester, []);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(3));
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Rankings'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await pumpBar(tester, [], locale: const Locale('zh'));
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('榜单'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
  });

  testWidgets('tapping destinations updates selection promptly', (tester) async {
    final selected = <int>[];
    await pumpBar(tester, selected);
    await tester.tap(find.text('Rankings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(selected, [1, 2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('E-Ink theme uses lightweight static bar without ripples',
      (tester) async {
    final selected = <int>[];
    await pumpBar(tester, selected, theme: einkTheme);
    expect(find.byType(NavigationBar), findsNothing);
    final inkWells = tester.widgetList<InkWell>(find.byType(InkWell)).toList();
    expect(inkWells.length, 3);
    for (final w in inkWells) {
      expect(w.splashFactory, NoSplash.splashFactory);
    }
    await tester.tap(find.text('Rankings'));
    await tester.pump();
    expect(selected, [1]);
    expect(tester.takeException(), isNull);
  });
}
