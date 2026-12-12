import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme.dart';
import '../state.dart';
import '../models/playlist.dart';
import '../models/song_ref.dart';
import '../utils.dart';
import 'library_screen.dart' show askName;
import 'song_picker_screen.dart';

class PlayerScreen extends StatefulWidget {
  final Playlist playlist;
  const PlayerScreen({super.key, required this.playlist});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with SingleTickerProviderStateMixin {
  Timer? _ticker;
  late final AnimationController _spin;

  Playlist get pl => widget.playlist;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
        vsync: this, duration: const Duration(seconds: 6))
      ..repeat();
    // Permission notifications (Android 13+) pour afficher les contrôles de lecture.
    Permission.notification.request();
    // Ne (ré)ouvre le moteur que si ce n'est pas déjà cette playlist qui joue,
    // pour ne pas couper / redémarrer la lecture en cours quand on revient.
    if (engine.playlist?.id != pl.id) {
      engine.open(pl);
    }
    _ticker = Timer.periodic(
        const Duration(milliseconds: 250), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _spin.dispose();
    // NE PAS arrêter le moteur : la musique continue quand on revient à la
    // bibliothèque (et en arrière-plan). L'arrêt se fait via pause/suppression.
    super.dispose();
  }

  Future<void> _addSongs() async {
    // Le sélecteur édite le contenu complet (ajouts + retraits) et renvoie
    // la nouvelle liste. null = retour sans enregistrer.
    final result = await Navigator.push<List<SongRef>>(
      context,
      MaterialPageRoute(
          builder: (_) => SongPickerScreen(existing: pl.songs)),
    );
    if (result == null) return;
    pl.songs = result;
    appState.touch();
    engine.onConfigChanged();
    setState(() {});
  }

