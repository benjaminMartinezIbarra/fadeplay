import 'package:flutter/material.dart';
import '../theme.dart';
import '../state.dart';
import '../models/playlist.dart';
import '../utils.dart';
import 'player_screen.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  String _summary(Playlist p) {
    final c = p.config;
    final n = p.songs.length;
    final base = '$n morceau${n > 1 ? 'x' : ''}';
    final shuffle = c.shuffle ? ' · aléatoire' : '';
    if (c.simpleMode) {
      return '$base · lecteur simple$shuffle';
    }
    final win = '${fmtMs(c.minMs)}–${fmtMs(c.maxMs)}';
    final rnd = c.randomStart ? ' · départ aléa.' : '';
    return '$base · $win · fondu ${c.fadeSec.toStringAsFixed(0)}s$shuffle$rnd';
  }

  Future<void> _newPlaylist(BuildContext context) async {
    final name = await _askName(context, 'Nouvelle playlist', '');
    if (name == null) return;
    final p = appState.create(name);
    if (context.mounted) {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => PlayerScreen(playlist: p)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: _MiniPlayer(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Text('◐',
                      style: TextStyle(fontSize: 24, color: Fp.accent)),
                  SizedBox(width: 10),
                  Text('FadePlay',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Mes playlists',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w600)),
                  FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: Fp.accent,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8)),
                    onPressed: () => _newPlaylist(context),
                    child: const Text('+ Nouvelle'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListenableBuilder(
                  listenable: appState,
                  builder: (context, _) {
                    if (appState.playlists.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Aucune playlist.\nTouche « + Nouvelle » pour en créer une,\npuis ajoute tes morceaux et règle sa fenêtre\nde temps + son fondu.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Fp.dim, height: 1.5),
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      itemCount: appState.playlists.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final p = appState.playlists[i];
                        return _PlaylistCard(
                          playlist: p,
                          summary: _summary(p),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => PlayerScreen(playlist: p)),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  final Playlist playlist;
  final String summary;
  final VoidCallback onTap;
  const _PlaylistCard(
      {required this.playlist, required this.summary, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Fp.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Fp.line),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 3),
                  Text(summary,
                      style: const TextStyle(fontSize: 12, color: Fp.dim)),
                ],
              ),
            ),
            const Text('›',
                style: TextStyle(fontSize: 24, color: Fp.accent)),
          ],
        ),
      ),
    );
  }
}

/// Mini-lecteur en bas de la bibliothèque : visible tant qu'un morceau joue.
class _MiniPlayer extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final song = engine.currentSong;
        final pl = engine.playlist;
        if (song == null || pl == null) return const SizedBox.shrink();
        return Material(
          color: Fp.bgSoft,
          child: SafeArea(
            top: false,
            child: InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PlayerScreen(playlist: pl)),
              ),
              child: Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Fp.line)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                          shape: BoxShape.circle, gradient: Fp.grad),
                      child: const Icon(Icons.music_note,
                          size: 20, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 14)),
                          Text(pl.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontSize: 12, color: Fp.dim)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(engine.playing ? Icons.pause : Icons.play_arrow,
                          size: 28),
                      onPressed: () => engine.toggle(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Petite boîte de dialogue pour saisir/renommer un nom de playlist.
Future<String?> _askName(
    BuildContext context, String title, String initial) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Fp.card,
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLength: 60,
        decoration: const InputDecoration(hintText: 'Nom de la playlist'),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Fp.accent),
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('Enregistrer')),
      ],
    ),
  );
}

// Réutilisé par le lecteur (renommer).
Future<String?> askName(BuildContext context, String title, String initial) =>
    _askName(context, title, initial);
