import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/playlist.dart';

/// Persistance des playlists (métadonnées + config + références morceaux).
/// Stockage léger via shared_preferences : aucun fichier audio n'est copié.
class Storage {
  static const _key = 'fadeplay_playlists';

  Future<List<Playlist>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => Playlist.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<Playlist> playlists) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(playlists.map((p) => p.toJson()).toList()));
  }
}
