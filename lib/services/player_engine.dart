import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';
import '../models/playlist.dart';
import '../models/song_ref.dart';

/// Moteur de lecture : deux "decks" just_audio qu'on fait se croiser en fondu.
/// Change de morceau à un instant aléatoire dans la fenêtre [minMs, maxMs].
class PlayerEngine extends ChangeNotifier {
  // handleInterruptions: false -> on gère le focus audio nous-mêmes, au centre,
  // pour que FadePlay ne reprenne PAS tout seul dès qu'il récupère le focus.
  final List<AudioPlayer> _players = [
    AudioPlayer(handleInterruptions: false),
    AudioPlayer(handleInterruptions: false),
  ];
  final List<Timer?> _rampTimers = [null, null];
  final Random _rand = Random();

  Playlist? playlist;
  int _active = 0;
  List<int> _order = [];
  int _orderPos = -1;
  bool playing = false;
  bool _crossfading = false;
  int _consecutiveFailures = 0; // garde-fou anti-boucle si tous les fichiers échouent
  Timer? _windowTimer;
  DateTime? _nextAt;

  SongRef? currentSong;
  SongRef? nextSong;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;

  PlayerEngine() {
    for (var i = 0; i < 2; i++) {
      final p = _players[i];
      p.positionStream.listen((pos) {
        if (i == _active) {
          position = pos;
          notifyListeners();
        }
      });
      p.durationStream.listen((d) {
        if (i == _active && d != null) {
          duration = d;
          notifyListeners();
        }
      });
      p.processingStateStream.listen((s) {
        if (i == _active && s == ProcessingState.completed && playing) {
          _transition();
        }
      });
    }
    _setupAudioFocus();
  }

  /// Gestion centralisée du focus audio : quand une autre appli prend le son
  /// (ou qu'on débranche le casque), on met en pause — et on NE reprend PAS
  /// automatiquement. C'est l'utilisateur qui décide de relancer.
  Future<void> _setupAudioFocus() async {
    // La session est déjà configurée par audio_service : on se contente
    // d'écouter les interruptions pour ne pas perturber son réglage.
    final session = await AudioSession.instance;
    session.interruptionEventStream.listen((event) {
      if (!event.begin) return; // on ignore la fin : pas de reprise auto
      switch (event.type) {
        case AudioInterruptionType.pause:
        case AudioInterruptionType.unknown:
          if (playing) pause();
          break;
        case AudioInterruptionType.duck:
          // interruption transitoire (ex. voix GPS) : on ne fait rien
          break;
      }
    });
    session.becomingNoisyEventStream.listen((_) {
      if (playing) pause(); // casque/Bluetooth débranché -> pause
    });
  }

  PlaylistConfig get config => playlist!.config;
  bool get crossfading => _crossfading;

  /// Fondu effectif : 0 en mode lecteur simple (coupe nette).
  double get _fadeSec => config.simpleMode ? 0.0 : config.fadeSec;

