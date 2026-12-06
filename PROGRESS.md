# PROGRESS.md — 钢琴启蒙 App 开发进度

**状态：全部完成，已交付**（2026-12-06 09:50 更新）

## 项目

- 路径：`/home/ubuntu/.openclaw/workspace/piano-tutor`（org `com.cpu1998`，包名 `piano_tutor`）
- 技术栈：Flutter 3.35.4 / Dart 3.9.2，Material 3（靛蓝种子色），全中文 UI
- 状态管理：纯 `setState`（按要求，无 Riverpod/Bloc）
- 依赖（严格遵守白名单）：`record ^5.1.2`（解析为 5.2.1）、`audioplayers ^6.1.0`（解析为 6.7.1）、`shared_preferences ^2.3.2`、`permission_handler ^11.3.1`；dev：`flutter_test`、`flutter_lints ^5.0.0`。**无任何白名单外依赖**

## 模块完成清单

| 模块 | 文件 | 状态 |
|------|------|------|
| 乐理核心 | `lib/theory/music_theory.dart` | ✅ midi↔音名↔diatonic、谱表 step、加线、音分/频率、采样文件名（黑键降号命名） |
| 谱表几何 | `lib/theory/staff_layout.dart` | ✅ StaffGeometry/GrandStaffLayout |
| YIN 音高检测 | `lib/audio/pitch_detector.dart` | ✅ 纯 Dart，帧 2048，阈值 0.15，抛物线插值 |
| 起音判定 | `lib/audio/onset_detector.dart` | ✅ RMS 阈值 + 3 帧稳定（±60 音分） |
| 麦克风服务 | `lib/audio/mic_service.dart` | ✅ record 流式 PCM16/44100，2048 采样帧重组，权限申请 |
| 采样音源 | `lib/audio/piano_synth.dart` | ✅ 88 键 mp3 → AudioPool 懒加载 C2–B5，全局 `gPianoSynth` |
| 跟弹引擎 | `lib/engine/practice_engine.dart` | ✅ 严格八度/任意八度、等音（C#=Db）自动相等、星级评价 |
| 曲目数据 | `lib/data/songs.dart` | ✅ 8 首：小星星/两只老虎/欢乐颂/生日快乐/茉莉花/铃儿响叮当(G调)/致爱丽丝(3/8)/月光(三连音) |
| 课程内容 | `lib/data/lesson_content.dart` | ✅ L1–L8 识谱课程（demo 试听 + 每课 3 题测验） |
| 五线谱渲染 | `lib/render/staff_painter.dart` | ✅ 贝塞尔 G/F 谱号（无 Unicode 音乐字符）、符头/符干/符尾/附点、升降号、调号、歌词、光标 |
| 键盘渲染 | `lib/render/keyboard_painter.dart` | ✅ 白/黑键、四色高亮（按下/期望/对/错）、hitTest |
| 组件 | `lib/widgets/staff_view.dart`、`keyboard_view.dart` | ✅ 可滚动键盘（自动对中）、谱面视图 |
| 成绩存储 | `lib/state/stats_store.dart` | ✅ shared_preferences JSON、每模式 20 条、麦克风阈值持久化 |
| 页面 | `lib/pages/` 8 个 | ✅ 全部完成（见下） |

## 页面

1. `home_page.dart` — 首页 4 功能卡 + 学习中心/成绩统计
2. `lesson_page.dart` — 学习中心：PageView 课程卡，demo 试听（gPianoSynth 顺序播放），测验单选（答对绿/答错红）
3. `sightread_page.dart` — 识谱练习：模式 A 看谱答音名（7 字母 + 升/降/还原）、模式 B 看音名点谱位（4 候选，复制 painter 几何做命中测试）；10 题/轮，连击统计，写 StatsStore
4. `song_library_page.dart` — 曲库（按难度 ★ 分组）
5. `follow_practice_page.dart` — 跟弹练习核心：校准（2s 环境噪声 → 阈值 max(3×均值, 0.006) 持久化）→ 3-2-1 倒计时 → 麦克风实时 YIN+onset → 引擎推进；键盘绿/红闪烁、小节窗口谱面、自动滚动、计时/暂停、成绩弹窗存档；麦克风失败自动降级触屏模式
6. `free_play_page.dart` — 自由弹奏：实时音名/频率/音分/置信度/能量条、实时谱面单音、跟随滚动开关、键盘发声
7. `ear_training_page.dart` — 听音训练：随机播放→点键盘，3 难度（单八度/跨八度/含黑键），10 题/轮，存档
8. `stats_page.dart` — 成绩统计：总览卡 + 分模式列表 + 清空

