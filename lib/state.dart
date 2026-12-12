import 'package:flutter/foundation.dart';
import 'models/playlist.dart';
import 'services/storage.dart';
import 'services/player_engine.dart';
import 'services/audio_library.dart';

/// État global : la liste des playlists et sa persistance.
class AppState extends ChangeNotifier {
  final Storage _storage = Storage();
  List<Playlist> playlists = [];

  Future<void> load() async {
    playlists = await _storage.load();
    notifyListeners();
  }

  Future<void> persist() async => _storage.save(playlists);

  Playlist create(String name) {
    final p = Playlist.create(name);
    playlists.add(p);
    persist();
    notifyListeners();
    return p;
  }

  void rename(Playlist p, String name) {
    if (name.trim().isNotEmpty) p.name = name.trim();
    persist();
    notifyListeners();
  }

  void delete(Playlist p) {
    playlists.remove(p);
    persist();
    notifyListeners();
  }

  /// À appeler après toute modification d'une playlist (config, morceaux).
  void touch() {
    persist();
    notifyListeners();
  }
}

// Instances globales (simples singletons, pas de package d'injection).
final appState = AppState();
final engine = PlayerEngine();
final library = AudioLibrary();
