import 'package:flutter/material.dart';

import '../data/songs.dart';
import 'follow_practice_page.dart';

class SongLibraryPage extends StatelessWidget {
  const SongLibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    // 按难度分组
    final Map<int, List<Song>> grouped = {};
    for (final song in kSongs) {
      grouped.putIfAbsent(song.difficulty, () => []).add(song);
    }
    final levels = grouped.keys.toList()..sort();
    return Scaffold(
      appBar: AppBar(
        title: const Text('跟弹练习 · 曲库'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          for (final level in levels) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8, top: 8),
              child: Text(
                '${'★' * level}${'☆' * (3 - level)}  ${['入门', '进阶', '挑战'][level - 1]}',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            for (final song in grouped[level]!)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(song.title,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      '${song.key} · ${song.timeSig} · ${song.noteCount} 个音符'),
                  trailing: const Icon(Icons.play_circle_fill, size: 36),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              FollowPracticePage(song: song)),
                    );
                  },
                ),
              ),
          ],
          const SizedBox(height: 20),
          Center(
            child: Text(
              '练习时手机放在钢琴附近，用麦克风识别你弹的音',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.black45),
            ),
          ),
        ],
      ),
    );
  }
}
