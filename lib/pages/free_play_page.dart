import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../audio/mic_service.dart';
import '../audio/onset_detector.dart';
import '../audio/piano_synth.dart';
import '../audio/pitch_detector.dart';
import '../render/staff_painter.dart';
import '../state/stats_store.dart';
import '../theory/music_theory.dart';
import '../widgets/keyboard_view.dart';
import '../widgets/staff_view.dart';

class FreePlayPage extends StatefulWidget {
  const FreePlayPage({super.key});

  @override
  State<FreePlayPage> createState() => _FreePlayPageState();
}

class _FreePlayPageState extends State<FreePlayPage> {
  final MicService _mic = MicService();
  final YinPitchDetector _yin = YinPitchDetector(sampleRate: 44100, frameSize: 2048);
  late OnsetDetector _onset;

  bool _micOn = false;
  bool _micFailed = false;
  bool _followMode = true;

  /// 实时检测信息
  double _freq = 0;
  double _prob = 0;
  double _energy = 0;
  int _lastMidi = -1;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _onset = OnsetDetector();
    StatsStore().loadMicThreshold().then((v) {
      _onset.energyThreshold = v;
    });
    gPianoSynth.preloadRange(48, 83);
  }

  @override
  void dispose() {
    _mic.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_micOn) {
      await _mic.stop();
      setState(() {
        _micOn = false;
        _freq = 0;
        _lastMidi = -1;
      });
      return;
    }
    final ok = await _mic.start((Int16List frame) {
      final PitchResult pitch = _yin.detect(frame);
      final double energy = frameRms(frame);
      if (mounted) {
        setState(() {
          _energy = energy;
          _freq = pitch.frequency;
          _prob = pitch.probability;
          if (pitch.probability > 0.6 && pitch.frequency > 0) {
            final int midi = frequencyToNearestMidi(pitch.frequency);
            if (midi != _lastMidi) {
              _lastMidi = midi;
              if (_followMode) {
                _scrollToMidi(midi);
              }
            }
          }
        });
      }
      _onset.process(frame, pitch);
    });
    setState(() {
      _micOn = ok;
      if (!ok) _micFailed = true;
    });
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('麦克风不可用（未授权或无设备）')));
    }
  }

  void _scrollToMidi(int midi) {
    final double? x = _xOfMidi(midi);
    if (x == null) return;
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    final double vw = box?.size.width ?? 360;
    _scrollController.animateTo((x - vw / 2).clamp(0.0, _totalWidth),
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  static const double _whiteW = 60.0;
  double get _totalWidth => 52 * _whiteW;

  double? _xOfMidi(int midi) {
    if (midi < 21 || midi > 108) return null;
    int whiteBefore = 0;
    for (int m = 21; m < midi; m++) {
      if (isWhiteKey(m)) whiteBefore++;
    }
    if (isWhiteKey(midi)) {
      return whiteBefore * _whiteW + _whiteW / 2;
    }
    return whiteBefore * _whiteW;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final NoteInfo? liveNote = _lastMidi >= 0 ? midiToNote(_lastMidi) : null;
    final double cents = _freq > 0 ? centsFromNearestMidi(_freq) : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('自由弹奏'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(_micOn ? Icons.mic : Icons.mic_off),
            tooltip: _micOn ? '关闭麦克风' : '开启麦克风',
            onPressed: _toggleMic,
          ),
        ],
      ),
      body: Column(
        children: [
          // 检测信息面板
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            liveNote == null
                                ? ( _micOn ? '…' : '未开启麦克风')
                                : '${liveNote.name} · ${liveNote.chineseName}',
                            style: theme.textTheme.headlineMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                              '频率：${_freq > 0 ? _freq.toStringAsFixed(1) : '--'} Hz'),
                          Text('偏差：${_freq > 0 ? '${cents.toStringAsFixed(0)} 音分' : '--'}'),
                          Text('置信度：${(_prob * 100).toStringAsFixed(0)}%'),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text('跟随模式'),
                              Switch(
                                value: _followMode,
                                onChanged: (v) => setState(() => _followMode = v),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text('能量'),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: SizedBox(
                              height: 10,
                              child: LinearProgressIndicator(
                                value: (_energy * 8).clamp(0.0, 1.0),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                              liveNote == null ? '' : '唱名：${liveNote.solfege}',
                              style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // 实时谱面
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: StaffView(
                notes: liveNote == null
                    ? []
                    : [
                        StaffNoteRender(
                          midi: _lastMidi,
                          x: MediaQuery.of(context).size.width / 2,
                          state: NoteState.current,
                          beats: 4,
                        ),
                      ],
                height: 190,
              ),
            ),
          ),
          // 键盘
          KeyboardView(
            height: 170,
            controller: _scrollController,
            onKeyPress: (midi) => gPianoSynth.playMidi(midi),
          ),
          if (_micFailed)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('麦克风不可用，仍可用键盘弹奏（采样音源）',
                  style: TextStyle(color: Colors.red)),
            ),
        ],
      ),
    );
  }
}
