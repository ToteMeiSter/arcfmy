import 'package:flauncher/models/watch_next_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shows the episode title and calculates progress from provider data', () {
    final item = WatchNextItem.fromMap({
      'id': 1,
      'title': 'Series',
      'episodeTitle': 'Episode 2',
      'playbackPosition': 120000,
      'duration': 300000,
    });

    expect(item.displayTitle, 'Series · Episode 2');
    expect(item.progressPercent, 40);
    expect(WatchNextItem.fromMap(item.toMap()).playbackPosition, 120000);
  });

  test('hides missing or finished progress and avoids duplicate titles', () {
    final item = WatchNextItem.fromMap({
      'id': 1,
      'title': 'Series',
      'episodeTitle': ' Series ',
      'playbackPosition': 300000,
      'duration': 300000,
    });

    expect(item.displayTitle, 'Series');
    expect(item.progressPercent, isNull);
    expect(WatchNextItem.fromMap({'id': 2, 'progressPercent': 13}).progressPercent, 13);
  });
}
