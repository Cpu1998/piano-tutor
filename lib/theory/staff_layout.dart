/// 谱面元素几何布局：线距、y 坐标计算、音符 x 位置。
/// 供 [StaffPainter] 与命中测试共用，保证绘制与交互一致。
library;

import 'music_theory.dart';

/// 谱表几何参数。
class StaffGeometry {
  /// 相邻两线间距（线距）。1 step = lineSpacing / 2。
  final double lineSpacing;

  /// 谱表最上方线（staff step 8）的 y 坐标。
  final double topLineY;

  const StaffGeometry({this.lineSpacing = 12.0, this.topLineY = 24.0});

  double get halfStep => lineSpacing / 2;

  /// staff step → y 坐标（step 8 = 顶线 y，step 0 = 底线 y）
  double yOfStep(int step) => topLineY - (step - 8) * halfStep;

  double get bottomLineY => yOfStep(0);

  /// 符头宽度（标准约为 1.3 倍线距）
  double get noteHeadWidth => lineSpacing * 1.3;

  /// 符干长度
  double get stemLength => lineSpacing * 3.5;

  /// 谱表整体高度（5 线）
  double get staffHeight => lineSpacing * 4;

  /// 大谱表两谱表之间的间距（顶到顶）
  double get grandStaffGap => lineSpacing * 8;
}

/// 单个音符在谱面上的布局结果（大谱表 = 两个谱表叠放）。
class NoteLayout {
  final Clef clef;
  final int staffStep;
  final double y;

  const NoteLayout(this.clef, this.staffStep, this.y);

  List<int> get ledgerLines => ledgerLineSteps(staffStep);
}

/// 大谱表布局器：高音谱表在上、低音谱表在下。
class GrandStaffLayout {
  final StaffGeometry treble;
  final StaffGeometry bass;

  GrandStaffLayout({double lineSpacing = 12.0, double trebleTop = 24.0})
      : treble = StaffGeometry(lineSpacing: lineSpacing, topLineY: trebleTop),
        bass = StaffGeometry(
            lineSpacing: lineSpacing, topLineY: trebleTop + lineSpacing * 8);

  GrandStaffLayout.standard({double lineSpacing = 12.0, double trebleTop = 24.0})
      : treble = StaffGeometry(lineSpacing: lineSpacing, topLineY: trebleTop),
        bass = StaffGeometry(
            lineSpacing: lineSpacing, topLineY: trebleTop + lineSpacing * 8);

  double get totalHeight => bass.bottomLineY + treble.lineSpacing * 2;

  /// 音符（按 diatonic step）在大谱表上的位置。
  NoteLayout layoutOfDiatonic(int diatonic) {
    final Clef clef = bestClefForDiatonic(diatonic);
    final StaffGeometry g = clef == Clef.treble ? treble : bass;
    final int step = staffStepOfDiatonic(diatonic, clef);
    return NoteLayout(clef, step, g.yOfStep(step));
  }
}
