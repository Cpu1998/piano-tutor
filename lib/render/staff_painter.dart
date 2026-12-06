/// 五线谱渲染：CustomPainter 自绘。
/// 谱号（G/F）为贝塞尔路径手绘，禁止 Unicode 音乐字符。
/// 音符符头/符干/符尾/附点/变音记号/加线全部自绘。
library;

import 'package:flutter/material.dart';

import '../theory/music_theory.dart';
import '../theory/staff_layout.dart';

/// 音符渲染状态
enum NoteState { pending, current, done, answer, wrong }

/// 单个要画的音符
class StaffNoteRender {
  final int midi;
  final bool preferSharp;
  final double x; // 画布绝对 x 坐标
  final NoteState state;
  final String? lyric;
  final double beats; // 用于符形选择

  const StaffNoteRender({
    required this.midi,
    required this.x,
    this.state = NoteState.pending,
    this.preferSharp = false,
    this.beats = 1,
    this.lyric,
  });
}

/// 谱面绘制器。
///
/// [clefs] 要画的谱表（[Clef.treble]/[Clef.bass] 之一 = 单谱表，
/// 两者 = 大谱表）。音符按大谱表规则自动路由到合适谱表。
class StaffPainter extends CustomPainter {
  final List<Clef> clefs;
  final List<StaffNoteRender> notes;

  /// 拍号 "4/4" / "3/8" 等，null 不画
  final String? timeSig;

  /// 升号调号数（0-4），画在谱号后
  final int sharpCount;

  /// 当前音符下方的光标箭头（notes 中 state==current 的音符）
  final bool showCursor;

  /// 高亮音的答案对照色
  final Color baseColor;
  final Color currentColor;
  final Color doneColor;
  final Color answerColor;

