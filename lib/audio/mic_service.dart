/// 麦克风采集服务：record 封装。
/// 权限申请（permission_handler）→ PCM16 单声道流 → Int16List 帧。
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// 麦克风状态
enum MicStatus { idle, requesting, running, denied, unavailable }

typedef MicFrameHandler = void Function(Int16List frame);

class MicService {
  final AudioRecorder _recorder = AudioRecorder();

  final StreamController<MicStatus> _statusCtrl =
      StreamController<MicStatus>.broadcast();
  Stream<MicStatus> get status => _statusCtrl.stream;
  MicStatus _status = MicStatus.idle;
  MicStatus get currentStatus => _status;

  StreamSubscription<Uint8List>? _sub;
  final int sampleRate;
  final int frameSize;

  MicService({this.sampleRate = 44100, this.frameSize = 2048});

  /// 环形缓冲：把字节流切成固定长度帧
  final BytesBuilder _pending = BytesBuilder(copy: true);

  Future<bool> requestPermission() async {
    _setStatus(MicStatus.requesting);
    final status = await Permission.microphone.request();
    if (status.isGranted || status.isLimited) {
      _setStatus(MicStatus.idle);
      return true;
    }
    _setStatus(MicStatus.denied);
    return false;
  }

  /// 开始采集。失败（无权限/设备不可用）返回 false。
  Future<bool> start(MicFrameHandler onFrame) async {
    if (_status == MicStatus.running) return true;
    try {
      final granted = await requestPermission();
      if (!granted) return false;

      final stream = await _recorder.startStream(RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: 1,
        autoGain: false,
        echoCancel: false,
        noiseSuppress: false,
      ));

      _sub = stream.listen((Uint8List data) {
        _pending.add(data);
        // 每帧 frameSize 个采样 = frameSize*2 字节
        final int bytesPerFrame = frameSize * 2;
        while (_pending.length >= bytesPerFrame) {
          final Uint8List all = _pending.takeBytes();
          onFrame(_toInt16(
              Uint8List.sublistView(all, 0, bytesPerFrame)));
          if (all.length > bytesPerFrame) {
            _pending.add(Uint8List.sublistView(all, bytesPerFrame));
          }
        }
      }, onError: (Object e) {
        _setStatus(MicStatus.unavailable);
      });

      _setStatus(MicStatus.running);
      return true;
    } catch (e) {
      _setStatus(MicStatus.unavailable);
      return false;
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _pending.clear();
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (_) {}
    _setStatus(MicStatus.idle);
  }

  void dispose() {
    stop();
    _statusCtrl.close();
    _recorder.dispose();
  }

  void _setStatus(MicStatus s) {
    _status = s;
    if (!_statusCtrl.isClosed) _statusCtrl.add(s);
  }

  static Int16List _toInt16(Uint8List bytes) {
    final ByteData bd = ByteData.view(bytes.buffer, bytes.offsetInBytes, bytes.length);
    final Int16List out = Int16List(bytes.length ~/ 2);
    for (int i = 0; i < out.length; i++) {
      out[i] = bd.getInt16(i * 2, Endian.little);
    }
    return out;
  }
}

/// Int16 帧的 RMS 能量（0..1）
double frameRms(Int16List frame) {
  if (frame.isEmpty) return 0;
  double sum = 0;
  for (final int s in frame) {
    final double v = s / 32768.0;
    sum += v * v;
  }
  return math.sqrt(sum / frame.length);
}