权限：AndroidManifest 已加 `RECORD_AUDIO`，应用名改「钢琴启蒙」。

## 硬验收结果

- `flutter analyze`：**0 issues**（0 error / 0 warning / 0 info）
- `flutter test`：**49 个用例全部通过**（乐理 38 + YIN/onset 11，见下方自检）
- `flutter build apk --debug`：**成功**，产物 `build/app/outputs/flutter-apk/app-debug.apk`

## 踩坑记录

1. **flutter 全局 startup lock**：flutter 命令必须串行执行（analyze/test/build 排队跑）
2. pub 镜像必须设置（`PUB_HOSTED_URL=https://pub.flutter-io.cn`），pub.dev 直连不稳
3. flutter 仓库 git remote 已移除（防 update check 卡 GitHub），属正常状态
4. 3/8 拍号用四分音符单位计拍（一小节 = 1.5 拍），测试断言曾因此错
5. `B3` 临界值归低音谱号（bestClefForDiatonic ≥28 才高音谱）
6. 黑键采样文件为降号命名（Ab4.mp3），midiToSampleAsset 须用降号拼写
7. audioplayers AudioPool `maxPlayers: 1` + `PlayerMode.lowLatency` 保证低延迟单音
8. 跟弹「弹对提示音」默认关：防止 App 外放被麦克风重新拾音造成误判
9. 弹对后回调里弹对话框前需 `mounted` 检查（async gap）
10. **record 5.x 生态版本错位**（release 打包时发现）：record 5.2.1 默认解析 record_linux 0.7.2，与 record_platform_interface 1.5.0 抽象签名不兼容；在 Linux 构建机上打 Android 包时 `dart_plugin_registrant.dart` 无条件 import 所有平台实现导致 kernel 编译失败。修复：pubspec.yaml `dependency_overrides` 钉 `record_platform_interface: 1.5.0` + `record_linux: 1.3.1`（同朝代兼容版本组，Android 实现走 record_android 1.5.2 不受影响）
11. **正式签名**：release keystore 位于仓库外 `~/.openclaw/workspace/keys/piano-tutor.jks`（密码见同目录 piano-tutor.properties；其它环境构建自动回退 debug 签名，不影响开源构建）

## 决策记录

- 谱号/符头全部贝塞尔自绘，零 Unicode 音乐字符依赖
- 谱表高度单位：大谱表 16.5×lineSpacing、单谱表 11×lineSpacing（页面点击测试须复制同一几何）
- 键盘布局从曲目音域向下/向上取整八度（C..B），避免半截键盘
- 校准阈值 clamp(0.006, 0.15)，兼顾安静/嘈杂环境
- 触屏降级：麦克风不可用时所有跟弹功能仍可用（点键盘答题/发声）

## 剩余工作（由主会话负责）

- [x] `flutter build apk --release`（含 split-per-abi arm64 分包 + universal）
- [x] GitHub 建仓与 push + release 附 APK

## 交付自检

- `flutter analyze`：`1 issue found` → 复检后 **`No issues found!`（0 error/warning/info）**
- `flutter test`：**`All tests passed!` — 49 个用例全绿**（乐理 38：双向谱位/加线/音分/等音/采样命名/几何；音频 11：YIN 合成正弦 5 频点 + 静音/噪声 + onset 事件序列 5）
- `flutter build apk --debug`：成功，产物 `build/app/outputs/flutter-apk/app-debug.apk`（约 7x MB，含 88 键采样）