  StaffPainter({
    this.clefs = const [Clef.treble, Clef.bass],
    required this.notes,
    this.timeSig,
    this.sharpCount = 0,
    this.showCursor = true,
    this.baseColor = Colors.black87,
    this.currentColor = const Color(0xFFE65100),
    this.doneColor = Colors.black26,
    this.answerColor = const Color(0xFF2E7D32),
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double lineSpacing = _lineSpacingFor(size);
    final GrandStaffLayout layout = GrandStaffLayout.standard(
        lineSpacing: lineSpacing, trebleTop: lineSpacing * 2.5);

    _drawStaves(canvas, layout, size.width);
    double contentLeft = lineSpacing * 1.2;
    for (final Clef clef in clefs) {
      final StaffGeometry g = clef == Clef.treble ? layout.treble : layout.bass;
      _drawClef(canvas, clef, g, contentLeft);
    }
    contentLeft += lineSpacing * 3.2;
    if (timeSig != null) {
      for (final Clef clef in clefs) {
        final StaffGeometry g = clef == Clef.treble ? layout.treble : layout.bass;
        _drawTimeSig(canvas, timeSig!, g, contentLeft);
      }
      contentLeft += lineSpacing * 1.6;
    }
    if (sharpCount > 0) {
      for (final Clef clef in clefs) {
        final StaffGeometry g = clef == Clef.treble ? layout.treble : layout.bass;
        _drawKeySignature(canvas, sharpCount, clef, g, contentLeft);
      }
      contentLeft += sharpCount * lineSpacing * 1.2;
    }

    for (final StaffNoteRender note in notes) {
      final NoteInfo info = midiToNote(note.midi, preferSharp: note.preferSharp);
      final bool grand = clefs.length == 2;
      final Clef clef = grand ? bestClefForDiatonic(info.diatonic) : clefs.first;
      final StaffGeometry g = clef == Clef.treble ? layout.treble : layout.bass;
      final int step = staffStepOfDiatonic(info.diatonic, clef);
      final Color color = switch (note.state) {
        NoteState.current => currentColor,
        NoteState.done => doneColor,
        NoteState.answer => answerColor,
        NoteState.wrong => Colors.red,
        NoteState.pending => baseColor,
      };
      _drawNote(canvas, g, note.x, step, info, note.beats, color);
      if (note.state == NoteState.current && showCursor) {
        _drawCursor(canvas, g.yOfStep(step), note.x);
      }
      if (note.lyric != null && note.lyric!.isNotEmpty) {
        _drawLyric(canvas, g, step, note.x, note.lyric!, color);
      }
    }
  }

  double _lineSpacingFor(Size size) {
    // 大谱表总高：顶部留白 2.5 + 谱表 4 + 间隙 4 + 谱表 4 + 底部留白 2 ≈ 16.5 线距
    final int staffCount = clefs.length;
    final double units = staffCount == 2 ? 16.5 : 11.0;
    return size.height / units;
  }

  void _drawStaves(Canvas canvas, GrandStaffLayout layout, double width) {
    final Paint line = Paint()
      ..color = Colors.black87
      ..strokeWidth = 1.0;
    for (final StaffGeometry g in [layout.treble, layout.bass]) {
      if (!clefs.contains(g == layout.treble ? Clef.treble : Clef.bass)) continue;
      for (int i = 0; i < 5; i++) {
        final double y = g.yOfStep(i * 2);
        canvas.drawLine(Offset(0, y), Offset(width, y), line);
      }
    }
  }

  /// G 谱号：绕二线（G4）的贝塞尔一笔画。
  void _drawClef(Canvas canvas, Clef clef, StaffGeometry g, double x) {
    final double ls = g.lineSpacing;
    final Paint paint = Paint()
      ..color = Colors.black87
      ..style = PaintingStyle.stroke
      ..strokeWidth = ls * 0.16
      ..strokeCap = StrokeCap.round;

    if (clef == Clef.treble) {
      // 原点 = G4 线（step 2），单位 = 线距
      final double yG = g.yOfStep(2);
      final Path p = Path();
      void rel(List<double> pts) {
        p.cubicTo(x + pts[0] * ls, yG + pts[1] * ls, x + pts[2] * ls, yG + pts[3] * ls,
            x + pts[4] * ls, yG + pts[5] * ls);
      }

      p.moveTo(x + 0.0 * ls, yG + 2.3 * ls); // 底部尾巴
      rel([-0.55, 2.1, -0.5, 1.5, -0.05, 1.35]); // 尾巴左钩向上
      rel([0.55, 1.1, 0.5, 0.45, 0.0, 0.05]); // 主干上行到 G 线
      rel([-0.6, -0.6, -0.95, -1.05, -0.55, -1.5]); // 大环左侧上行
      rel([-0.2, -1.85, 0.45, -1.8, 0.55, -1.25]); // 环顶折向右侧下行
      rel([0.6, -0.8, 0.35, -0.3, -0.1, -0.1]); // 环右侧回到中心（与主干交叉）
      rel([0.4, -0.25, 0.6, -0.8, 0.42, -1.35]); // 从环内向右上穿出
      rel([0.2, -1.9, -0.15, -2.35, -0.2, -3.0]); // 上部 S 上升
      rel([-0.05, -3.55, -0.45, -3.8, -0.4, -4.25]); // 至顶部卷曲
      rel([-0.35, -4.55, 0.08, -4.6, 0.15, -4.2]); // 顶卷外弧
      rel([0.18, -3.95, -0.05, -3.85, -0.14, -4.0]); // 顶卷内钩
      canvas.drawPath(p, paint);
    } else {
      // F 谱号：原点 = F3 线（低音谱表 step 6）
      final double yF = g.yOfStep(6);
      final Path p = Path();
      void rel(List<double> pts) {
        p.cubicTo(x + pts[0] * ls, yF + pts[1] * ls, x + pts[2] * ls, yF + pts[3] * ls,
            x + pts[4] * ls, yF + pts[5] * ls);
      }

      p.moveTo(x - 0.05 * ls, yF - 0.45 * ls);
      rel([0.32, -0.3, 0.3, 0.35, -0.15, 0.5]); // 眼部小卷
      rel([-0.8, 0.75, -1.0, 0.25, -0.95, -0.5]); // 大 C 底部 → 左侧
      rel([-0.9, -1.35, -0.55, -1.6, -0.05, -1.5]); // 左侧 → 顶部
      rel([0.35, 0.05, 0.45, 0.45, 0.12, 0.85]); // 顶部小钩收
      canvas.drawPath(p, paint);
      // 两点在 F 线上下
      final Paint dot = Paint()..color = Colors.black87;
      canvas.drawCircle(Offset(x + 0.55 * ls, yF - 0.5 * ls), ls * 0.13, dot);
      canvas.drawCircle(Offset(x + 0.55 * ls, yF + 0.5 * ls), ls * 0.13, dot);
    }
  }

  void _drawTimeSig(Canvas canvas, String sig, StaffGeometry g, double x) {
    final parts = sig.split('/');
    final double ls = g.lineSpacing;
    for (int i = 0; i < 2; i++) {
      _text(
        canvas,
        parts[i],
        Offset(x + ls * 0.4, g.yOfStep(6 - i * 6)),
        fontSize: ls * 2.6,
        color: Colors.black87,
        weight: FontWeight.bold,
        center: true,
      );
    }
  }

  /// 升号调号：F# C# G# D# 的标准谱面 staff step 位置
  static const Map<Clef, List<int>> _sharpSteps = {
    Clef.treble: [8, 5, 9, 6], // F5(顶线) C5(3间) G5(顶线上) D5(4线)
    Clef.bass: [6, 3, 7, 4], // F3(4线) C3(2间) G3(4间) D3(3线)
  };

  void _drawKeySignature(Canvas canvas, int count, Clef clef, StaffGeometry g, double x) {
    final double ls = g.lineSpacing;
    final List<int> steps = _sharpSteps[clef]!;
    for (int i = 0; i < count && i < steps.length; i++) {
      _drawSharpGlyph(canvas, Offset(x + i * ls * 1.2, g.yOfStep(steps[i])), ls);
    }
  }

  void _drawNote(Canvas canvas, StaffGeometry g, double x, int step, NoteInfo info,
      double beats, Color color) {
    final double ls = g.lineSpacing;
    final double y = g.yOfStep(step);
    final double headW = g.noteHeadWidth;
    final double headH = ls * 0.92;

    // 加线
    final Paint ledger = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 1.4;
    for (final int lineStep in ledgerLineSteps(step)) {
      final double ly = g.yOfStep(lineStep);
      canvas.drawLine(Offset(x - headW * 0.75, ly), Offset(x + headW * 0.75, ly), ledger);
    }

    // 符头（斜椭圆）：直接用变换后的椭圆
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(-0.16);
    final Path hp = Path()
      ..addOval(Rect.fromCenter(center: Offset.zero, width: headW, height: headH));
    if (_isHollow(beats)) {
      // 空心：先描边填充内部挖空
      canvas.drawPath(hp, Paint()
        ..color = color
        ..style = PaintingStyle.fill);
      canvas.drawPath(
        Path()
          ..addOval(Rect.fromCenter(
              center: Offset.zero, width: headW * 0.62, height: headH * 0.52)),
        Paint()..color = Colors.white,
      );
      canvas.drawPath(hp, Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6);
    } else {
      canvas.drawPath(hp, Paint()
        ..color = color
        ..style = PaintingStyle.fill);
    }
    canvas.restore();

    // 符干：音符在中线（该谱表 step 4）及以上 → 符干向下；否则向上
    final bool stemDown = step >= 4;
    final double stemX = stemDown ? x - headW / 2 + 1 : x + headW / 2 - 1;
    final double stemY1 = stemDown ? y - headH * 0.25 : y + headH * 0.25;
    final double stemY2 = stemDown ? y + g.stemLength : y - g.stemLength;
    if (beats < 4) {
      final Paint stem = Paint()
        ..color = color
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(stemX, stemY1), Offset(stemX, stemY2), stem);

      // 八分音符符尾
      if (beats < 0.9) {
        final Path flag = Path();
        final double dir = stemDown ? 1 : -1;
        flag.moveTo(stemX, stemY2);
        flag.cubicTo(
          stemX + 2.2 * ls * 0.35, stemY2 + dir * ls * 0.4,
          stemX + 2.0 * ls * 0.4, stemY2 + dir * ls * 1.0,
          stemX + 1.0 * ls * 0.45, stemY2 + dir * ls * 1.6,
        );
        canvas.drawPath(flag, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2.0..strokeCap = StrokeCap.round);
      }
    }

    // 附点
    if ((beats * 2).roundToDouble() / 2 != beats.roundToDouble() && beats % 1 != 0) {
      final Paint dot = Paint()..color = color;
      canvas.drawCircle(Offset(x + headW * 0.85, y - ls * 0.2), ls * 0.14, dot);
    }

    // 变音记号
    if (info.alter != 0) {
      if (info.alter == 1) {
        _drawSharpGlyph(canvas, Offset(x - headW * 1.3, y), ls, color);
      } else {
        _drawFlatGlyph(canvas, Offset(x - headW * 1.3, y), ls, color);
      }
    }
  }