  void _removeSong(int i) {
    pl.songs.removeAt(i);
    appState.touch();
    engine.onConfigChanged();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: engine,
          builder: (context, _) {
            final cur = engine.currentSong;
            final pos = engine.position;
            final dur = engine.duration;
            final progress = (dur.inMilliseconds > 0)
                ? pos.inMilliseconds / dur.inMilliseconds
                : 0.0;
            return Column(
              children: [
                _topBar(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                    children: [
                      _nowPlaying(cur, progress, pos, dur),
                      const SizedBox(height: 20),
                      _controls(),
                      const SizedBox(height: 16),
                      _quickRow(),
                      const SizedBox(height: 18),
                      _songList(),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, size: 30),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: Text(pl.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w600)),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
    );
  }

  Widget _nowPlaying(
      SongRef? cur, double progress, Duration pos, Duration dur) {
    String nextLabel = '';
    if (engine.nextSong != null) nextLabel = 'Ensuite : ${engine.nextSong!.title}';
    String countdown = 'Prochaine transition : —';
    if (pl.config.simpleMode) {
      countdown = engine.playing
          ? '▶ Lecteur simple'
          : (cur != null ? 'En pause' : 'Lecteur simple');
    } else if (engine.playing && engine.crossfading) {
      countdown = '✨ Fondu en cours…';
    } else if (engine.playing && engine.timeToNext != null) {
      countdown = 'Prochaine transition dans ${fmtDuration(engine.timeToNext!)}';
    } else if (!engine.playing && cur != null) {
      countdown = 'En pause';
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 20),
      decoration: BoxDecoration(
        color: Fp.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Fp.line),
      ),
      child: Column(
        children: [
          RotationTransition(
            turns: engine.playing
                ? _spin
                : const AlwaysStoppedAnimation(0),
            child: Container(
              width: 120,
              height: 120,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: Fp.grad,
              ),
              child: Center(
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, color: Fp.bg),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(cur?.title ?? (pl.songs.isEmpty ? 'Aucun morceau' : 'Prêt'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          SizedBox(
            height: 18,
            child: Text(nextLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Fp.dim)),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: Fp.bgSoft,
              valueColor: const AlwaysStoppedAnimation(Fp.accent),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(fmtDuration(pos),
                  style: const TextStyle(fontSize: 12, color: Fp.dim)),
              Text(fmtDuration(dur),
                  style: const TextStyle(fontSize: 12, color: Fp.dim)),
            ],
          ),
          const SizedBox(height: 12),
          Text(countdown,
              style: const TextStyle(fontSize: 13, color: Fp.accent)),
        ],
      ),
    );
  }

  Widget _controls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _circleBtn(Icons.skip_previous, 56, engine.previous),
        const SizedBox(width: 22),
        _circleBtn(
          engine.playing ? Icons.pause : Icons.play_arrow,
          72,
          engine.toggle,
          gradient: true,
        ),
        const SizedBox(width: 22),
        _circleBtn(Icons.skip_next, 56, engine.next),
      ],
    );
  }

  Widget _circleBtn(IconData icon, double size, VoidCallback onTap,
      {bool gradient = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: gradient ? Fp.grad : null,
          color: gradient ? null : Fp.bgSoft,
          border: gradient ? null : Border.all(color: Fp.line),
        ),
        child: Icon(icon, size: size * 0.42, color: Colors.white),
      ),
    );
  }

  Widget _quickRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        GestureDetector(
          onTap: () {
            pl.config.shuffle = !pl.config.shuffle;
            appState.touch();
            engine.onConfigChanged();
            setState(() {});
          },
          child: Row(
            children: [
              Icon(
                pl.config.shuffle ? Icons.check_box : Icons.check_box_outline_blank,
                color: pl.config.shuffle ? Fp.accent : Fp.dim,
                size: 22,
              ),
              const SizedBox(width: 8),
              const Text('Aléatoire', style: TextStyle(fontSize: 14)),
            ],
          ),
        ),
        SizedBox(
          width: 190,
          child: Row(
            children: [
              const Icon(Icons.volume_up, size: 20, color: Fp.dim),
              Expanded(
                child: Slider(
                  value: pl.config.volume,
                  onChanged: (v) {
                    pl.config.volume = v;
                    engine.setVolume(v);
                    setState(() {});
                  },
                  onChangeEnd: (_) => appState.touch(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _songList() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Fp.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Fp.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Morceaux (${pl.songs.length})',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: Fp.accent,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6)),
                onPressed: _addSongs,
                child: const Text('+ Ajouter'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (pl.songs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Touche « + Ajouter » pour choisir des morceaux\ndepuis la bibliothèque du téléphone.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Fp.dim, fontSize: 13, height: 1.4),
              ),
            )
          else
            ...List.generate(pl.songs.length, (i) {
              final s = pl.songs[i];
              final active = engine.currentSong?.id == s.id;
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => engine.playSongAt(i),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  decoration: BoxDecoration(
                    color: active
                        ? Fp.accent.withValues(alpha: 0.16)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        child: active && engine.playing
                            ? const Icon(Icons.graphic_eq,
                                size: 16, color: Fp.accent)
                            : Text('${i + 1}',
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                    color: Fp.dim, fontSize: 12)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 14)),
                            if (s.artist.isNotEmpty)
                              Text(s.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 11, color: Fp.dim)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close,
                            size: 18, color: Fp.dim),
                        onPressed: () => _removeSong(i),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  // ---------- Réglages (bottom sheet) ----------
  void _openSettings() {
    final c = pl.config;
    final minMinCtrl = TextEditingController(text: '${c.minMs ~/ 60000}');
    final minSecCtrl = TextEditingController(text: '${(c.minMs % 60000) ~/ 1000}');
    final maxMinCtrl = TextEditingController(text: '${c.maxMs ~/ 60000}');
    final maxSecCtrl = TextEditingController(text: '${(c.maxMs % 60000) ~/ 1000}');

    int toInt(String s) => int.tryParse(s.trim()) ?? 0;
    void readWindow() {
      var minMs = (toInt(minMinCtrl.text) * 60 + toInt(minSecCtrl.text)) * 1000;
      var maxMs = (toInt(maxMinCtrl.text) * 60 + toInt(maxSecCtrl.text)) * 1000;
      if (minMs < 2000) minMs = 2000;
      if (maxMs < minMs) maxMs = minMs;
      c.minMs = minMs;
      c.maxMs = maxMs;
      appState.touch();
      engine.refreshWindow();
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Fp.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 18, 20, MediaQuery.of(context).viewInsets.bottom + 28),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Réglages de la playlist',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w600)),
                        IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close)),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: Fp.accent,
                      value: c.simpleMode,
                      onChanged: (v) {
                        setSheet(() => c.simpleMode = v);
                        appState.touch();
                        engine.refreshWindow();
                        setState(() {});
                      },
                      title: const Text('Mode lecteur simple'),
                      subtitle: const Text(
                          'Joue chaque morceau en entier, sans fenêtre ni fondu.',
                          style: TextStyle(fontSize: 12, color: Fp.dim)),
                    ),
                    if (!c.simpleMode) ...[
                      const SizedBox(height: 8),
                      const Text('Fenêtre de temps par morceau',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      const Text(
                          'Durée aléatoire entre Min et Max (minutes : secondes), puis enchaînement en fondu.',
                          style: TextStyle(fontSize: 12, color: Fp.dim)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                              child: _timeField(
                                  'Min', minMinCtrl, minSecCtrl, readWindow)),
                          const SizedBox(width: 14),
                          Expanded(
                              child: _timeField(
                                  'Max', maxMinCtrl, maxSecCtrl, readWindow)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text('Durée du fondu (crossfade)',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      Row(
                        children: [
                          Expanded(
                            child: Slider(
                              value: c.fadeSec,
                              min: 1,
                              max: 15,
                              divisions: 28,
                              label: '${c.fadeSec.toStringAsFixed(1)} s',
                              onChanged: (v) => setSheet(() => c.fadeSec = v),
                              onChangeEnd: (_) {
                                appState.touch();
                                setState(() {});
                              },
                            ),
                          ),
                          SizedBox(
                            width: 52,
                            child: Text('${c.fadeSec.toStringAsFixed(1)} s',
                                textAlign: TextAlign.right),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: Fp.accent,
                        value: c.randomStart,
                        onChanged: (v) {
                          setSheet(() => c.randomStart = v);
                          appState.touch();
                          setState(() {});
                        },
                        title: const Text('Démarrage aléatoire'),
                        subtitle: const Text(
                            'Commence chaque morceau à un endroit au hasard (pas toujours le début).',
                            style: TextStyle(fontSize: 12, color: Fp.dim)),
                      ),
                    ] else
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                            'Fenêtre et fondu désactivés. Idéal pour des playlists de morceaux courts.',
                            style: TextStyle(fontSize: 12, color: Fp.dim)),
                      ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.edit, size: 18),
                            label: const Text('Renommer'),
                            onPressed: () async {
                              final name = await askName(
                                  context, 'Renommer la playlist', pl.name);
                              if (name != null) {
                                appState.rename(pl, name);
                                setState(() {});
                                setSheet(() {});
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                                foregroundColor: Fp.accent2,
                                side: const BorderSide(color: Fp.accent2)),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Supprimer'),
                            onPressed: () => _confirmDelete(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      minMinCtrl.dispose();
      minSecCtrl.dispose();
      maxMinCtrl.dispose();
      maxSecCtrl.dispose();
    });
  }

  Widget _timeField(String label, TextEditingController minCtrl,
      TextEditingController secCtrl, VoidCallback onChanged) {
    InputDecoration deco(String hint) => InputDecoration(
          isDense: true,
          hintText: hint,
          filled: true,
          fillColor: Fp.bgSoft,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Fp.dim)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: minCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: deco('min'),
                onChanged: (_) => onChanged(),
              ),
            ),
            const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(':')),
            Expanded(
              child: TextField(
                controller: secCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: deco('sec'),
                onChanged: (_) => onChanged(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext sheetContext) async {
    final nav = Navigator.of(context); // capturé avant l'await
    final ok = await showDialog<bool>(
      context: sheetContext,
      builder: (context) => AlertDialog(
        backgroundColor: Fp.card,
        title: const Text('Supprimer la playlist ?'),
        content: Text('« ${pl.name} » sera retirée (les morceaux restent sur le téléphone).'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Fp.accent2),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) {
      await engine.stop();
      appState.delete(pl);
      nav.pop(); // ferme la feuille de réglages
      nav.pop(); // retour à la bibliothèque
    }
  }
}
