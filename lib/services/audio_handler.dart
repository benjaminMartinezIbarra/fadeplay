import 'package:audio_service/audio_service.dart';
import 'player_engine.dart';

/// Pont entre le moteur FadePlay (2 decks) et audio_service :
/// expose la lecture au système (notification, écran verrouillé, casque)
/// et maintient le service de premier plan pour jouer en arrière-plan.
class FadeAudioHandler extends BaseAudioHandler {
  final PlayerEngine engine;

  FadeAudioHandler(this.engine) {
    engine.addListener(_sync);
    _sync();
  }

  void _sync() {
    final song = engine.currentSong;
    final hasSong = song != null;

    if (hasSong) {
      final dur = engine.duration == Duration.zero ? null : engine.duration;
      final current = mediaItem.value;
      if (current?.id != song.uri || current?.duration != dur) {
        mediaItem.add(MediaItem(
          id: song.uri,
          title: song.title,
          artist: song.artist.isEmpty ? null : song.artist,
          duration: dur,
        ));
      }
    }

    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        if (engine.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: const [0, 1, 2],
      processingState:
          hasSong ? AudioProcessingState.ready : AudioProcessingState.idle,
      playing: engine.playing,
      updatePosition: engine.position,
    ));
  }

  @override
  Future<void> play() => engine.play();

  @override
  Future<void> pause() => engine.pause();

  @override
  Future<void> skipToNext() => engine.next();

  @override
  Future<void> skipToPrevious() => engine.previous();

  @override
  Future<void> seek(Duration position) => engine.seekTo(position);

  @override
  Future<void> stop() async {
    await engine.stop();
    await super.stop();
  }
}
