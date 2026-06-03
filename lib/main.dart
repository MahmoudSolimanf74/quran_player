import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'viewmodels/music_player_viewmodel.dart';
import 'widgets/library_screen.dart';
import 'widgets/mini_player.dart';
import 'widgets/now_playing_screen.dart';
import 'widgets/player_controls.dart';
import 'widgets/playlists_screen.dart';

import 'features/downloader/services/download_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configure edge-to-edge mode and transparent system navigation bar
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    statusBarColor: Colors.transparent,
  ));

  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.ryanheise.audioservice.channel.audio',
    androidNotificationChannelName: 'تلاوة القرآن الكريم',
    androidNotificationOngoing: true,
  );
  runApp(const MusicPlayerApp());
}

class MusicPlayerApp extends StatelessWidget {
  const MusicPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => MusicPlayerViewModel()),
        ChangeNotifierProvider(create: (ctx) {
          final vm = Provider.of<MusicPlayerViewModel>(ctx, listen: false);
          final downloader = DownloadService();
          downloader.init(onLibraryRefresh: () {
            vm.refreshLibrary();
          });
          return downloader;
        }),
      ],
      child: Consumer<MusicPlayerViewModel>(
        builder: (context, vm, _) {
          return MaterialApp(
            title: 'مشغل القرآن الكريم',
            debugShowCheckedModeBanner: false,
            theme: getThemeData(vm.appThemeMode),
            home: const MusicPlayerHome(),
          );
        },
      ),
    );
  }
}

ThemeData getThemeData(AppThemeMode mode) {
  final TextTheme textTheme = GoogleFonts.cairoTextTheme();
  
  switch (mode) {
    case AppThemeMode.black:
      return ThemeData(
        brightness: Brightness.dark,
        primaryColor: const Color(0xFF8B5CF6),
        scaffoldBackgroundColor: const Color(0xFF070707),
        cardColor: const Color(0xFF151515),
        focusColor: const Color(0xFF8B5CF6),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F0F0F),
          foregroundColor: Colors.white,
          elevation: 0,
          titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        textTheme: textTheme.apply(
          bodyColor: Colors.white,
          displayColor: Colors.white,
        ),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF8B5CF6),
          secondary: Color(0xFF10B981),
          surface: Color(0xFF151515),
          background: Color(0xFF070707),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF8B5CF6),
            foregroundColor: Colors.white,
          ),
        ),
      );

    case AppThemeMode.white:
      return ThemeData(
        brightness: Brightness.light,
        primaryColor: const Color(0xFF8B5CF6),
        scaffoldBackgroundColor: const Color(0xFFF9F9F9),
        cardColor: const Color(0xFFFFFFFF),
        focusColor: const Color(0xFF8B5CF6),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF5F5F5),
          foregroundColor: Color(0xFF121212),
          elevation: 0,
          titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        textTheme: textTheme.apply(
          bodyColor: const Color(0xFF121212),
          displayColor: const Color(0xFF121212),
        ),
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF8B5CF6),
          secondary: Color(0xFF10B981),
          surface: Color(0xFFFFFFFF),
          background: Color(0xFFF9F9F9),
          onBackground: Color(0xFF121212),
          onSurface: Color(0xFF121212),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF8B5CF6),
            foregroundColor: Colors.white,
          ),
        ),
      );

    case AppThemeMode.grey:
      return ThemeData(
        brightness: Brightness.dark,
        primaryColor: const Color(0xFF10B981), // Emerald accent for grey theme
        scaffoldBackgroundColor: const Color(0xFF212121),
        cardColor: const Color(0xFF2D2D2D),
        focusColor: const Color(0xFF10B981),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF282828),
          foregroundColor: Colors.white,
          elevation: 0,
          titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        textTheme: textTheme.apply(
          bodyColor: Colors.white,
          displayColor: Colors.white,
        ),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10B981),
          secondary: Color(0xFF8B5CF6),
          surface: Color(0xFF2D2D2D),
          background: Color(0xFF212121),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
            foregroundColor: Colors.white,
          ),
        ),
      );

    case AppThemeMode.beige:
      return ThemeData(
        brightness: Brightness.light,
        primaryColor: const Color(0xFF8D6E63), // Cocoa accent
        scaffoldBackgroundColor: const Color(0xFFF5F2EB),
        cardColor: const Color(0xFFEFECE5),
        focusColor: const Color(0xFF8D6E63),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFEAE6DD),
          foregroundColor: Color(0xFF4E342E),
          elevation: 0,
          titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        textTheme: textTheme.apply(
          bodyColor: const Color(0xFF4E342E),
          displayColor: const Color(0xFF4E342E),
        ),
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF8D6E63),
          secondary: Color(0xFF8B5CF6),
          surface: Color(0xFFEFECE5),
          background: Color(0xFFF5F2EB),
          onBackground: Color(0xFF4E342E),
          onSurface: Color(0xFF4E342E),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF8D6E63),
            foregroundColor: Colors.white,
          ),
        ),
      );
  }
}

