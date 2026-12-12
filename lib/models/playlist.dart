import 'dart:math';
import 'song_ref.dart';

/// Config propre à chaque playlist : fenêtre de temps aléatoire, fondu, etc.
class PlaylistConfig {
  int minMs;
  int maxMs;
  double fadeSec;
  bool shuffle;
  double volume;
  bool simpleMode; // lecteur simple : sans fenêtre ni fondu
  bool randomStart; // démarrer chaque morceau à une position aléatoire

  PlaylistConfig({
    this.minMs = 60000, // 1:00
    this.maxMs = 180000, // 3:00
    this.fadeSec = 5,
    this.shuffle = true,
    this.volume = 0.9,
    this.simpleMode = false,
    this.randomStart = false,
  });

  Map<String, dynamic> toJson() => {
        'minMs': minMs,
        'maxMs': maxMs,
        'fadeSec': fadeSec,
        'shuffle': shuffle,
        'volume': volume,
        'simpleMode': simpleMode,
        'randomStart': randomStart,
      };

  factory PlaylistConfig.fromJson(Map<String, dynamic> j) => PlaylistConfig(
        minMs: (j['minMs'] ?? 60000) as int,
        maxMs: (j['maxMs'] ?? 180000) as int,
        fadeSec: ((j['fadeSec'] ?? 5) as num).toDouble(),
        shuffle: (j['shuffle'] ?? true) as bool,
        volume: ((j['volume'] ?? 0.9) as num).toDouble(),
        simpleMode: (j['simpleMode'] ?? false) as bool,
        randomStart: (j['randomStart'] ?? false) as bool,
      );
}

class Playlist {
  final String id;
  String name;
  PlaylistConfig config;
  List<SongRef> songs;

  Playlist({
    required this.id,
    required this.name,
    required this.config,
    required this.songs,
  });

  factory Playlist.create(String name) => Playlist(
        id: '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 32)}',
        name: name.trim().isEmpty ? 'Sans titre' : name.trim(),
        config: PlaylistConfig(),
        songs: [],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'config': config.toJson(),
        'songs': songs.map((s) => s.toJson()).toList(),
      };

  factory Playlist.fromJson(Map<String, dynamic> j) => Playlist(
        id: j['id'] as String,
        name: j['name'] as String,
        config: PlaylistConfig.fromJson(
            (j['config'] as Map).cast<String, dynamic>()),
        songs: ((j['songs'] ?? []) as List)
            .map((e) => SongRef.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
      );
}
