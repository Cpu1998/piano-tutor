/// 采样池管理：按需加载 C2–B5 范围采样（AudioPool，低延迟）。
/// 播放接口：playMidi(int midi)。
library;

import 'package:audioplayers/audioplayers.dart';

import '../theory/music_theory.dart';

class PianoSynth {
  /// 加载范围下限（C2=36）
  static const int loadMin = 36;

  /// 加载范围上限（B5=83）
  static const int loadMax = 83;

  final Map<int, AudioPool> _pools = {};
  bool _enabled = true;

  bool get enabled => _enabled;

  /// 弹对提示音开关由调用方控制；这里仅提供总开关（资源不可用时降级）
  set enabled(bool v) => _enabled = v;

  Future<AudioPool?> _poolFor(int midi) async {
    if (midi < loadMin || midi > loadMax) return null;
    final AudioPool? cached = _pools[midi];
    if (cached != null) return cached;
    try {
      final pool = await AudioPool.create(
        source: AssetSource(midiToSampleAsset(midi)),
        maxPlayers: 1,
        playerMode: PlayerMode.lowLatency,
      );
      _pools[midi] = pool;
      return pool;
    } catch (_) {
      return null;
    }
  }

  /// 预加载常用音（C4-B5 白键等），加速首次点击。
  Future<void> preloadRange(int from, int to) async {
    final List<Future<void>> jobs = [];
    for (int m = from; m <= to; m++) {
      jobs.add(_poolFor(m).then((_) {}));
    }
    await Future.wait(jobs);
  }

  Future<void> playMidi(int midi) async {
    if (!_enabled) return;
    final pool = await _poolFor(midi);
    if (pool == null) return;
    try {
      await pool.start();
    } catch (_) {
      // 播放失败静默降级
    }
  }

  Future<void> dispose() async {
    for (final pool in _pools.values) {
      try {
        await pool.dispose();
      } catch (_) {}
    }
    _pools.clear();
  }
}
