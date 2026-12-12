import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/song_ref.dart';

/// Accès à la bibliothèque musicale du téléphone via MediaStore.
/// Les morceaux sont lus à leur emplacement d'origine (content URI) — zéro copie.
class AudioLibrary {
  final OnAudioQuery _q = OnAudioQuery();

  /// Demande la permission de lire les fichiers audio.
  /// Android 13+ : READ_MEDIA_AUDIO ; versions antérieures : READ_EXTERNAL_STORAGE.
  Future<bool> ensurePermission() async {
    if (await Permission.audio.request().isGranted) return true;
    if (await Permission.storage.request().isGranted) return true;
    return false;
  }

  Future<bool> isPermissionDeniedForever() async {
    return await Permission.audio.isPermanentlyDenied ||
        await Permission.storage.isPermanentlyDenied;
  }

  /// Liste tous les morceaux de l'appareil, triés par titre.
  Future<List<SongRef>> queryAll() async {
    final songs = await _q.querySongs(
      sortType: SongSortType.TITLE,
      orderType: OrderType.ASC_OR_SMALLER,
      uriType: UriType.EXTERNAL,
      ignoreCase: true,
    );
    return songs
        .where((s) => s.isMusic == true && (s.uri != null))
        .map((s) => SongRef(
              id: s.id,
              uri: s.uri!,
              title: s.title,
              artist: s.artist ?? 'Inconnu',
              durationMs: s.duration ?? 0,
              folder: _folderOf(s.data),
            ))
        .toList();
  }

  /// Extrait le répertoire à partir du chemin complet du fichier.
  static String _folderOf(String? data) {
    if (data == null || data.isEmpty) return '';
    final i = data.lastIndexOf(RegExp(r'[\\/]'));
    return i <= 0 ? '' : data.substring(0, i);
  }
}
