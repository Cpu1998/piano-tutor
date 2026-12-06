/// 跟弹判定引擎：纯逻辑类，喂事件序列，验证前进/错误/结束。
library;

import '../data/songs.dart';

class EngineConfig {
  /// 允许任意八度（默认关 = 严格同八度）
  final bool allowAnyOctave;

  const EngineConfig({this.allowAnyOctave = false});
}

/// 引擎对外的事件结果
class EngineFeedback {
  /// 弹对并前进
  final bool advanced;

  /// 弹错（本次输入不匹配期望音）
  final bool wrong;

  /// 曲目完成
  final bool completed;

  /// 跳到 noteIndex
  final int noteIndex;

  const EngineFeedback({
    required this.advanced,
    required this.wrong,
    required this.completed,
    required this.noteIndex,
  });
}

/// 成绩快照
class PracticeResult {
  final int totalNotes;
  final int firstTryCorrect; // 首次弹对数量
  final int wrongAttempts; // 总错误次数
  final int durationMs;

  const PracticeResult({
    required this.totalNotes,
    required this.firstTryCorrect,
    required this.wrongAttempts,
    required this.durationMs,
  });

  /// 正确率 = 首次弹对 / 总音符
  double get accuracy => totalNotes == 0 ? 0 : firstTryCorrect / totalNotes;

  int get stars {
    if (accuracy >= 0.9) return 3;
    if (accuracy >= 0.7) return 2;
    return 1; // 完成
  }
}

class PracticeEngine {
  final Song song;
  final EngineConfig config;

  int noteIndex = 0;
  int wrongAttempts = 0;
  int firstTryCorrect = 0;
  bool completed = false;
  int? _startTimeMs;
  int? _endTimeMs;

  PracticeEngine(this.song, {this.config = const EngineConfig()});

  List<SongNote> get notes => song.allNotes;

  int get noteCount => notes.length;

  SongNote? get expectedNote =>
      completed || noteIndex >= noteCount ? null : notes[noteIndex];

  bool _firstAttempt = true;

  /// 用户弹了一个音（onset 事件）
  EngineFeedback onNotePlayed(int midi) {
    if (completed) {
      return const EngineFeedback(advanced: false, wrong: false, completed: true, noteIndex: 0);
    }
    final SongNote expected = notes[noteIndex];
    final bool match = config.allowAnyOctave
        ? (midi % 12) == (expected.midi % 12)
        : midi == expected.midi; // 等音（C#=Db）MIDI 相同自动成立

    if (!match) {
      wrongAttempts++;
      _firstAttempt = false;
      return EngineFeedback(advanced: false, wrong: true, completed: false, noteIndex: noteIndex);
    }

    if (_firstAttempt) firstTryCorrect++;
    _firstAttempt = true;
    _startTimeMs ??= DateTime.now().millisecondsSinceEpoch;
    noteIndex++;
    if (noteIndex >= noteCount) {
      completed = true;
      _endTimeMs = DateTime.now().millisecondsSinceEpoch;
      return EngineFeedback(advanced: true, wrong: false, completed: true, noteIndex: noteIndex);
    }
    return EngineFeedback(advanced: true, wrong: false, completed: false, noteIndex: noteIndex);
  }

  void start() {
    _startTimeMs = DateTime.now().millisecondsSinceEpoch;
  }

  PracticeResult finish() {
    _endTimeMs ??= DateTime.now().millisecondsSinceEpoch;
    return PracticeResult(
      totalNotes: noteCount,
      firstTryCorrect: firstTryCorrect,
      wrongAttempts: wrongAttempts,
      durationMs: _endTimeMs! - (_startTimeMs ?? _endTimeMs!),
    );
  }

  void reset() {
    noteIndex = 0;
    wrongAttempts = 0;
    firstTryCorrect = 0;
    completed = false;
    _firstAttempt = true;
    _startTimeMs = null;
    _endTimeMs = null;
  }
}