  bool _isHollow(double beats) => beats >= 2;

  void _drawSharpGlyph(Canvas canvas, Offset c, double ls, [Color color = Colors.black87]) {
    final Paint p = Paint()
      ..color = color
      ..strokeWidth = ls * 0.13
      ..strokeCap = StrokeCap.round;
    final double h = ls * 1.5;
    // 两竖（微斜）
    canvas.drawLine(c.translate(-ls * 0.22, h * 0.5), c.translate(-ls * 0.22, -h * 0.5), p);
    canvas.drawLine(c.translate(ls * 0.22, h * 0.5), c.translate(ls * 0.22, -h * 0.5), p);
    // 两横（斜）
    canvas.drawLine(c.translate(-ls * 0.45, h * 0.12), c.translate(ls * 0.45, h * 0.02), p);
    canvas.drawLine(c.translate(-ls * 0.45, -h * 0.1), c.translate(ls * 0.45, -h * 0.2), p);
  }

  void _drawFlatGlyph(Canvas canvas, Offset c, double ls, [Color color = Colors.black87]) {
    final Paint p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = ls * 0.13
      ..strokeCap = StrokeCap.round;
    final double h = ls * 1.6;
    // 竖线
    canvas.drawLine(c.translate(0, -h * 0.5), c.translate(0, h * 0.5), p);
    // b 字曲线
    final Path b = Path()..moveTo(c.dx, c.dy + h * 0.5);
    b.cubicTo(
      c.dx + ls * 0.55, c.dy + h * 0.5,
      c.dx + ls * 0.5, c.dy + h * 0.05,
      c.dx, c.dy + h * 0.08,
    );
    canvas.drawPath(b, p);
  }