class MusicPlayerHome extends StatefulWidget {
  const MusicPlayerHome({super.key});

  @override
  State<MusicPlayerHome> createState() => _MusicPlayerHomeState();
}

class _MusicPlayerHomeState extends State<MusicPlayerHome> {
  int _currentTab = 0;

  @override
  Widget build(BuildContext context) {
    return Consumer<MusicPlayerViewModel>(
      builder: (context, vm, _) {
        final currentTrack = vm.currentTrack;
        final repeatMode = vm.loopMode == LoopMode.one
            ? RepeatMode.one
            : vm.loopMode == LoopMode.all
            ? RepeatMode.all
            : RepeatMode.off;

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: Stack(
            children: [
              // Screen Body (IndexedStack preserves states of both views)
              IndexedStack(
                index: _currentTab,
                children: [
                  LibraryScreen(
                    tracks: vm.libraryTracks,
                    currentTrack: currentTrack,
                    isPlaying: vm.isPlaying,
                    onTrackSelected: vm.playTrack,
                    onOpenNowPlaying: () => vm.showNowPlaying = true,
                    onPickFolder: vm.pickFolder,
                  ),
                  const PlaylistsScreen(),
                ],
              ),

              // Bottom Floating UI (Mini Player & Nav Bar combined to prevent overlap)
              if (!vm.showNowPlaying)
                Positioned(
                  key: const ValueKey('bottom_floating_ui'),
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (currentTrack != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0),
                            child: MiniPlayer(
                              track: currentTrack,
                              isPlaying: vm.isPlaying,
                              progress: vm.progress,
                              duration: vm.duration,
                              onTogglePlay: vm.togglePlayPause,
                              onNext: vm.next,
                              onTap: () => vm.showNowPlaying = true,
                            ),
                          ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          child: Container(
                            height: 64,
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: Colors.white.withOpacity(0.08)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildNavItem(0, Icons.library_music, 'المكتبة'),
                                _buildNavItem(1, Icons.playlist_play, 'قوائمي'),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),

              // Dim Overlay
              IgnorePointer(
                ignoring: !(vm.showNowPlaying && currentTrack != null),
                child: AnimatedOpacity(
                  opacity: (vm.showNowPlaying && currentTrack != null) ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 300),
                  child: GestureDetector(
                    onTap: () => vm.showNowPlaying = false,
                    child: Container(
                      color: Colors.black.withOpacity(0.65),
                    ),
                  ),
                ),
              ),

              // Now Playing Panel
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                transitionBuilder: (child, animation) {
                  final offset = Tween<Offset>(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
                  return SlideTransition(position: offset, child: child);
                },
                child: vm.showNowPlaying && currentTrack != null
                    ? Align(
                        key: const ValueKey('nowplaying'),
                        alignment: Alignment.bottomCenter,
                        child: SizedBox(
                          height: MediaQuery.of(context).size.height,
                          child: NowPlayingScreen(
                            track: currentTrack,
                            progress: vm.progress,
                            duration: vm.duration,
                            isPlaying: vm.isPlaying,
                            onClose: () => vm.showNowPlaying = false,
                            onTogglePlay: vm.togglePlayPause,
                            onNext: vm.next,
                            onPrev: vm.prev,
                            repeatMode: repeatMode,
                            toggleRepeat: vm.toggleRepeat,
                            isShuffled: vm.isShuffled,
                            toggleShuffle: vm.toggleShuffle,
                            onSeek: vm.seek,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentTab == index;
    final theme = Theme.of(context);
    final color = isSelected ? theme.primaryColor : Colors.grey;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            setState(() {
              _currentTab = index;
            });
          },
          borderRadius: BorderRadius.circular(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
