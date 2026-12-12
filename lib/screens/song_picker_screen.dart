import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme.dart';
import '../state.dart';
import '../models/song_ref.dart';
import '../utils.dart';

/// Mémorise le dernier dossier ouvert pour reprendre la navigation à la
/// réouverture du sélecteur (persiste tant que l'app tourne).
String? _rememberedFolder;

class SongPickerScreen extends StatefulWidget {
  final List<SongRef> existing;
  const SongPickerScreen({super.key, required this.existing});

  @override
  State<SongPickerScreen> createState() => _SongPickerScreenState();
}

enum _Mode { folders, all }

class _SongPickerScreenState extends State<SongPickerScreen> {
  bool _loading = true;
  bool _denied = false;
  bool _deniedForever = false;
  List<SongRef> _all = [];
  final Set<int> _selected = {};
  Set<int> _existingIds = {}; // morceaux déjà dans la playlist
  String _query = '';
  _Mode _mode = _Mode.folders;
  String? _openFolder; // dossier en cours de consultation (null = liste des dossiers)

  // Regroupement par dossier, trié par nom de dossier.
  late List<MapEntry<String, List<SongRef>>> _folders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _denied = false;
    });
    final ok = await library.ensurePermission();
    if (!ok) {
      _deniedForever = await library.isPermissionDeniedForever();
      if (mounted) {
        setState(() {
          _loading = false;
          _denied = true;
        });
      }
      return;
    }
    final songs = await library.queryAll();
    _existingIds = widget.existing.map((s) => s.id).toSet();
    _buildFolders(songs);
    if (mounted) {
      setState(() {
        _all = songs;
        // Pré-coche les morceaux déjà présents dans la playlist.
        _selected.addAll(
            songs.where((s) => _existingIds.contains(s.id)).map((s) => s.id));
        _loading = false;
        // Reprend dans le dernier dossier consulté, s'il existe encore.
        if (_rememberedFolder != null &&
            _folders.any((e) => e.key == _rememberedFolder)) {
          _openFolder = _rememberedFolder;
        }
      });
    }
  }

  void _goToFolder(String? key) {
    setState(() => _openFolder = key);
    _rememberedFolder = key;
  }

  void _buildFolders(List<SongRef> songs) {
    final map = <String, List<SongRef>>{};
    for (final s in songs) {
      map.putIfAbsent(s.folder, () => []).add(s);
    }
    _folders = map.entries.toList()
      ..sort((a, b) {
        final an = a.value.first.folderName.toLowerCase();
        final bn = b.value.first.folderName.toLowerCase();
        return an.compareTo(bn);
      });
  }

  void _toggle(int id) {
    setState(() {
      _selected.contains(id) ? _selected.remove(id) : _selected.add(id);
    });
  }

  int _selectedInFolder(List<SongRef> songs) =>
      songs.where((s) => _selected.contains(s.id)).length;

  /// Contenu final de la playlist après édition :
  /// - garde les morceaux existants encore cochés (ordre préservé) ;
  /// - garde aussi ceux absents de la bibliothèque (fichiers introuvables) ;
  /// - ajoute les nouveaux morceaux cochés, à la suite.
  List<SongRef> _buildResult() {
    final libraryIds = _all.map((s) => s.id).toSet();
    final kept = widget.existing
        .where((s) => _selected.contains(s.id) || !libraryIds.contains(s.id))
        .toList();
    final keptIds = kept.map((s) => s.id).toSet();
    final added = _all
        .where((s) => _selected.contains(s.id) && !keptIds.contains(s.id))
        .toList();
    return [...kept, ...added];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Fp.bg,
        title: const Text('Morceaux de la playlist'),
        actions: [
          if (!_loading && !_denied)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: () => Navigator.pop(context, _buildResult()),
                child: Text('Enregistrer (${_selected.length})',
                    style: const TextStyle(
                        color: Fp.accent, fontWeight: FontWeight.w600)),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Fp.accent))
          : _denied
              ? _permissionDenied()
              : _content(),
    );
  }

  Widget _content() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Rechercher un titre, un artiste…',
              prefixIcon: const Icon(Icons.search, color: Fp.dim),
              filled: true,
              fillColor: Fp.bgSoft,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        // Bascule Dossiers / Tous (masquée pendant une recherche)
        if (_query.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: SegmentedButton<_Mode>(
              segments: const [
                ButtonSegment(
                    value: _Mode.folders,
                    icon: Icon(Icons.folder_outlined),
                    label: Text('Dossiers')),
                ButtonSegment(
                    value: _Mode.all,
                    icon: Icon(Icons.sort_by_alpha),
                    label: Text('Tous')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) {
                setState(() {
                  _mode = s.first;
                  _openFolder = null;
                });
                _rememberedFolder = null;
              },
            ),
          ),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    // Recherche : liste à plat transverse.
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      final results = _all
          .where((s) =>
              s.title.toLowerCase().contains(q) ||
              s.artist.toLowerCase().contains(q))
          .toList();
      return _songList(results);
    }
    if (_mode == _Mode.all) {
      return _songList(_all);
    }
    // Mode dossiers
    if (_openFolder == null) {
      return _folderList();
    }
    final entry = _folders.firstWhere((e) => e.key == _openFolder,
        orElse: () => MapEntry(_openFolder!, <SongRef>[]));
    return Column(
      children: [
        InkWell(
          onTap: () => _goToFolder(null),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Fp.bgSoft,
            child: Row(
              children: [
                const Icon(Icons.arrow_back, size: 18, color: Fp.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.value.isEmpty
                        ? _openFolder!
                        : entry.value.first.folderName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () => _selectAllInFolder(entry.value),
                  child: Text(
                    _selectedInFolder(entry.value) == entry.value.length
                        ? 'Tout retirer'
                        : 'Tout cocher',
                    style: const TextStyle(color: Fp.accent),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: _songList(entry.value)),
      ],
    );
  }

  void _selectAllInFolder(List<SongRef> songs) {
    final allSelected = _selectedInFolder(songs) == songs.length;
    setState(() {
      for (final s in songs) {
        if (allSelected) {
          _selected.remove(s.id);
        } else {
          _selected.add(s.id);
        }
      }
    });
  }

  Widget _folderList() {
    if (_folders.isEmpty) {
      return const Center(
        child: Text('Aucun morceau trouvé.', style: TextStyle(color: Fp.dim)),
      );
    }
    return ListView.builder(
      key: const PageStorageKey('folderList'),
      itemCount: _folders.length,
      itemBuilder: (context, i) {
        final entry = _folders[i];
        final songs = entry.value;
        final selCount = _selectedInFolder(songs);
        // Case du dossier : cochée (tout), vide (rien), intermédiaire (partiel).
        final bool? folderChecked =
            selCount == 0 ? false : (selCount == songs.length ? true : null);
        return InkWell(
          onTap: () => _goToFolder(entry.key),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                Checkbox(
                  value: folderChecked,
                  tristate: true,
                  activeColor: Fp.accent,
                  onChanged: (_) => _selectAllInFolder(songs),
                ),
                const Icon(Icons.folder, color: Fp.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(songs.first.folderName,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        '${songs.length} morceau${songs.length > 1 ? 'x' : ''}'
                        '${selCount > 0 ? ' · $selCount sélectionné${selCount > 1 ? 's' : ''}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            color: selCount > 0 ? Fp.accent : Fp.dim),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Fp.dim),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _songList(List<SongRef> songs) {
    if (songs.isEmpty) {
      return const Center(
        child: Text('Aucun morceau.', style: TextStyle(color: Fp.dim)),
      );
    }
    return ListView.builder(
      key: PageStorageKey(
          'songs:${_openFolder ?? (_query.isNotEmpty ? 'search' : 'all')}'),
      itemCount: songs.length,
      itemBuilder: (context, i) {
        final s = songs[i];
        final sel = _selected.contains(s.id);
        final inPlaylist = _existingIds.contains(s.id);
        return CheckboxListTile(
          value: sel,
          activeColor: Fp.accent,
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: (_) => _toggle(s.id),
          secondary: inPlaylist
              ? const Tooltip(
                  message: 'Déjà dans la playlist',
                  child: Icon(Icons.playlist_add_check,
                      size: 20, color: Fp.accent))
              : null,
          title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${s.artist} · ${fmtMs(s.durationMs)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Fp.dim)),
        );
      },
    );
  }

  Widget _permissionDenied() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.library_music_outlined, size: 48, color: Fp.dim),
            const SizedBox(height: 16),
            const Text(
              'FadePlay a besoin d\'accéder à ta musique pour lister tes morceaux.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Fp.dim, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Fp.accent),
              onPressed: _deniedForever ? openAppSettings : _load,
              child: Text(
                  _deniedForever ? 'Ouvrir les réglages' : 'Autoriser l\'accès'),
            ),
          ],
        ),
      ),
    );
  }
}
