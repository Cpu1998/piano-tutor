import 'package:flutter/material.dart';

import 'pages/ear_training_page.dart';
import 'pages/free_play_page.dart';
import 'pages/home_page.dart';
import 'pages/lesson_page.dart';
import 'pages/sightread_page.dart';
import 'pages/song_library_page.dart';
import 'pages/stats_page.dart';

void main() {
  runApp(const PianoTutorApp());
}

class PianoTutorApp extends StatelessWidget {
  const PianoTutorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '钢琴启蒙',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3F51B5)),
        fontFamily: 'sans-serif',
      ),
      home: const HomePage(),
      routes: {
        '/lessons': (context) => const LessonPage(),
        '/sightread': (context) => const SightreadPage(),
        '/songs': (context) => const SongLibraryPage(),
        '/freeplay': (context) => const FreePlayPage(),
        '/eartraining': (context) => const EarTrainingPage(),
        '/stats': (context) => const StatsPage(),
      },
    );
  }
}
