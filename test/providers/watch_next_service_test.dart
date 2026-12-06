import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:flauncher/providers/watch_next_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

import '../mocks.mocks.dart';

void main() {
  const poster = 'content://test/primary';
  const thumbnail = 'content://test/thumbnail';

  testWidgets('mixes recommendation sources before applying the limit', (tester) async {
    final channel = MockFLauncherChannel();
    final settings = MockSettingsService();
    when(settings.watchNextMaxItems).thenReturn(3);
    when(channel.checkWatchNextPermission()).thenAnswer((_) async => true);
    final records = <Map<dynamic, dynamic>>[
      for (var id = 1; id <= 5; id++)
        {'id': -id, 'title': 'A$id', 'packageName': 'app.a'},
      {'id': -6, 'title': 'B', 'packageName': 'app.b'},
      {'id': -7, 'title': 'C', 'packageName': 'app.c'},
    ];
    when(channel.getWatchNextItems()).thenAnswer((_) async => records);
    final service = WatchNextService(channel, settingsService: settings);
    try {
      await tester.pump();
      expect(service.items.map((item) => item.packageName).toSet(),
          {'app.a', 'app.b', 'app.c'});
      final firstOrder = service.items.map((item) => item.id).toList();
      when(channel.getWatchNextItems()).thenAnswer((_) async => records.reversed.toList());
      await service.refreshItems();
      expect(service.items.map((item) => item.id), firstOrder);
    } finally {
      service.dispose();
    }
  });

  testWidgets('uses watch history only for sources without recommendations', (tester) async {
    final channel = MockFLauncherChannel();
    when(channel.checkWatchNextPermission()).thenAnswer((_) async => true);
    when(channel.getWatchNextItems()).thenAnswer((_) async => [
      {'id': -1, 'title': 'Recommendation A', 'packageName': 'app.a'},
      {'id': 1, 'title': 'History A', 'packageName': 'app.a'},
      {'id': 2, 'title': 'History B', 'packageName': 'app.b'},
      {'id': 3, 'title': 'History C', 'packageName': 'app.c'},
    ]);
    final service = WatchNextService(channel);
    try {
      await tester.pump();
      expect(service.items.map((item) => item.id).toSet(), {-1, 2, 3});
    } finally {
      service.dispose();
    }
  });

  testWidgets('queues provider events and keeps artwork until it is replaced', (tester) async {
    final changes = StreamController<void>();
    final channel = MockFLauncherChannel();
    final first = Uint8List.fromList([1]);
    final replacement = Uint8List.fromList([2]);
    final nextArtwork = Completer<Uint8List>();
    final firstQuery = Completer<List<Map<dynamic, dynamic>>>();
    final items = <Map<dynamic, dynamic>>[
      {'id': 1, 'title': 'Episode', 'posterUri': poster},
    ];
    var queries = 0;
    var reads = 0;
    when(channel.checkWatchNextPermission()).thenAnswer((_) async => true);
    when(channel.getWatchNextItems()).thenAnswer((_) {
      queries++;
      return queries == 1 ? firstQuery.future : Future.value(items);
    });
    when(channel.loadContentUriImage(poster, maxSize: 640)).thenAnswer((_) {
      reads++;
      return reads == 1 ? Future.value(first) : nextArtwork.future;
    });

    final service = WatchNextService(channel, changes: changes.stream);
    try {
      await tester.pump();
      changes.add(null);
      await tester.pump();
      expect(queries, 1);
      firstQuery.complete(items);
      await tester.pump();
      expect(queries, 2);
      expect(reads, 2);
      expect(service.getCachedPoster(poster), first);

      nextArtwork.complete(replacement);
      await tester.pump();
      expect(service.getCachedPoster(poster), replacement);
    } finally {
      service.dispose();
      unawaited(changes.close());
    }
  });

  testWidgets('uses a thumbnail while retrying the primary poster', (tester) async {
    final channel = MockFLauncherChannel();
    when(channel.checkWatchNextPermission()).thenAnswer((_) async => true);
    when(channel.getWatchNextItems()).thenAnswer((_) async => [
          {'id': 1, 'title': 'Episode', 'posterUri': poster, 'thumbnailUri': thumbnail},
        ]);

    final primaryBytes = Uint8List.fromList([1]);
    final fallbackBytes = Uint8List.fromList([2]);
    int requests = 0;
    when(channel.loadContentUriImage(poster, maxSize: 640)).thenAnswer((_) async {
      requests++;
      return requests == 1 ? Uint8List(0) : primaryBytes;
    });
    when(channel.loadContentUriImage(thumbnail, maxSize: 640)).thenAnswer((_) async => fallbackBytes);

    final service = WatchNextService(channel);
    try {
      await tester.pump();
      final item = service.items.single;
      expect(service.getPosterUriForItem(item), thumbnail);
      expect(service.getCachedPoster(thumbnail), fallbackBytes);
      expect(requests, 1);

      await tester.pump(const Duration(seconds: 8));
      expect(service.getPosterUriForItem(item), poster);
      expect(service.getCachedPoster(poster), primaryBytes);
      expect(requests, 2);
    } finally {
      service.dispose();
    }
  });

  testWidgets('restores an item hidden after a temporary poster failure', (tester) async {
    final channel = MockFLauncherChannel();
    final settings = MockSettingsService();
    when(settings.watchNextHideProgramsWithoutImages).thenReturn(true);
    when(settings.watchNextExcludedPackages).thenReturn([]);
    when(settings.watchNextMaxItems).thenReturn(0);
    when(channel.checkWatchNextPermission()).thenAnswer((_) async => true);
    when(channel.getWatchNextItems()).thenAnswer((_) async => [
          {'id': 1, 'title': 'Episode', 'posterUri': poster},
        ]);

    int requests = 0;
    when(channel.loadContentUriImage(poster, maxSize: 640)).thenAnswer((_) async {
      requests++;
      return requests == 1 ? Uint8List(0) : Uint8List.fromList([1]);
    });

    final service = WatchNextService(channel, settingsService: settings);
    try {
      await tester.pump();
      expect(service.items, isEmpty);

      await tester.pump(const Duration(seconds: 8));
      expect(service.items.single.title, 'Episode');
      expect(requests, 2);
    } finally {
      service.dispose();
    }
  });

  testWidgets('a resume within a minute of the last refresh skips the re-query', (tester) async {
    DateTime now = DateTime(2026, 12, 6);
    final channel = MockFLauncherChannel();
    when(channel.checkWatchNextPermission()).thenAnswer((_) async => true);
    var queries = 0;
    when(channel.getWatchNextItems()).thenAnswer((_) async {
      queries++;
      return [
        {'id': 1, 'title': 'Episode', 'packageName': 'app.a'},
      ];
    });
    final service = WatchNextService(channel, clock: () => now);
    try {
      await tester.pump();
      expect(queries, 1);

      now = now.add(const Duration(seconds: 30));
      await service.refreshPermissionAndItems();
      expect(queries, 1);

      now = now.add(const Duration(seconds: 31));
      await service.refreshPermissionAndItems();
      expect(queries, 2);
    } finally {
      service.dispose();
    }
  });

  testWidgets('an empty item list forces a re-query even within the cooldown', (tester) async {
    DateTime now = DateTime(2026, 12, 6);
    final channel = MockFLauncherChannel();
    when(channel.checkWatchNextPermission()).thenAnswer((_) async => true);
    var queries = 0;
    when(channel.getWatchNextItems()).thenAnswer((_) async {
      queries++;
      return [];
    });
    final service = WatchNextService(channel, clock: () => now);
    try {
      await tester.pump();
      expect(queries, 1);

      await service.refreshPermissionAndItems();
      expect(queries, 2);
    } finally {
      service.dispose();
    }
  });

  testWidgets('generates at most two placeholders at a time', (tester) async {
    final channel = MockFLauncherChannel();
    when(channel.checkWatchNextPermission()).thenAnswer((_) async => true);
    when(channel.getWatchNextItems()).thenAnswer((_) async => [
          for (var id = 1; id <= 5; id++)
            {'id': id, 'title': 'T$id', 'packageName': 'app.a'},
        ]);
    final pending = Queue<Completer<Uint8List?>>();
    var active = 0;
    var peak = 0;
    final service = WatchNextService(channel, placeholderGenerator: (item) {
      active++;
      peak = peak > active ? peak : active;
      final completer = Completer<Uint8List?>();
      pending.add(completer);
      return completer.future.whenComplete(() => active--);
    });
    try {
      await tester.pump();
      expect(peak, 2);
      expect(pending.length, 2);

      pending.removeFirst().complete(Uint8List.fromList([1]));
      await tester.pump();
      expect(peak, 2);
      expect(pending.length, 2);
    } finally {
      for (final completer in pending) {
        completer.complete(null);
      }
      service.dispose();
    }
  });

  testWidgets('provider-driven artwork reload keeps generated placeholders', (tester) async {
    final changes = StreamController<void>();
    final channel = MockFLauncherChannel();
    when(channel.checkWatchNextPermission()).thenAnswer((_) async => true);
    when(channel.getWatchNextItems()).thenAnswer((_) async => [
          {'id': 1, 'title': 'Episode', 'packageName': 'app.a'},
        ]);
    var generations = 0;
    final service = WatchNextService(
      channel,
      changes: changes.stream,
      placeholderGenerator: (item) async {
        generations++;
        return Uint8List.fromList([9]);
      },
    );
    try {
      await tester.pump();
      expect(generations, 1);

      changes.add(null);
      await tester.pump();
      expect(generations, 1);
      expect(service.getCachedPoster('placeholder://1'), isNotNull);
    } finally {
      service.dispose();
      unawaited(changes.close());
    }
  });
}
