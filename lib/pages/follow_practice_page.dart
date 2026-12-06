import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../audio/mic_service.dart';
import '../audio/onset_detector.dart';
import '../audio/piano_synth.dart';
import '../audio/pitch_detector.dart';
import '../data/songs.dart';
import '../engine/practice_engine.dart';
import '../render/keyboard_painter.dart';
import '../render/staff_painter.dart';
import '../state/stats_store.dart';
import '../theory/music_theory.dart';
import '../widgets/keyboard_view.dart';
import '../widgets/staff_view.dart';

enum _Phase { intro, calibrating, countdown, playing, paused, done }

class FollowPracticePage extends StatefulWidget {
  final Song song;

  const FollowPracticePage({super.key, required this.song});

  @override
  State<FollowPracticePage> createState() => _FollowPracticePageState();
}

class _FollowPracticePageState extends State<FollowPracticePage> {
  late PracticeEngine _engine;
  _Phase _phase = _Phase.intro;

  final MicService _mic = MicService();
  late final YinPitchDetector _yin;
  late final OnsetDetector _onset;

  /// 触屏模式（无麦克风降级）
  bool _touchMode = false;
  bool _micFailed = false;

  /// 校准能量采样
  final List<double> _calibSamples = [];
  double _calibProgress = 0;

  /// 弹对提示音（默认关：避免麦克风自反馈）
  bool _soundOnCorrect = false;
  bool _allowAnyOctave = false;

  /// 反馈闪烁：midi → 颜色种类
  Map<int, Set<KeyHighlight>> _keyHighlights = {};

