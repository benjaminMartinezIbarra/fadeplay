# FadePlay 🎧 (Android natif — Flutter)

Lecteur musical qui change de morceau à un instant **aléatoire** dans une **fenêtre de temps configurable**, avec **fondu croisé**. Bibliothèque de **playlists permanentes**, chacune avec **sa propre config** (fenêtre min/max, durée du fondu, aléatoire, volume).

> Version native (Flutter) de FadePlay. Contrairement à la PWA, **les morceaux ne sont pas copiés** : l'app lit la bibliothèque musicale du téléphone (MediaStore) et joue chaque morceau **à son emplacement d'origine** via son content URI. Une playlist ne stocke qu'une **référence** (id + URI + titre), donc **zéro duplication** de fichiers.

## Architecture

| Fichier | Rôle |
|---|---|
| `lib/models/` | `Playlist` + `PlaylistConfig` + `SongRef` (référence MediaStore, pas de copie) |
| `lib/services/storage.dart` | Persistance des playlists (shared_preferences, JSON) |
| `lib/services/audio_library.dart` | Accès MediaStore (`on_audio_query`) + permissions |
| `lib/services/player_engine.dart` | Moteur 2 decks `just_audio` + fondu croisé + fenêtre aléatoire |
| `lib/screens/` | Bibliothèque · Lecteur · Sélecteur de morceaux |

Stockage : seules les **références** (URIs MediaStore) et la config vont dans `shared_preferences`. Aucun octet audio n'est dupliqué.

## Prérequis (déjà installés sur ce PC, sur le disque D:)

- Flutter SDK → `D:\dev\flutter`
- Android SDK → `D:\dev\android-sdk` (platform 36, build-tools 36, platform-tools)
- JDK 17 (Microsoft) sur C:
- Caches redirigés sur D: : `PUB_CACHE`, `GRADLE_USER_HOME`, `ANDROID_HOME`

## Lancer sur le téléphone (USB)

1. Sur le téléphone : **Options développeur → Débogage USB** activé, branche en USB, accepte l'autorisation.
2. Vérifier qu'il est détecté :
   ```
   D:\dev\flutter\bin\flutter devices
   ```
3. Lancer en mode dev (hot reload) :
   ```
   cd /d D:\dev\fadeplay_native
   D:\dev\flutter\bin\flutter run
   ```
4. Au 1er ajout de morceaux, Android demande la permission d'accès à la musique → **Autoriser**.

## Produire un APK installable

```
D:\dev\flutter\bin\flutter build apk --release
```
APK généré dans `build\app\outputs\flutter-apk\app-release.apk` — à copier/installer sur le téléphone.

## Plus tard (idée DJ)

Enchaînements malins (BPM/énergie/points de mix, transition sur un temps fort). La logique est isolée dans `PlayerEngine._transition()`.