  Duration? get timeToNext {
    if (_nextAt == null) return null;
    final d = _nextAt!.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  Future<void> open(Playlist pl) async {
    await stop();
    playlist = pl;
    _buildOrder();
    _orderPos = -1;
    currentSong = null;
    nextSong = _peekNext();
    position = Duration.zero;
    duration = Duration.zero;
    notifyListeners();
  }

  void _buildOrder() {
    _order = List<int>.generate(playlist!.songs.length, (i) => i);
    if (config.shuffle) _order.shuffle(_rand);
  }

  int _nextIndex() {
    if (_order.isEmpty) return -1;
    var pos = _orderPos + 1;
    if (pos >= _order.length) {
      _buildOrder();
      pos = 0;
    }
    _orderPos = pos;
    return _order[pos];
  }

  SongRef? _peekNext() {
    if (_order.length <= 1) return null;
    final p = (_orderPos + 1) % _order.length;
    return playlist!.songs[_order[p]];
  }

  int _pickWindowMs() {
    final span = max(1, config.maxMs - config.minMs + 1);
    return config.minMs + _rand.nextInt(span);
  }

  /// Arme le minuteur de fenêtre pour `ms` (sauf en mode simple).
  void _armWindow(int ms) {
    _windowTimer?.cancel();
    if (config.simpleMode) {
      _nextAt = null;
      return;
    }
    _nextAt = DateTime.now().add(Duration(milliseconds: ms));
    _windowTimer = Timer(Duration(milliseconds: ms), _transition);
  }

  void _scheduleWindow() => _armWindow(_pickWindowMs());

  /// En mode "démarrage aléatoire" (fenêtre uniquement) : positionne la lecture
  /// à un endroit au hasard du morceau, en gardant assez de marge pour la fenêtre.
  /// Renvoie la position de départ choisie (ms), 0 si on démarre au début.
  Future<int> _applyRandomStart(
      AudioPlayer player, Duration? dur, int windowMs) async {
    if (!config.randomStart || config.simpleMode || dur == null) return 0;
    final fadeMs = (config.fadeSec * 1000).round();
    final needed = windowMs + fadeMs + 1000; // marge pour couvrir la fenêtre
    final maxStart = dur.inMilliseconds - needed;
    if (maxStart <= 1000) return 0; // morceau trop court -> on garde le début
    final start = _rand.nextInt(maxStart);
    try {
      await player.seek(Duration(milliseconds: start));
      return start;
    } catch (_) {
      return 0; // source non seekable
    }
  }

  /// Fenêtre effective : si le reste à jouer est plus court que la fenêtre,
  /// on déclenche la transition `fondu` avant la fin pour un vrai chevauchement
  /// (au lieu d'attendre la fin sèche du morceau).
  int _effectiveWindow(int windowMs, Duration? dur, int startMs) {
    if (dur == null) return windowMs;
    final fadeMs = (config.fadeSec * 1000).round();
    final remainingBeforeEnd = dur.inMilliseconds - startMs - fadeMs;
    var ms = windowMs;
    if (remainingBeforeEnd < ms) ms = remainingBeforeEnd;
    if (ms < 1000) ms = 1000; // morceau très court : on laisse jouer ~1 s
    return ms;
  }

  /// Recalcule la fenêtre après un changement de réglages en cours de lecture.
  void refreshWindow() {
    if (!playing) return;
    if (config.simpleMode) {
      _windowTimer?.cancel();
      _nextAt = null;
    } else {
      _scheduleWindow();
    }
    notifyListeners();
  }

  Future<void> _startTrack(int idx, int deck, {bool fadeIn = false}) async {
    if (idx < 0) return;
    final song = playlist!.songs[idx];
    currentSong = song;
    final player = _players[deck];
    Duration? dur;
    try {
      dur = await player.setAudioSource(AudioSource.uri(Uri.parse(song.uri)));
      _consecutiveFailures = 0;
    } catch (_) {
      // morceau introuvable (déplacé/supprimé) -> on saute au suivant,
      // sauf si tous les morceaux échouent (garde-fou anti-boucle).
      if (++_consecutiveFailures >= playlist!.songs.length) {
        pause();
        return;
      }
      _transition();
      return;
    }
    final ms = config.simpleMode ? 0 : _pickWindowMs();
    final startMs = await _applyRandomStart(player, dur, ms);
    final armMs = config.simpleMode ? 0 : _effectiveWindow(ms, dur, startMs);
    // IMPORTANT : ne PAS attendre play() — chez just_audio, le Future de play()
    // ne se résout qu'à la FIN du morceau. L'attendre bloquait la programmation
    // de la transition automatique (bug : il fallait cliquer "suivant" à la main).
    final fade = _fadeSec;
    if (fadeIn && fade > 0.05) {
      await player.setVolume(0);
      unawaited(player.play());
      _ramp(deck, 0, config.volume, fade);
    } else {
      await player.setVolume(config.volume);
      unawaited(player.play());
    }
    // Fixe la durée/position tout de suite (le flux de durée ne se redéclenche
    // pas après coup) pour que l'affichage reflète le bon morceau.
    duration = dur ?? Duration.zero;
    position = Duration(milliseconds: startMs);
    nextSong = _peekNext();
    _armWindow(armMs);
    notifyListeners();
  }

  Future<void> _transition() async {
    if (!playing || playlist == null || _crossfading) return;
    if (playlist!.songs.isEmpty) {
      pause(); // playlist vidée : on arrête au lieu de tourner dans le vide
      return;
    }
    if (playlist!.songs.length == 1) {
      // un seul morceau : on le rejoue (avec une nouvelle position si aléatoire).
      await _startTrack(0, _active, fadeIn: true);
      return;
    }
    _crossfading = true;
    final from = _active;
    final to = 1 - _active;
    final idx = _nextIndex();
    final song = playlist!.songs[idx];
    currentSong = song;
    final toP = _players[to];
    final fromP = _players[from];
    Duration? dur;
    try {
      dur = await toP.setAudioSource(AudioSource.uri(Uri.parse(song.uri)));
      _consecutiveFailures = 0;
    } catch (_) {
      _crossfading = false;
      if (++_consecutiveFailures >= playlist!.songs.length) {
        pause();
        return;
      }
      _transition();
      return;
    }
    final ms = config.simpleMode ? 0 : _pickWindowMs();
    final startMs = await _applyRandomStart(toP, dur, ms);
    final armMs = config.simpleMode ? 0 : _effectiveWindow(ms, dur, startMs);
    final fade = _fadeSec;
    if (fade > 0.05) {
      await toP.setVolume(0);
      unawaited(toP.play());
      _ramp(to, 0, config.volume, fade);
      _ramp(from, fromP.volume, 0, fade, onDone: () => fromP.pause());
    } else {
      // Mode simple : coupe nette, pas de fondu.
      await toP.setVolume(config.volume);
      unawaited(toP.play());
      fromP.pause();
    }
    _active = to;
    // Fixe la durée/position du nouveau morceau (le flux ne se redéclenche pas).
    duration = dur ?? Duration.zero;
    position = Duration(milliseconds: startMs);
    nextSong = _peekNext();
    notifyListeners();
    final holdMs = ((fade > 0.05 ? fade : 0.1) * 1000).round();
    Timer(Duration(milliseconds: holdMs), () {
      _crossfading = false;
      if (playing) _armWindow(armMs);
    });
  }

  /// Rampe linéaire de volume sur un deck (just_audio n'a pas de fondu natif).
  void _ramp(int deck, double from, double to, double secs,
      {VoidCallback? onDone}) {
    _rampTimers[deck]?.cancel();
    final steps = (secs * 20).round().clamp(1, 2000); // pas de 50 ms
    var i = 0;
    _rampTimers[deck] = Timer.periodic(const Duration(milliseconds: 50), (t) {
      i++;
      final v = (from + (to - from) * i / steps).clamp(0.0, 1.0);
      _players[deck].setVolume(v);
      if (i >= steps) {
        t.cancel();
        _rampTimers[deck] = null;
        onDone?.call();
      }
    });
  }

  Future<void> play() async {
    if (playlist == null || playlist!.songs.isEmpty) return;
    playing = true;
    if (currentSong == null) {
      await _startTrack(_nextIndex(), _active, fadeIn: true);
    } else {
      unawaited(_players[_active].play());
      _scheduleWindow();
    }
    notifyListeners();
  }

  Future<void> pause() async {
    playing = false;
    _windowTimer?.cancel();
    for (final p in _players) {
      await p.pause();
    }
    notifyListeners();
  }

  Future<void> toggle() => playing ? pause() : play();

  Future<void> next() async {
    if (playlist == null || playlist!.songs.isEmpty) return;
    if (!playing) return play();
    _crossfading = false;
    await _transition();
  }

  Future<void> previous() async {
    if (playlist == null) return;
    _orderPos = max(-1, _orderPos - 2);
    _crossfading = false;
    if (!playing) return play();
    await _transition();
  }

  /// Lecture immédiate d'un morceau précis (tap dans la liste).
  Future<void> playSongAt(int songIndex) async {
    playing = true;
    _windowTimer?.cancel();
    _crossfading = false;
    final pos = _order.indexOf(songIndex);
    _orderPos = pos;
    for (var i = 0; i < 2; i++) {
      if (i != _active) await _players[i].pause();
    }
    await _startTrack(songIndex, _active, fadeIn: true);
    notifyListeners();
  }

  void setVolume(double v) {
    if (playing && !_crossfading) _players[_active].setVolume(v);
  }

  /// Déplacement dans le morceau courant (depuis la notif / écran verrouillé).
  Future<void> seekTo(Duration p) async {
    try {
      await _players[_active].seek(p);
    } catch (_) {}
  }

  /// À appeler après un changement de config (shuffle) pour reconstruire l'ordre.
  void onConfigChanged() {
    if (playlist == null) return;
    // Playlist vidée en cours de route : on arrête proprement.
    if (playlist!.songs.isEmpty) {
      stop();
      notifyListeners();
      return;
    }
    _buildOrder();
    _orderPos = currentSong == null
        ? -1
        : _order.indexOf(playlist!.songs.indexOf(currentSong!));
    nextSong = _peekNext();
    notifyListeners();
  }

  Future<void> stop() async {
    playing = false;
    _windowTimer?.cancel();
    for (final t in _rampTimers) {
      t?.cancel();
    }
    for (final p in _players) {
      try {
        await p.stop();
      } catch (_) {}
    }
    _active = 0;
    _crossfading = false;
    currentSong = null;
    nextSong = null;
    position = Duration.zero;
    duration = Duration.zero;
  }

  @override
  void dispose() {
    _windowTimer?.cancel();
    for (final t in _rampTimers) {
      t?.cancel();
    }
    for (final p in _players) {
      p.dispose();
    }
    super.dispose();
  }
}
