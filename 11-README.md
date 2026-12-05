# Quran Player · مكتبة القارئ

A recitation library for the Quran. Browse and search recitations, keep your own playlists, download for offline listening, and keep playing in the background.

<p align="center">
  <img src="screenshot-04.jpg" width="230" alt="Library in dark theme" />
  <img src="screenshot-02.jpg" width="230" alt="Library in light theme with item menu" />
  <img src="screenshot-01.jpg" width="230" alt="Playlist" />
</p>

## Features

- Library of recitations with search by surah or reciter
- Playlists: add any recitation to your own lists
- Mini player on every screen, with background playback and a media notification
- Download recitations and pick the folder they are stored in
- Import audio files from device storage
- Item menu: add to playlist, rename the file, delete it from the device and the app
- Light and dark themes
- Local SQLite database for the library

## Built with

| Area | Choice |
| :--- | :--- |
| Audio | `just_audio`, `just_audio_background` |
| Metadata | `flutter_media_metadata` |
| Storage | `sqflite`, `path_provider` |
| Files | `file_picker`, `permission_handler` |
| State | `provider` |
| Sources | `youtube_explode_dart` for audio taken from YouTube links |
| UI | `google_fonts`, `shared_preferences` for the theme choice |

## Project layout

```
lib/
├── features/      # downloader and player features
├── models/
├── viewmodels/    # MVVM layer
├── widgets/
└── main.dart
```

## Run it

```bash
git clone https://github.com/MahmoudSolimanf74/quran_player.git
cd quran_player
flutter pub get
flutter run
```

Release APKs are built for Android; the first build is `app-release_0.1.apk`.

## Screenshots

| Downloads and folder | Empty library | Light theme |
| :---: | :---: | :---: |
| <img src="screenshot-05.jpg" width="200" /> | <img src="screenshot-06.jpg" width="200" /> | <img src="screenshot-03.jpg" width="200" /> |

## Contact

Mahmoud Soliman · MahmoudSolimanf74@gmail.com
