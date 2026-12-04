import 'package:flauncher/flauncher.dart';
import 'package:flauncher/flauncher_channel.dart';
import 'package:flauncher/l10n/app_localizations.dart';
import 'package:flauncher/providers/launcher_state.dart';
import 'package:flauncher/providers/network_service.dart';
import 'package:flauncher/providers/settings_service.dart';
import 'package:flauncher/widgets/app_bar_focus_ring.dart';
import 'package:flauncher/widgets/calendar_details_dialog.dart';
import 'package:flauncher/widgets/focus_aware_app_bar.dart';
import 'package:flauncher/widgets/header_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'calendar_details_dialog_test.dart' show arcTheme;
import 'weather_fixture.dart';

class _FakeNetwork extends ChangeNotifier implements NetworkService {
  @override
  bool get hasInternetAccess => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late SettingsService settings;
  late GlobalKey<FocusAwareAppBarState> appBar;

  Finder dateTile() => find.byKey(const Key('statusbar_date'));
  Finder dateRing() =>
      find.ancestor(of: dateTile(), matching: find.byType(AppBarFocusRing));
  bool dateFocused(WidgetTester tester) =>
      tester.widget<AppBarFocusRing>(dateRing()).focusNode!.hasFocus;
  Finder calendar() => find.byType(CalendarDetailsDialog);

  Future<void> pump(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    bool weather = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      'show_date_in_status_bar': true,
      'show_time_in_status_bar': true,
      'show_network_indicator_in_status_bar': false,
      'show_wifi_widget_in_status_bar': false,
      'show_weather_in_status_bar': weather,
      ...prefs,
    });
    settings = SettingsService(
      (await tester.runAsync(SharedPreferences.getInstance))!,
    );
    final client = MockClient(
      (_) async => http.Response(weatherFixtureJson(), 200),
    );
    appBar = GlobalKey<FocusAwareAppBarState>();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<NetworkService>.value(value: _FakeNetwork()),
          ChangeNotifierProvider<LauncherState>.value(value: LauncherState()),
        ],
        child: MaterialApp(
          theme: arcTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            appBar: FocusAwareAppBar(key: appBar, weatherHttpClient: client),
            body: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The remote: focus the gear, then RIGHT along the header.
  Future<void> fromGear(WidgetTester tester, {int rights = 1}) async {
    appBar.currentState!.focusSettings();
    await tester.pumpAndSettle();
    for (var i = 0; i < rights; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
    }
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('the date is a focus ring of the header style', (tester) async {
    await pump(tester);

    expect(dateTile(), findsOneWidget);
    expect(dateRing(), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.descendant(of: dateTile(), matching: find.byType(Text)),
          )
          .style,
      HeaderStyle.text,
    );
    expect(
      tester.getCenter(dateTile()).dy,
      closeTo(tester.getCenter(find.byIcon(Icons.settings_outlined)).dy, 1),
    );
  });

  testWidgets('OK on the date opens the calendar; OK closes it; focus is '
      'back on the date', (tester) async {
    await pump(tester);
    await fromGear(tester);
    expect(dateFocused(tester), isTrue);
    expect(calendar(), findsNothing);

    await press(tester, LogicalKeyboardKey.select);

    expect(calendar(), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);
    // «Close» is focused on open.
    expect(
      FocusManager.instance.primaryFocus!.context!
          .findAncestorWidgetOfExactType<TextButton>(),
      isNotNull,
    );

    await press(tester, LogicalKeyboardKey.select);

    expect(calendar(), findsNothing);
    expect(dateFocused(tester), isTrue);
  });

  testWidgets('BACK closes the calendar; focus is back on the date', (
    tester,
  ) async {
    await pump(tester);
    await fromGear(tester);
    await press(tester, LogicalKeyboardKey.select);
    expect(calendar(), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(calendar(), findsNothing);
    expect(dateFocused(tester), isTrue);
  });

  testWidgets('HOME closes the calendar opened from the header', (
    tester,
  ) async {
    await pump(tester);
    FLauncherChannel.setHomePressedHandler(
      () => closeRoutesAboveHome(tester.element(find.byType(FocusAwareAppBar))),
    );
    addTearDown(() => FLauncherChannel.setHomePressedHandler(null));
    await fromGear(tester);
    await press(tester, LogicalKeyboardKey.select);
    expect(calendar(), findsOneWidget);

    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'me.efesser.flauncher/method',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('homePressed'),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();

    expect(calendar(), findsNothing);
    expect(dateFocused(tester), isTrue);
  });

  testWidgets('weather and date: the weather is still one RIGHT from the '
      'gear, the date one more', (tester) async {
    await pump(tester, weather: true);
    expect(find.text('Казань 27°'), findsOneWidget);
    final weatherRing = find.ancestor(
      of: find.text('Казань 27°'),
      matching: find.byType(AppBarFocusRing),
    );

    await fromGear(tester);
    expect(
      tester.widget<AppBarFocusRing>(weatherRing).focusNode!.hasFocus,
      isTrue,
    );

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(dateFocused(tester), isTrue);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(
      tester.widget<AppBarFocusRing>(weatherRing).focusNode!.hasFocus,
      isTrue,
    );
  });

  testWidgets('visible gaps stay 16 px: weather, date, clock', (tester) async {
    await pump(tester, weather: true);

    final weather = tester.getRect(find.text('Казань 27°'));
    final date = tester.getRect(dateTile());
    final clock = tester.getRect(find.byKey(const Key('statusbar_clock')));

    expect(
      date.left - weather.right,
      moreOrLessEquals(HeaderStyle.gap, epsilon: 0.5),
    );
    expect(
      clock.left - date.right,
      moreOrLessEquals(HeaderStyle.gap, epsilon: 0.5),
    );
  });

  testWidgets('date switch off: no date tile and no calendar', (tester) async {
    await pump(tester, prefs: {'show_date_in_status_bar': false});

    expect(dateTile(), findsNothing);
    expect(calendar(), findsNothing);
    // The gear is the only focus ring left.
    expect(find.byType(AppBarFocusRing), findsOneWidget);

    await settings.setShowDateInStatusBar(true);
    await tester.pumpAndSettle();
    expect(dateTile(), findsOneWidget);
  });

  testWidgets('weather → CPU: the gap stays 16 px when the date is shown', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'show_date_in_status_bar': true,
      'show_weather_in_status_bar': true,
    });
    settings = SettingsService(
      (await tester.runAsync(SharedPreferences.getInstance))!,
    );
    var reads = 0;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<NetworkService>.value(value: _FakeNetwork()),
        ],
        child: MaterialApp(
          theme: arcTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: HeaderMetrics(
                readCpuStat: () async => reads++ == 0
                    ? 'cpu  100 0 0 100 0 0 0 0 0 0'
                    : 'cpu  150 0 0 100 0 0 0 0 0 0',
                httpClient: MockClient(
                  (_) async => http.Response(weatherFixtureJson(), 200),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    final weather = tester.getRect(find.text('Казань 27°'));
    final cpu = tester.getRect(find.text('CPU 100%'));
    expect(
      cpu.left - weather.right,
      moreOrLessEquals(HeaderStyle.gap, epsilon: 0.5),
    );
  });
}
