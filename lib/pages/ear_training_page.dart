import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/piano_synth.dart';
import '../render/keyboard_painter.dart';
import '../state/stats_store.dart';
import '../theory/music_theory.dart';
import '../widgets/keyboard_view.dart';

enum EarLevel { single, cross, black }

class EarTrainingPage extends StatefulWidget {
  const EarTrainingPage({super.key});

  @override
  State<EarTrainingPage> createState() => _EarTrainingPageState();
}

class _EarTrainingPageState extends State<EarTrainingPage> {
  final math.Random _rnd = math.Random();

  static const int kQuestions = 10;

  EarLevel _level = EarLevel.single;
  int _targetMidi = -1;
  int _qIndex = 0;
  int _correct = 0;
  bool? _lastAnswer; // null 未答
  int _wrongMidi = -1;
  bool _roundOver = false;
  DateTime? _roundStart;

  final ScrollController _scrollController = ScrollController();

  int get _kbMin => _level == EarLevel.single ? 48 : 36;
  int get _kbMax => _level == EarLevel.single ? 71 : 83;

  @override
  void initState() {
    super.initState();
    _nextQuestion();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _nextQuestion() {
    int midi;
    switch (_level) {
      case EarLevel.single:
        midi = 60 + _rnd.nextInt(12); // C4-B4
      case EarLevel.cross:
        midi = 48 + _rnd.nextInt(24); // C3-B4 跨八度（白键）
      case EarLevel.black:
        midi = 48 + _rnd.nextInt(36); // C3-B6 含黑键
    }
    if (_level != EarLevel.black && !isWhiteKey(midi)) {
      midi = midi + 1; // 非黑键难度抽到黑键则修正
    }
    setState(() {
      _targetMidi = midi;
      _lastAnswer = null;
      _wrongMidi = -1;
      if (_qIndex == 0) _roundStart = DateTime.now();
      _qIndex++;
    });
    gPianoSynth.playMidi(midi);
  }

  void _onKeyTap(int midi) {
    if (_lastAnswer != null || _roundOver) return;
    final bool correct = midi == _targetMidi;
    setState(() {
      _lastAnswer = correct;
      _wrongMidi = correct ? -1 : midi;
      if (correct) {
        _correct++;
      }
    });
    if (_qIndex >= kQuestions) {
      _roundOver = true;
    }
    if (correct) {
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted && !_roundOver) _nextQuestion();
      });
    }
  }

  Future<void> _finishRound() async {
    final duration = DateTime.now().difference(_roundStart ?? DateTime.now());
    await StatsStore().add(StatsRecord(
      date: DateTime.now(),
      mode: '听音训练',
      detail: switch (_level) {
        EarLevel.single => '单八度',
        EarLevel.cross => '跨八度',
        EarLevel.black => '含黑键',
      },
      accuracy: _correct / kQuestions,
      durationMs: duration.inMilliseconds,
    ));
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('本轮结束'),
        content: Text('正确 $_correct/$kQuestions\n'
            '用时 ${duration.inSeconds} 秒'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text('返回'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              setState(() {
                _qIndex = 0;
                _correct = 0;
                _roundOver = false;
                _roundStart = DateTime.now();
                _nextQuestion();
              });
            },
            child: const Text('再来一轮'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('听音训练'), centerTitle: true),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: SegmentedButton<EarLevel>(
              segments: const [
                ButtonSegment(value: EarLevel.single, label: Text('单八度')),
                ButtonSegment(value: EarLevel.cross, label: Text('跨八度')),
                ButtonSegment(value: EarLevel.black, label: Text('含黑键')),
              ],
              selected: {_level},
              onSelectionChanged: (s) {
                setState(() {
                  _level = s.first;
                  _qIndex = 0;
                  _correct = 0;
                  _roundOver = false;
                  _lastAnswer = null;
                  _nextQuestion();
                });
              },
            ),
          ),
          Expanded(
            child: _roundOver
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('本轮完成！$_correct/$kQuestions',
                            style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 16),
                        FilledButton(
                            onPressed: _finishRound,
                            child: const Text('查看成绩并保存')),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      const Spacer(),
                      Text('第 $_qIndex/$kQuestions 题 · 正确 $_correct',
                          style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        icon: const Icon(Icons.volume_up, size: 30),
                        label: const Text('再听一遍', style: TextStyle(fontSize: 18)),
                        onPressed: () => gPianoSynth.playMidi(_targetMidi),
                      ),
                      const SizedBox(height: 12),
                      if (_lastAnswer == true)
                        const Text('🎉 答对了！',
                            style: TextStyle(
                                color: Colors.green,
                                fontSize: 20,
                                fontWeight: FontWeight.bold)),
                      if (_lastAnswer == false)
                        Text(
                            '再听听…刚才弹的是 ${midiToNote(_targetMidi).chineseName}（键盘上已高亮）',
                            style: const TextStyle(
                                color: Colors.red,
                                fontSize: 16,
                                fontWeight: FontWeight.bold)),
                      const Spacer(),
                    ],
                  ),
          ),
          KeyboardView(
            minMidi: _kbMin,
            maxMidi: _kbMax,
            height: 180,
            controller: _scrollController,
            onKeyPress: _onKeyTap,
            highlights: _buildHighlights(),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Map<int, Set<KeyHighlight>> _buildHighlights() {
    if (_targetMidi < 0) return {};
    final Map<int, Set<KeyHighlight>> out = {};
    if (_lastAnswer == null) {
      // 未作答：不提示
      return {};
    }
    if (_lastAnswer == true) {
      out[_targetMidi] = {KeyHighlight.correct};
    } else {
      out[_targetMidi] = {KeyHighlight.expected};
      if (_wrongMidi >= 0) {
        out[_wrongMidi] = {KeyHighlight.wrong};
      }
    }
    return out;
  }
}
