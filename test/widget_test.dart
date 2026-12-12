import 'package:flutter_test/flutter_test.dart';
import 'package:fadeplay/models/playlist.dart';

void main() {
  test('Playlist sérialise et conserve sa config', () {
    final p = Playlist.create('Test');
    p.config.fadeSec = 8;
    p.config.minMs = 5000;
    final json = p.toJson();
    final back = Playlist.fromJson(json);
    expect(back.name, 'Test');
    expect(back.config.fadeSec, 8);
    expect(back.config.minMs, 5000);
  });
}
