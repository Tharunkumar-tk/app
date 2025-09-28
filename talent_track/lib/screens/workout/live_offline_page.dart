import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/process.dart';
import '../../services/process_service.dart';

class LiveOfflinePage extends StatefulWidget {
  final String activity;
  const LiveOfflinePage({super.key, required this.activity});

  @override
  State<LiveOfflinePage> createState() => _LiveOfflinePageState();
}

class _LiveOfflinePageState extends State<LiveOfflinePage> {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  late final PoseDetector _detector;
  bool _running = false;
  bool _analyzing = false;
  int _frameCount = 0;
  final _reps = <Map<String, dynamic>>[];
  final List<img.Image> _gifFrames = [];
  String? _lastGifPath;

  // Simple state for activities
  String _state = 'idle';
  double _currentAngle = 180;
  double? _dipStart;
  double _minAngle = 180;

  @override
  void initState() {
    super.initState();
    _detector = PoseDetector(options: PoseDetectorOptions(mode: PoseDetectionMode.stream));
    _init();
  }

  Future<void> _init() async {
    _cameras = await availableCameras();
    if (_cameras!.isNotEmpty) {
      _controller = CameraController(_cameras!.first, ResolutionPreset.medium, enableAudio: false);
      await _controller!.initialize();
      await _controller!.startImageStream(_onImage);
      setState(() { _running = true; });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _detector.close();
    super.dispose();
  }

  // Utilities
  double _angle(Offset a, Offset b, Offset c) {
    final ba = Offset(a.dx - b.dx, a.dy - b.dy);
    final bc = Offset(c.dx - b.dx, c.dy - b.dy);
    final denom = (ba.distance * bc.distance) + 1e-9;
    final cosang = (ba.dx * bc.dx + ba.dy * bc.dy) / denom;
    final clamped = cosang.clamp(-1.0, 1.0);
    return math.acos(clamped) * 180 / math.pi;
  }

  Offset _lm(PoseLandmarkType t, Pose p, double w, double h) {
    final lm = p.landmarks[t]!;
    return Offset(lm.x * w, lm.y * h);
  }

  void _countPushup(Pose pose, double t, double w, double h) {
    final ls = _lm(PoseLandmarkType.leftShoulder, pose, w, h);
    final le = _lm(PoseLandmarkType.leftElbow, pose, w, h);
    final lw = _lm(PoseLandmarkType.leftWrist, pose, w, h);
    final rs = _lm(PoseLandmarkType.rightShoulder, pose, w, h);
    final re = _lm(PoseLandmarkType.rightElbow, pose, w, h);
    final rw = _lm(PoseLandmarkType.rightWrist, pose, w, h);
    final angL = _angle(ls, le, lw);
    final angR = _angle(rs, re, rw);
    final elbow = (angL + angR) / 2;
    _currentAngle = elbow;
    // down/up threshold
    const downAngle = 75.0;
    const upAngle = 110.0;
    if (_state == 'idle' && elbow <= downAngle) {
      _state = 'down';
      _dipStart = t;
      _minAngle = elbow;
    } else if (_state == 'down' && elbow >= upAngle) {
      _state = 'idle';
      if (_dipStart != null) {
        final dur = t - _dipStart!;
        final correct = (_minAngle <= downAngle) && (dur >= 0.2);
        _reps.add({
          'count': _reps.length + 1,
          'down_time': _dipStart!.toStringAsFixed(3),
          'up_time': t.toStringAsFixed(3),
          'dip_duration_sec': dur.toStringAsFixed(3),
          'min_angle': _minAngle.toStringAsFixed(2),
          'correct': correct,
          'activity': 'pushup',
          'timestamp': t.toStringAsFixed(3),
          'notes': ''
        });
        _dipStart = null;
      }
    } else if (_state == 'down') {
      _minAngle = math.min(_minAngle, elbow);
    }
  }

  void _countSitup(Pose pose, double t, double w, double h) {
    // Use elbow angle change heuristic similar to backend
    final ls = _lm(PoseLandmarkType.leftShoulder, pose, w, h);
    final le = _lm(PoseLandmarkType.leftElbow, pose, w, h);
    final lw = _lm(PoseLandmarkType.leftWrist, pose, w, h);
    final rs = _lm(PoseLandmarkType.rightShoulder, pose, w, h);
    final re = _lm(PoseLandmarkType.rightElbow, pose, w, h);
    final rw = _lm(PoseLandmarkType.rightWrist, pose, w, h);
    final angL = _angle(ls, le, lw);
    final angR = _angle(rs, re, rw);
    final elbow = (angL + angR) / 2;
    _currentAngle = elbow;
    const minChange = 15.0;
    if (_state == 'idle') {
      _state = 'up';
      _minAngle = elbow;
    }
    if (_state == 'up' && (_minAngle - elbow) >= minChange) {
      _state = 'down';
      _dipStart = t;
      _minAngle = elbow;
    } else if (_state == 'down' && (elbow - _minAngle) >= minChange) {
      _state = 'up';
      _reps.add({
        'count': _reps.length + 1,
        'down_time': _dipStart?.toStringAsFixed(3) ?? '0',
        'up_time': t.toStringAsFixed(3),
        'dip_duration_sec': '0',
        'min_angle': '0',
        'correct': true,
        'activity': 'situp',
        'timestamp': t.toStringAsFixed(3),
        'notes': ''
      });
      _dipStart = null;
      _minAngle = elbow;
    }
  }

  void _countPullup(Pose pose, double t, double w, double h) {
    final ls = _lm(PoseLandmarkType.leftShoulder, pose, w, h);
    final le = _lm(PoseLandmarkType.leftElbow, pose, w, h);
    final lw = _lm(PoseLandmarkType.leftWrist, pose, w, h);
    final rs = _lm(PoseLandmarkType.rightShoulder, pose, w, h);
    final re = _lm(PoseLandmarkType.rightElbow, pose, w, h);
    final rw = _lm(PoseLandmarkType.rightWrist, pose, w, h);
    final nose = _lm(PoseLandmarkType.nose, pose, w, h);
    final angL = _angle(ls, le, lw);
    final angR = _angle(rs, re, rw);
    final elbow = (angL + angR) / 2;
    _currentAngle = elbow;
    const bottomAngle = 160.0;
    if (_state == 'idle') {
      _state = 'waiting';
      _minAngle = elbow;
    }
    if (_state == 'waiting' && nose.dy < (h * 0.5)) { // head up relative heuristic
      _state = 'up';
      _dipStart = t;
      _minAngle = elbow;
    } else if (_state == 'up' && elbow > bottomAngle && nose.dy >= (h * 0.5)) {
      final dur = t - (_dipStart ?? t);
      _reps.add({
        'count': _reps.length + 1,
        'up_time': (_dipStart ?? 0).toStringAsFixed(2),
        'down_time': t.toStringAsFixed(2),
        'dip_duration_sec': dur.toStringAsFixed(2),
        'min_angle': elbow.toStringAsFixed(2),
        'correct': dur >= 0.1,
        'activity': 'pullup',
        'timestamp': t.toStringAsFixed(2),
        'notes': ''
      });
      _state = 'waiting';
      _dipStart = null;
    }
  }

  void _countVerticalJump(Pose pose, double t, double w, double h) {
    final lh = _lm(PoseLandmarkType.leftHip, pose, w, h);
    final rh = _lm(PoseLandmarkType.rightHip, pose, w, h);
    final mid = (lh.dy + rh.dy) / 2;
    if (_state == 'idle') {
      _state = 'baseline';
      _minAngle = mid; // reuse variable for baseline
    }
    if (_state == 'baseline' && mid < _minAngle - 20) {
      _state = 'in_air';
      _dipStart = mid;
    } else if (_state == 'in_air' && mid >= _minAngle - 5) {
      _state = 'baseline';
      final jumpPx = (_dipStart ?? mid) - mid;
      _reps.add({
        'count': _reps.length + 1,
        'down_time': '0',
        'up_time': t.toStringAsFixed(2),
        'dip_duration_sec': '0',
        'min_angle': '0',
        'correct': true,
        'activity': 'verticaljump',
        'timestamp': t.toStringAsFixed(2),
        'notes': 'jump_height_px=${jumpPx.toStringAsFixed(1)}'
      });
    }
  }

  void _countShuttleRun(Pose pose, double t, double w, double h) {
    final ax = [
      _lm(PoseLandmarkType.leftAnkle, pose, w, h).dx,
      _lm(PoseLandmarkType.rightAnkle, pose, w, h).dx,
      _lm(PoseLandmarkType.leftFootIndex, pose, w, h).dx,
      _lm(PoseLandmarkType.rightFootIndex, pose, w, h).dx,
    ];
    final x = ax.reduce((a, b) => a + b) / ax.length;
    // simple left-right oscillation heuristic
    if (_state == 'idle') {
      _state = 'right';
      _minAngle = x; // reuse var
    }
    if (_state == 'right' && x < _minAngle - 15) {
      _state = 'left';
      _minAngle = x;
      _reps.add({ 'count': _reps.length + 1, 'down_time': '0', 'up_time': t.toStringAsFixed(2), 'dip_duration_sec': '0', 'min_angle': '0', 'correct': true, 'activity': 'shuttlerun', 'timestamp': t.toStringAsFixed(2), 'notes': '' });
    } else if (_state == 'left' && x > _minAngle + 15) {
      _state = 'right';
      _minAngle = x;
      _reps.add({ 'count': _reps.length + 1, 'down_time': '0', 'up_time': t.toStringAsFixed(2), 'dip_duration_sec': '0', 'min_angle': '0', 'correct': true, 'activity': 'shuttlerun', 'timestamp': t.toStringAsFixed(2), 'notes': '' });
    }
  }

  void _maybeAddGifFrame(Pose pose, double w, double h) {
    // Build a simple 320x240 frame with skeleton overlay
    if (_gifFrames.length >= 60) return; // cap frames
    final gw = 320, gh = 240;
    final sx = gw / w, sy = gh / h;
    final frame = img.Image(width: gw, height: gh);
    img.fill(frame, img.getColor(0, 0, 0));
    // define connections (subset)
    List<(PoseLandmarkType, PoseLandmarkType)> cons = [
      (PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder),
      (PoseLandmarkType.leftHip, PoseLandmarkType.rightHip),
      (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow),
      (PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist),
      (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow),
      (PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist),
      (PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee),
      (PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle),
      (PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee),
      (PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle),
    ];
    int white = img.getColor(255,255,255);
    for (final c in cons) {
      final a = pose.landmarks[c.$1];
      final b = pose.landmarks[c.$2];
      if (a != null && b != null) {
        final x1 = (a.x * w * sx).toInt();
        final y1 = (a.y * h * sy).toInt();
        final x2 = (b.x * w * sx).toInt();
        final y2 = (b.y * h * sy).toInt();
        img.drawLine(frame, x1, y1, x2, y2, color: white);
      }
    }
    // joints
    for (final lm in pose.landmarks.values) {
      final x = (lm.x * w * sx).toInt();
      final y = (lm.y * h * sy).toInt();
      img.drawCircle(frame, x, y, 2, color: img.getColor(255, 200, 0));
    }
    _gifFrames.add(frame);
  }

  Future<String?> _saveGif() async {
    if (_gifFrames.isEmpty) return null;
    final encoder = img.GifEncoder()
      ..repeat = 0
      ..delay = 6; // ~60ms per frame
    final gif = encoder.encodeAnimation(_gifFrames);
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/live_debug_${DateTime.now().millisecondsSinceEpoch}.gif';
    final file = File(path);
    await file.writeAsBytes(gif);
    setState(() { _lastGifPath = path; });
    return path;
  }

  Future<void> _onImage(CameraImage image) async {
    if (_analyzing || !_running) return;
    _analyzing = true;
    _frameCount++;
    // throttle
    if (_frameCount % 2 == 1) { _analyzing = false; return; }
    final w = image.width.toDouble();
    final h = image.height.toDouble();
    final t = _frameCount / 30.0; // rough seconds

    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) { allBytes.putUint8List(plane.bytes); }
    final bytes = allBytes.done().buffer.asUint8List();
    final Size size = Size(image.width.toDouble(), image.height.toDouble());
    final imageRotation = _controller!.description.sensorOrientation;

    final inputImageFormat = InputImageFormatValue.fromRawValue(image.format.raw) ?? InputImageFormat.nv21;
    final planeData = image.planes.map((Plane plane) {
      return InputImagePlaneMetadata(bytesPerRow: plane.bytesPerRow, height: plane.height, width: plane.width);
    }).toList();

    final inputImageData = InputImageData(
      size: size,
      imageRotation: InputImageRotationValue.fromRawValue(imageRotation) ?? InputImageRotation.rotation0deg,
      inputImageFormat: inputImageFormat,
      planeData: planeData,
    );

    final inputImage = InputImage.fromBytes(bytes: bytes, inputImageData: inputImageData);
    try {
      final poses = await _detector.processImage(inputImage);
      if (poses.isNotEmpty) {
        final pose = poses.first;
        final act = widget.activity.toLowerCase();
        if (act.contains('push')) _countPushup(pose, t, w, h);
        else if (act.contains('pull')) _countPullup(pose, t, w, h);
        else if (act.contains('jump')) _countVerticalJump(pose, t, w, h);
        else if (act.contains('shuttle') || act.contains('run')) _countShuttleRun(pose, t, w, h);
        else if (act.contains('sit')) _countSitup(pose, t, w, h);
        if (_frameCount % 5 == 0) {
          _maybeAddGifFrame(pose, w, h);
        }
      }
    } catch (_) {}
    _analyzing = false;
  }

