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

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class FLauncherChannel {
  static const _methodChannel = MethodChannel('me.efesser.flauncher/method');
  static const _appsEventChannel = EventChannel('me.efesser.flauncher/event_apps');
  static const _networkEventChannel = EventChannel('me.efesser.flauncher/event_network');

  static const _watchNextMaxItems = 50;

  /// Backoff before each retry of a read the native background executor rejected
  /// with a *_busy code (queue full). The queue drains within seconds, so a delayed
  /// re-request succeeds; without the retry a cold-start burst left tiles without
  /// artwork for the whole session (06.12 projector run). An empty list disables
  /// the retry (tests).
  static const defaultBusyRetryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 16),
  ];

  final List<Duration> _busyRetryDelays;

  FLauncherChannel({List<Duration> busyRetryDelays = defaultBusyRetryDelays})
      : _busyRetryDelays = busyRetryDelays;

  /// Runs [invoke], retrying after each delay while the native side answers with a
  /// queue-full code; the last error is rethrown once the delays are exhausted.
  /// The native artwork replies are never null; the cast keeps the nullable
  /// invokeMethod/invokeListMethod futures out of the callers.
  Future<T> _retryOnBusy<T>(Future<T?> Function() invoke) async {
    for (var attempt = 0;; attempt++) {
      try {
        return (await invoke()) as T;
      } on PlatformException catch (error) {
        if (!error.code.endsWith('_busy') || attempt >= _busyRetryDelays.length) {
          rethrow;
        }
        await Future.delayed(_busyRetryDelays[attempt]);
      }
    }
  }

  /// Called when HOME is pressed while the launcher is already on screen.
  static void setHomePressedHandler(VoidCallback? onHomePressed) =>
      _methodChannel.setMethodCallHandler(
        onHomePressed == null
            ? null
            : (call) async {
                if (call.method == 'homePressed') onHomePressed();
              },
      );

  static Future<void> openNotificationOverlaySettings({required bool russian}) =>
      _methodChannel.invokeMethod<void>('openNotificationOverlaySettings', russian);

  Future<List<Map<dynamic, dynamic>>> getApplications() async {
    return _retryOnBusy(
      () => _methodChannel.invokeListMethod("getApplications"),
    );
  }

  Future<Uint8List> getApplicationBanner(String packageName) async {
    Uint8List bytes = await _retryOnBusy<Uint8List>(
      () => _methodChannel.invokeMethod<Uint8List>("getApplicationBanner", packageName),
    );
    return bytes;
  }

  Future<Uint8List> getApplicationIcon(String packageName) async {
    Uint8List bytes = await _retryOnBusy<Uint8List>(
      () => _methodChannel.invokeMethod<Uint8List>("getApplicationIcon", packageName),
    );
    return bytes;
  }

  Future<bool> applicationExists(String packageName) async =>
      await _methodChannel.invokeMethod('applicationExists', packageName);

  Future<void> launchActivityFromAction(String action) async => await _methodChannel.invokeMethod('launchActivityFromAction', action);

  Future<void> launchApp(String packageName) async => await _methodChannel.invokeMethod('launchApp', packageName);

  Future<void> openSettings() async => await _methodChannel.invokeMethod('openSettings');

  Future<void> openAppInfo(String packageName) async => await _methodChannel.invokeMethod('openAppInfo', packageName);

  Future<void> uninstallApp(String packageName) async => await _methodChannel.invokeMethod('uninstallApp', packageName);

  Future<bool> isDefaultLauncher() async => await _methodChannel.invokeMethod('isDefaultLauncher');

  Future<bool> checkForGetContentAvailability() async =>
      await _methodChannel.invokeMethod("checkForGetContentAvailability");

  Future<Map<String, dynamic>> getActiveNetworkInformation() async {
    Map<dynamic, dynamic> map = await _methodChannel.invokeMethod("getActiveNetworkInformation");
    return map.cast<String, dynamic>();
  }

  Future<int> getDailyWifiUsage() async {
    try {
      final int usage = await _methodChannel.invokeMethod("getDailyWifiUsage");
      return usage;
    } on PlatformException catch (_) {
      return -1;
    }
  }

  Future<int> getWeeklyWifiUsage() async {
    try {
      final int usage = await _methodChannel.invokeMethod("getWeeklyWifiUsage");
      return usage;
    } on PlatformException catch (_) {
      return -1;
    }
  }

  Future<int> getMonthlyWifiUsage() async {
    try {
      final int usage = await _methodChannel.invokeMethod("getMonthlyWifiUsage");
      return usage;
    } on PlatformException catch (_) {
      return -1;
    }
  }

  Future<bool> checkUsageStatsPermission() async =>
      await _methodChannel.invokeMethod("checkUsageStatsPermission");

  Future<void> requestUsageStatsPermission() async =>
      await _methodChannel.invokeMethod("requestUsageStatsPermission");

  Future<void> openWifiSettings() async =>
      await _methodChannel.invokeMethod("openWifiSettings");

  Future<void> startAmbientMode() async =>
      await _methodChannel.invokeMethod("startAmbientMode");

  Future<bool> checkMediaPermissions() async =>
      await _methodChannel.invokeMethod("checkMediaPermissions");

  Future<bool> areMediaPermissionsAvailable() async {
    try {
      final bool? result =
          await _methodChannel.invokeMethod<bool>("areMediaPermissionsAvailable");
      return result ?? false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestMediaPermissions() async =>
      await _methodChannel.invokeMethod("requestMediaPermissions");

  Future<List<Map<String, dynamic>>> getMediaStoreImages() async {
    List<Map<dynamic, dynamic>>? images = await _methodChannel.invokeListMethod("getMediaStoreImages");
    return images?.map((e) => e.cast<String, dynamic>()).toList() ?? [];
  }

  Future<List<Map<String, dynamic>>> getMediaStoreVideos() async {
    List<Map<dynamic, dynamic>>? videos = await _methodChannel.invokeListMethod("getMediaStoreVideos");
    return videos?.map((e) => e.cast<String, dynamic>()).toList() ?? [];
  }

  Future<Uint8List?> getMediaStoreVideoThumbnail(int id, {String? path}) async {
    try {
      return await _methodChannel.invokeMethod<Uint8List>(
        "getMediaStoreVideoThumbnail",
        {"id": id, "path": path},
      );
    } on PlatformException {
      return null;
    }
  }

  Future<bool> installApk(String apkPath) async =>
      await _methodChannel.invokeMethod("installApk", apkPath);

  Future<void> requestInstallUnknownAppsPermission() async =>
      await _methodChannel.invokeMethod("requestInstallUnknownAppsPermission");

  void addAppsChangedListener(void Function(Map<String, dynamic>) listener) =>
      _appsEventChannel.receiveBroadcastStream().listen((event) {
        Map<dynamic, dynamic> eventMap = event;
        listener(eventMap.cast<String, dynamic>());
      });

  void addNetworkChangedListener(void Function(Map<String, dynamic>) listener) =>
      _networkEventChannel.receiveBroadcastStream().listen((event) {
        Map<dynamic, dynamic> eventMap = event;
        listener(eventMap.cast<String, dynamic>());
      });

  static Stream<void> watchNextChanges() =>
      const EventChannel('me.efesser.flauncher/event_watch_next')
          .receiveBroadcastStream()
          .map<void>((_) {});

  // Watch Next / TV Channels API
  Future<bool> checkWatchNextPermission() async =>
      await _methodChannel.invokeMethod('checkWatchNextPermission') ?? false;

  Future<void> requestWatchNextPermission() async =>
      await _methodChannel.invokeMethod('requestWatchNextPermission');

  Future<List<Map<dynamic, dynamic>>> getWatchNextItems() async {
    try {
      var result = await _methodChannel.invokeMethod('getWatchNextItems', _watchNextMaxItems);
      if (result == null) return [];
      return (result as List).cast<Map<dynamic, dynamic>>();
    } on PlatformException {
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<bool> launchWatchNextItem(String? packageName, String? contentId, String? action) async {
    try {
      var result = await _methodChannel.invokeMethod('launchWatchNextItem', {
        'packageName': packageName,
        'contentId': contentId,
        'action': action,
      });
      return result ?? false;
    } on PlatformException {
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Load image bytes from a content:// URI (for Watch Next posters and wallpapers).
  /// [maxSize] downscales on the Java side (inSampleSize + JPEG q85) when the larger
  /// side of the source exceeds it; null keeps the raw bytes.
  Future<Uint8List> loadContentUriImage(String contentUri, {int? maxSize}) async {
    try {
      var result = await _methodChannel.invokeMethod(
        'loadContentUriImage',
        maxSize == null ? contentUri : {'uri': contentUri, 'maxSize': maxSize},
      );
      return result ?? Uint8List(0);
    } on PlatformException {
      return Uint8List(0);
    } catch (e) {
      return Uint8List(0);
    }
  }
}
