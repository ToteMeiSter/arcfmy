/*
 * FLauncher
 * Copyright (C) 2021  Étienne Fesser
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

import 'dart:typed_data';

import 'package:flauncher/l10n/app_localizations.dart';
import 'package:flauncher/models/app.dart';
import 'package:flauncher/models/category.dart';
import 'package:flauncher/providers/apps_service.dart';
import 'package:flauncher/providers/settings_service.dart';
import 'package:flauncher/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../mocks.dart';
import '../mocks.mocks.dart';

// A 1x1 transparent PNG, the same bytes flauncher_test uses for icon stubs.
final Uint8List kPng1x1 = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  setUpAll(() async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.window.physicalSizeTestValue = const Size(1280, 720);
    binding.window.devicePixelRatioTestValue = 1.0;
  });

  // The tile carries the app name only in its error branch; once artwork bytes are
  // loaded the name text disappears and an InkImage takes its place. This is the
  // regression face of the 06.12 projector defect: busy-rejected reads left every
  // tile in the error branch for the whole session.
  testWidgets("AppCard displays the banner once AppsService returns bytes", (tester) async {
    final appsService = MockAppsService();
    final settingsService = MockSettingsService();
    final Category category = fakeCategory(name: "Избранное", order: 0);
    final App app = fakeApp(
      packageName: "ru.kinopoisk.tv",
      name: "Кинопоиск",
      version: "1.0.0",
      hidden: false,
    );

    when(appsService.getAppBanner(app.packageName)).thenAnswer((_) async => kPng1x1);
    when(appsService.getAppIcon(any)).thenAnswer((_) async => Uint8List(0));
    when(appsService.hasCustomBanner(any)).thenAnswer((_) async => false);
    when(appsService.isAppInFavorites(any)).thenReturn(false);
    when(appsService.consumeDirtyImage(any)).thenReturn(false);
    when(appsService.pendingReorderFocusPackage).thenReturn(null);
    when(appsService.pendingReorderFocusCategoryId).thenReturn(null);
    when(settingsService.appHighlightAnimationEnabled).thenReturn(false);
    when(settingsService.showAppNamesBelowIcons).thenReturn(false);
    when(settingsService.accentColorHex).thenReturn('FFFFFFFF');
    when(settingsService.showFocusBorders).thenReturn(true);
    when(settingsService.focusBorderThickness).thenReturn(3.0);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppsService>.value(value: appsService),
          ChangeNotifierProvider<SettingsService>.value(value: settingsService),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 180,
                child: AppCard(
                  application: app,
                  category: category,
                  autofocus: false,
                  onMove: (_) {},
                  onMoveEnd: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // The read is still in flight: the loading branch shows a spinner, not the name.
    expect(find.text("Кинопоиск"), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // First pump flushes the future completion and schedules the setState, the
    // second builds the image branch.
    await tester.pump();
    await tester.pump();

    // Banner bytes arrived: the image branch replaced loading and error branches.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text("Кинопоиск"), findsNothing);
    expect(
      find.byWidgetPredicate((widget) => widget is Ink),
      findsOneWidget,
    );
  });

  testWidgets("AppCard falls back to the app name when banner and icon reads fail", (tester) async {
    final appsService = MockAppsService();
    final settingsService = MockSettingsService();
    final Category category = fakeCategory(name: "Избранное", order: 0);
    final App app = fakeApp(
      packageName: "ru.kinopoisk.tv",
      name: "Кинопоиск",
      version: "1.0.0",
      hidden: false,
    );

    when(appsService.getAppBanner(app.packageName))
        .thenThrow(PlatformException(code: "app_banner_busy"));
    when(appsService.getAppIcon(app.packageName))
        .thenThrow(PlatformException(code: "app_icon_busy"));
    when(appsService.hasCustomBanner(any)).thenAnswer((_) async => false);
    when(appsService.isAppInFavorites(any)).thenReturn(false);
    when(appsService.consumeDirtyImage(any)).thenReturn(false);
    when(appsService.pendingReorderFocusPackage).thenReturn(null);
    when(appsService.pendingReorderFocusCategoryId).thenReturn(null);
    when(settingsService.appHighlightAnimationEnabled).thenReturn(false);
    when(settingsService.showAppNamesBelowIcons).thenReturn(false);
    when(settingsService.accentColorHex).thenReturn('FFFFFFFF');
    when(settingsService.showFocusBorders).thenReturn(true);
    when(settingsService.focusBorderThickness).thenReturn(3.0);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppsService>.value(value: appsService),
          ChangeNotifierProvider<SettingsService>.value(value: settingsService),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 180,
                child: AppCard(
                  application: app,
                  category: category,
                  autofocus: false,
                  onMove: (_) {},
                  onMoveEnd: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text("Кинопоиск"), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) => widget.runtimeType.toString() == 'InkImage'),
      findsNothing,
    );
  });
}