  List<String> _buildWarnings() {
    final warnings = <String>[];
    final durationSec = _frameCount / 30.0;
    if (durationSec > 0) {
      final fps = _frameCount / durationSec;
      if (fps < 15) warnings.add('Low FPS during capture (<15fps). Results may be less accurate.');
    }
    if (_reps.isEmpty) warnings.add('No reps detected. Ensure full body is in frame and lighting is good.');
    return warnings;
  }

  Future<void> _finish() async {
    // Write CSV into temp file
    final tmp = File('.live_${widget.activity.toLowerCase().replaceAll(' ', '_')}.csv');
    final sb = StringBuffer()
      ..writeln('count,down_time,up_time,dip_duration_sec,min_angle,correct,activity,timestamp,notes');
    for (final r in _reps) {
      sb.writeln('${r['count']},${r['down_time']},${r['up_time']},${r['dip_duration_sec']},${r['min_angle']},${r['correct']},${r['activity']},${r['timestamp']},${r['notes']}');
    }
    await tmp.writeAsString(sb.toString());
    final summary = ProcessSummary(
      activity: widget.activity,
      totalReps: _reps.length,
      correctReps: _reps.where((e) => e['correct'] == true).length,
      accuracyPct: _reps.isEmpty ? 0.0 : (_reps.where((e) => e['correct'] == true).length / _reps.length * 100.0),
      durationSec: _frameCount / 30.0,
    );
    final resp = ProcessResponse(
      annotatedVideoUrl: '', // no annotated video in offline live mode
      csvUrl: tmp.path,
      summary: summary,
      warnings: _buildWarnings(),
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ResultPage(response: resp)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Live (offline) - ${widget.activity}')),
      body: !_running || _controller == null || !_controller!.value.isInitialized
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                CameraPreview(_controller!),
                Positioned(
                  left: 16, right: 16, bottom: 16,
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(12)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Reps: ${_reps.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text('Angle: ${_currentAngle.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white70)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(onPressed: _finish, child: const Text('Finish')),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () async {
                          final p = await _saveGif();
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(p == null ? 'No frames to save' : 'Saved GIF to $p')),
                          );
                        },
                        child: const Text('Save GIF'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _lastGifPath == null ? null : () { Share.shareXFiles([XFile(_lastGifPath!)], text: 'Live debug GIF - ${widget.activity}'); },
                        child: const Text('Share GIF'),
                      ),
                    ],
                  ),
                )
              ],
            ),
    );
  }
}