  void _drawCursor(Canvas canvas, double noteY, double x) {
    final Paint p = Paint()..color = currentColor;
    // 音符下方倒三角
    final double size2 = 7;
    final double y = noteY + 26;
    final Path tri = Path()
      ..moveTo(x - size2, y)
      ..lineTo(x + size2, y)
      ..lineTo(x, y + size2)
      ..close();
    canvas.drawPath(tri, p);
  }

  void _drawLyric(Canvas canvas, StaffGeometry g, int step, double x, String text, Color color) {
    // 歌词放在所属谱表下方
    final double y = g.bottomLineY + 16;
    _text(canvas, text, Offset(x, y), fontSize: 12, color: color, center: true);
  }

  void _text(Canvas canvas, String text, Offset at,
      {double fontSize = 12, Color color = Colors.black87, FontWeight weight = FontWeight.w400, bool center = false}) {
    final TextSpan span = TextSpan(
      text: text,
      style: TextStyle(fontSize: fontSize, color: color, fontWeight: weight),
    );
        final TextPainter tp = TextPainter(text: span, textDirection: TextDirection.ltr)
          ..layout();
    final Offset o = center ? Offset(at.dx - tp.width / 2, at.dy - tp.height / 2) : at;
    tp.paint(canvas, o);
  }

  @override
  bool shouldRepaint(StaffPainter oldDelegate) =>
      oldDelegate.notes != notes ||
      oldDelegate.timeSig != timeSig ||
      oldDelegate.sharpCount != sharpCount ||
      oldDelegate.clefs != clefs;
}