  Timer? _countdownTimer;
  int _countdown = 3;
  Timer? _tickTimer;
  int _elapsedSeconds = 0;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _engine = PracticeEngine(widget.song);
    _yin = YinPitchDetector(sampleRate: 44100, frameSize: 2048);
    _onset = OnsetDetector(energyThreshold: 0.02);
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _tickTimer?.cancel();
    _scrollController.dispose();
    _mic.dispose();
    super.dispose();
  }

  int get _expectedMidi {
    if (_engine.completed) return -1;
    return _engine.expectedNote?.midi ?? -1;
  }

  /// 曲目音域（键盘显示范围扩展到完整八度边界）
  int get _kbMin {
    int min = 127;
    for (final n in widget.song.allNotes) {
      min = min < n.midi ? min : n.midi;
    }
    return (min ~/ 12) * 12; // 往下取 C
  }

  int get _kbMax {
    int max = 0;
    for (final n in widget.song.allNotes) {
      max = max > n.midi ? max : n.midi;
    }
    return (max ~/ 12) * 12 + 11; // 往上取 B
  }

  // ————————————— 流程控制 —————————————

  Future<void> _startCalibration() async {
    _calibSamples.clear();
    setState(() {
      _phase = _Phase.calibrating;
      _calibProgress = 0;
    });
    // 加载已保存的阈值先恢复 onset
    final saved = await StatsStore().loadMicThreshold();
    _onset.energyThreshold = saved;
    final ok = await _mic.start((Int16List frame) {
      if (_phase != _Phase.calibrating) return;
      final double rms = frameRms(frame);
      _calibSamples.add(rms);
      if (mounted) {
        setState(() => _calibProgress = _calibSamples.length / 44); // ~2 秒
      }
    });
    if (!ok) {
      setState(() {
        _micFailed = true;
        _phase = _Phase.intro;
      });
      return;
    }
    // 2 秒后完成
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted || _phase != _Phase.calibrating) return;
      _mic.stop();
      if (_calibSamples.isNotEmpty) {
        double sum = 0;
        for (final s in _calibSamples) {
          sum += s;
        }
        final avg = sum / _calibSamples.length;
        final threshold = (avg * 3).clamp(0.006, 0.15);
        _onset.energyThreshold = threshold;
        StatsStore().saveMicThreshold(threshold);
      }
      _beginCountdown();
    });
  }

  void _beginCountdown() {
    setState(() {
      _phase = _Phase.countdown;
      _countdown = 3;
    });
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _countdown--);
      if (_countdown <= 0) {
        t.cancel();
        _startPlaying();
      }
    });
  }

  Future<void> _startPlaying() async {
    _engine = PracticeEngine(widget.song,
        config: EngineConfig(allowAnyOctave: _allowAnyOctave));
    _engine.reset();
    _engine.start();
    setState(() {
      _phase = _Phase.playing;
      _elapsedSeconds = 0;
    });
    if (_touchMode) return; // 触屏模式不监听麦克风
    final ok = await _mic.start(_onMicFrame);
    if (!ok) {
      setState(() {
        _micFailed = true;
        _touchMode = true; // 降级
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('麦克风不可用，已切换到触屏模式（点键盘答题）')));
      }
    }
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted && _phase == _Phase.playing) {
        setState(() => _elapsedSeconds++);
      }
    });
    _autoScrollToExpected();
  }

  void _onMicFrame(Int16List frame) {
    if (_phase != _Phase.playing) return;
    final PitchResult pitch = _yin.detect(frame);
    final OnsetEvent? event = _onset.process(frame, pitch);
    if (event != null) {
      _handlePlayedNote(event.midi, fromMic: true);
    }
  }

  void _handlePlayedNote(int midi, {bool fromMic = false}) {
    if (_phase != _Phase.playing) return;
    // 触屏模式：键盘点击即输入（顺带发声）
    if (!fromMic && _touchMode) {
      gPianoSynth.playMidi(midi);
    }
    final EngineFeedback fb = _engine.onNotePlayed(midi);
    if (fb.wrong) {
      setState(() {
        _flashKey(_expectedMidi, KeyHighlight.wrong);
      });
    } else if (fb.advanced) {
      setState(() {
        _flashKey(midi, KeyHighlight.correct);
        if (_soundOnCorrect) {
          gPianoSynth.playMidi(midi);
        }
      });
      _autoScrollToExpected();
      if (fb.completed) {
        _tickTimer?.cancel();
        _mic.stop();
        Future.delayed(const Duration(milliseconds: 600), _showResult);
      }
    }
  }

  void _flashKey(int midi, KeyHighlight kind) {
    if (midi < 0) return;
    _keyHighlights = {
      midi: {kind},
    };
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted) {
        setState(() {
          _keyHighlights = {};
          // 保留期望高亮
          if (!_engine.completed && _phase == _Phase.playing) {
            _keyHighlights = {
              _expectedMidi: {KeyHighlight.expected},
            };
          }
        });
      }
    });
  }

  void _autoScrollToExpected() {
    if (!mounted) return;
    final int target = _expectedMidi;
    if (target < 0) return;
    // 计算 viewport 宽度
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    final double vw = (box?.size.width ?? 360).toDouble();
    final keyboard = _KeyScrollHelper(minMidi: _kbMin, maxMidi: _kbMax);
    final double? x = keyboard.xOfMidi(target);
    if (x == null) return;
    final double contentW = keyboard.totalWidth;
    final double targetOffset = (x - vw / 2).clamp(0.0, contentW);
    _scrollController.animateTo(targetOffset,
        duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
  }

  void _showResult() {
    final PracticeResult result = _engine.finish();
    StatsStore().add(StatsRecord(
      date: DateTime.now(),
      mode: '跟弹练习',
      detail: widget.song.title,
      accuracy: result.accuracy,
      durationMs: result.durationMs,
    ));
    if (!mounted) return;
    setState(() => _phase = _Phase.done);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('演奏完成！'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('曲目：${widget.song.title}'),
            Text('正确率：${(result.accuracy * 100).toStringAsFixed(0)}%'
                '（首次弹对 ${result.firstTryCorrect}/${result.totalNotes}）'),
            Text('总错误：${result.wrongAttempts} 次'),
            Text('用时：${(result.durationMs / 1000).toStringAsFixed(1)} 秒'),
            const SizedBox(height: 8),
            Text('星级：${'★' * result.stars}${'☆' * (3 - result.stars)}',
                style: const TextStyle(fontSize: 22)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop(); // 返回曲库
            },
            child: const Text('返回曲库'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              setState(() => _phase = _Phase.intro);
            },
            child: const Text('再练一次'),
          ),
        ],
      ),
    );
  }

  // ————————————— UI —————————————

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase == _Phase.intro || _phase == _Phase.done,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_phase == _Phase.playing || _phase == _Phase.paused || _phase == _Phase.countdown) {
          final navigator = Navigator.of(context);
          final quit = await _confirmQuit();
          if (quit == true) navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.song.title),
          centerTitle: true,
          actions: [
            if (_phase == _Phase.playing)
              IconButton(
                icon: const Icon(Icons.pause_circle_outline),
                tooltip: '暂停',
                onPressed: _pause,
              ),
          ],
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    switch (_phase) {
      case _Phase.intro:
        return _buildIntro();
      case _Phase.calibrating:
        return _buildCalibrating();
      case _Phase.countdown:
        return _buildCountdown();
      case _Phase.playing:
      case _Phase.paused:
        return _buildPlaying();
      case _Phase.done:
        return _buildPlaying();
    }
  }

  Widget _buildIntro() {
    final song = widget.song;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(song.title,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('${song.key} · ${song.timeSig} · ${song.noteCount} 个音符 · '
                    '${'★' * song.difficulty}${'☆' * (3 - song.difficulty)}'),
                const SizedBox(height: 4),
                Text('音域 ${midiToNote(song.allNotes.map((n) => n.midi).reduce((a, b) => a < b ? a : b)).name}'
                    ' – ${midiToNote(song.allNotes.map((n) => n.midi).reduce((a, b) => a > b ? a : b)).name}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('允许任意八度'),
                  subtitle: const Text('关 = 严格同八度（默认）'),
                  value: _allowAnyOctave,
                  onChanged: (v) {
                    setState(() => _allowAnyOctave = v);
                  },
                ),
                SwitchListTile(
                  title: const Text('弹对提示音'),
                  subtitle: const Text('默认关：避免麦克风收到 App 播放音造成误判'),
                  value: _soundOnCorrect,
                  onChanged: (v) => setState(() => _soundOnCorrect = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          icon: const Icon(Icons.mic),
          label: const Text('校准麦克风并开始'),
          onPressed: _startCalibration,
        ),
        const SizedBox(height: 8),
        if (_micFailed)
          Card(
            color: Colors.red.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  const Text('麦克风不可用（未授权或无设备），跟弹模式已禁用。',
                      style: TextStyle(color: Colors.red)),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _touchMode = true;
                      });
                      _beginCountdown();
                    },
                    child: const Text('改用触屏模式（点键盘答题）'),
                  ),
                ],
              ),
            ),
          )
        else
          TextButton(
            onPressed: () {
              setState(() => _touchMode = true);
              _beginCountdown();
            },
            child: const Text('跳过校准（用默认灵敏度）/ 触屏模式'),
          ),
      ],
    );
  }

  Widget _buildCalibrating() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 20),
          Text('正在采集环境噪声（2 秒）',
              style: Theme.of(context).textTheme.titleMedium),
          Text('请保持安静，不要弹琴…',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 24),
          SizedBox(
            width: 240,
            child: LinearProgressIndicator(value: _calibProgress.clamp(0.0, 1.0)),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdown() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('准备…', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Text('$_countdown',
              style: const TextStyle(fontSize: 96, fontWeight: FontWeight.bold)),
          Text(_touchMode ? '触屏模式：点击键盘弹对前进' : '弹对当前高亮音符即可前进',
              style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  Widget _buildPlaying() {
    final theme = Theme.of(context);
    // 当前小节 + 下一小节
    final List<RenderNote> window = _currentWindowNotes();
    final Map<int, Set<KeyHighlight>> highlights = {
      ..._keyHighlights,
    };
    if (!_engine.completed && _expectedMidi >= 0) {
      highlights.putIfAbsent(_expectedMidi, () => {}).add(KeyHighlight.expected);
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('进度 ${_engine.noteIndex}/${_engine.noteCount}',
                  style: theme.textTheme.bodyMedium),
              Text('错误 ${_engine.wrongAttempts}',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: Colors.red.shade700)),
              Text('用时 ${_elapsedSeconds ~/ 60}:${(_elapsedSeconds % 60).toString().padLeft(2, '0')}',
                  style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: StaffView(
              notes: StaffView.spreadNotes(window, MediaQuery.of(context).size.width - 8,
                  startX: 70),
              timeSig: widget.song.timeSig,
              sharpCount: widget.song.key.contains('G') ? 1 : 0,
              height: 210,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                _engine.completed
                    ? '完成！'
                    : '当前音：${midiToNote(_expectedMidi, preferSharp: widget.song.preferSharp).chineseName}',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              if (_touchMode)
                Text('触屏模式', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: 6),
        KeyboardView(
          minMidi: _kbMin,
          maxMidi: _kbMax,
          height: 170,
          highlights: highlights,
          controller: _scrollController,
          onKeyPress: _touchMode ? (midi) => _handlePlayedNote(midi) : (midi) => gPianoSynth.playMidi(midi),
        ),
      ],
    );
  }

  /// 当前音符所在小节 + 下一小节的音符窗口
  List<RenderNote> _currentWindowNotes() {
    final song = widget.song;
    final int current = _engine.noteIndex;
    // 找当前音符所在小节
    int idx = 0;
    int measureIdx = song.measures.length - 1;
    for (int m = 0; m < song.measures.length; m++) {
      final int len = song.measures[m].length;
      if (current < idx + len) {
        measureIdx = m;
        break;
      }
      idx += len;
    }
    final List<RenderNote> out = [];
    void addMeasure(int m) {
      if (m < 0 || m >= song.measures.length) return;
      for (final n in song.measures[m]) {
        out.add(RenderNote(
          n.midi,
          state: NoteState.pending,
          preferSharp: song.preferSharp,
          beats: n.beats,
          lyric: n.lyric,
        ));
      }
    }

    addMeasure(measureIdx);
    if (measureIdx + 1 < song.measures.length) {
      addMeasure(measureIdx + 1);
    }
    // 标记状态
    final int startIdx = song.measures
        .take(measureIdx)
        .fold<int>(0, (sum, m) => sum + m.length);
    for (int i = 0; i < out.length; i++) {
      final int global = startIdx + i;
      if (global < current) {
        out[i] = RenderNote(out[i].midi,
            state: NoteState.done,
            preferSharp: out[i].preferSharp,
            beats: out[i].beats,
            lyric: out[i].lyric);
      } else if (global == current) {
        out[i] = RenderNote(out[i].midi,
            state: NoteState.current,
            preferSharp: out[i].preferSharp,
            beats: out[i].beats,
            lyric: out[i].lyric);
      }
    }
    return out;
  }

  void _pause() {
    setState(() => _phase = _Phase.paused);
    _tickTimer?.cancel();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('已暂停'),
        content: const Text('要继续、重开还是退出？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('继续练习'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              setState(() => _phase = _Phase.intro);
            },
            child: const Text('重新开始'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text('退出'),
          ),
        ],
      ),
    ).then((_) {
      if (mounted && _phase == _Phase.paused) {
        setState(() => _phase = _Phase.playing);
        _tickTimer = Timer.periodic(const Duration(seconds: 1), (t) {
          if (mounted && _phase == _Phase.playing) {
            setState(() => _elapsedSeconds++);
          }
        });
      }
    });
  }

  Future<bool> _confirmQuit() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('中途退出？'),
        content: const Text('当前进度将不会保存。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('继续练'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

/// 键盘滚动位置计算助手（复用 KeyboardPainter 几何）
class _KeyScrollHelper {
  final int minMidi;
  final int maxMidi;

  _KeyScrollHelper({required this.minMidi, required this.maxMidi});

  double get totalWidth {
    int white = 0;
    for (int m = minMidi; m <= maxMidi; m++) {
      if (isWhiteKey(m)) white++;
    }
    return white * KeyboardPainter.whiteKeyWidth;
  }

  double? xOfMidi(int midi) {
    if (midi < minMidi || midi > maxMidi) return null;
    // 与 KeyboardPainter 一致：从 minMidi 起算白键序号
    int whiteBefore = 0;
    for (int m = minMidi; m < midi; m++) {
      if (isWhiteKey(m)) whiteBefore++;
    }
    if (isWhiteKey(midi)) {
      return whiteBefore * KeyboardPainter.whiteKeyWidth +
          KeyboardPainter.whiteKeyWidth / 2;
    }
    // 黑键：位于左侧白键右边界
    return whiteBefore * KeyboardPainter.whiteKeyWidth;
  }
}
