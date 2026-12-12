/// Référence vers un morceau de la bibliothèque MediaStore.
/// On ne stocke QUE la référence (id + content URI + métadonnées),
/// jamais une copie du fichier audio.
class SongRef {
  final int id;
  final String uri; // content://media/external/audio/media/<id>
  final String title;
  final String artist;
  final int durationMs;
  final String folder; // répertoire du fichier (pour la vue Dossiers)

  const SongRef({
    required this.id,
    required this.uri,
    required this.title,
    required this.artist,
    required this.durationMs,
    this.folder = '',
  });

  /// Nom court du dossier (dernier segment du chemin).
  String get folderName {
    if (folder.isEmpty) return 'Autres';
    final parts = folder.split(RegExp(r'[\\/]'));
    final last = parts.where((p) => p.isNotEmpty).toList();
    return last.isEmpty ? 'Autres' : last.last;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uri': uri,
        'title': title,
        'artist': artist,
        'durationMs': durationMs,
        'folder': folder,
      };

  factory SongRef.fromJson(Map<String, dynamic> j) => SongRef(
        id: j['id'] as int,
        uri: j['uri'] as String,
        title: (j['title'] ?? '') as String,
        artist: (j['artist'] ?? '') as String,
        durationMs: (j['durationMs'] ?? 0) as int,
        folder: (j['folder'] ?? '') as String,
      );
}
