/// 谱面视图组件 + 音符 x 布局助手。
library;

import 'package:flutter/material.dart';

import '../render/staff_painter.dart';
import '../theory/music_theory.dart';

class StaffView extends StatelessWidget {
  final List<StaffNoteRender> notes;
  final List<Clef> clefs;
  final String? timeSig;
  final int sharpCount;
  final double height;

  const StaffView({
    super.key,
    required this.notes,
    this.clefs = const [Clef.treble, Clef.bass],
    this.timeSig,
    this.sharpCount = 0,
    this.height = 200,
  });

  /// 把音符等间距铺开在 [width] 内，返回带 x 坐标的渲染列表。
  static List<StaffNoteRender> spreadNotes(
    List<RenderNote> src,
    double width, {
    double startX = 60,
  }) {
    if (src.isEmpty) return [];
    final double usable = width - startX - 20;
    final double gap = src.length > 1 ? usable / (src.length - 1) : 0;
    final List<StaffNoteRender> out = [];
    for (int i = 0; i < src.length; i++) {
      out.add(StaffNoteRender(
        midi: src[i].midi,
        x: startX + gap * i,
        state: src[i].state,
        preferSharp: src[i].preferSharp,
        beats: src[i].beats,
        lyric: src[i].lyric,
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: StaffPainter(
          clefs: clefs,
          notes: notes,
          timeSig: timeSig,
          sharpCount: sharpCount,
        ),
      ),
    );
  }
}

/// 布局前的音符（无坐标）
class RenderNote {
  final int midi;
  final bool preferSharp;
  final NoteState state;
  final double beats;
  final String? lyric;

  const RenderNote(this.midi,
      {this.state = NoteState.pending,
      this.preferSharp = false,
      this.beats = 1,
      this.lyric});
}
