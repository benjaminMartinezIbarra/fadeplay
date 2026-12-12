import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'theme.dart';
import 'state.dart';
import 'services/audio_handler.dart';
import 'screens/library_screen.dart';

late final FadeAudioHandler audioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Service de lecture en arrière-plan + contrôles notification / écran verrouillé.
  audioHandler = await AudioService.init(
    builder: () => FadeAudioHandler(engine),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.fadeplay.fadeplay.audio',
      androidNotificationChannelName: 'FadePlay',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
  await appState.load();
  runApp(const FadePlayApp());
}

class FadePlayApp extends StatelessWidget {
  const FadePlayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FadePlay',
      debugShowCheckedModeBanner: false,
      theme: Fp.theme(),
      home: const LibraryScreen(),
    );
  }
}
