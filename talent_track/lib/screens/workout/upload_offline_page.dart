import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:image/image.dart' as img;
import 'package:video_thumbnail/video_thumbnail.dart' as vt;
import 'package:video_player/video_player.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/process.dart';
import 'result_page.dart';

class UploadOfflinePage extends StatefulWidget {
  final String activity;
  const UploadOfflinePage({super.key, required this.activity});

  @override
  State<UploadOfflinePage> createState() => _UploadOfflinePageState();
}

class _UploadOfflinePageState extends State<UploadOfflinePage> {
  String? _videoPath;
  bool _processing = false;
  late final PoseDetector _detector;
  int _repCount = 0;
  double _currentAngle = 180;

  // state for counters (same rough heuristics as live)
  String _state = 'idle';
  double? _dipStart;
  double _minAngle = 180;

  @override
  void initState() {
    super.initState();
    _detector = PoseDetector(options: PoseDetectorOptions(mode: PoseDetectionMode.accurate));
  }

  @override
  void dispose() {
    _detector.close();
    super.dispose();
  }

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

  void _countPushup(Pose pose, double t, double w, double h, List<Map<String,dynamic>> reps) {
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
        reps.add({
          'count': reps.length + 1,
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

  void _countSitup(Pose pose, double t, double w, double h, List<Map<String,dynamic>> reps) {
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
      reps.add({
        'count': reps.length + 1,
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

  void _countPullup(Pose pose, double t, double w, double h, List<Map<String,dynamic>> reps) {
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
    if (_state == 'waiting' && nose.dy < (h * 0.5)) {
      _state = 'up';
      _dipStart = t;
      _minAngle = elbow;
    } else if (_state == 'up' && elbow > bottomAngle && nose.dy >= (h * 0.5)) {
      final dur = t - (_dipStart ?? t);
      reps.add({
        'count': reps.length + 1,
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

  void _countVerticalJump(Pose pose, double t, double w, double h, List<Map<String,dynamic>> reps) {
    final lh = _lm(PoseLandmarkType.leftHip, pose, w, h);
    final rh = _lm(PoseLandmarkType.rightHip, pose, w, h);
    final mid = (lh.dy + rh.dy) / 2;
    if (_state == 'idle') {
      _state = 'baseline';
      _minAngle = mid;
    }
    if (_state == 'baseline' && mid < _minAngle - 20) {
      _state = 'in_air';
      _dipStart = mid;
    } else if (_state == 'in_air' && mid >= _minAngle - 5) {
      _state = 'baseline';
      final jumpPx = (_dipStart ?? mid) - mid;
      reps.add({
        'count': reps.length + 1,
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

  void _countShuttleRun(Pose pose, double t, double w, double h, List<Map<String,dynamic>> reps) {
    final ax = [
      _lm(PoseLandmarkType.leftAnkle, pose, w, h).dx,
      _lm(PoseLandmarkType.rightAnkle, pose, w, h).dx,
      _lm(PoseLandmarkType.leftFootIndex, pose, w, h).dx,
      _lm(PoseLandmarkType.rightFootIndex, pose, w, h).dx,
    ];
    final x = ax.reduce((a, b) => a + b) / ax.length;
    if (_state == 'idle') { _state = 'right'; _minAngle = x; }
    if (_state == 'right' && x < _minAngle - 15) { _state = 'left'; _minAngle = x; reps.add({'count': reps.length+1,'down_time':'0','up_time':t.toStringAsFixed(2),'dip_duration_sec':'0','min_angle':'0','correct':true,'activity':'shuttlerun','timestamp':t.toStringAsFixed(2),'notes':''}); }
    else if (_state == 'left' && x > _minAngle + 15) { _state = 'right'; _minAngle = x; reps.add({'count': reps.length+1,'down_time':'0','up_time':t.toStringAsFixed(2),'dip_duration_sec':'0','min_angle':'0','correct':true,'activity':'shuttlerun','timestamp':t.toStringAsFixed(2),'notes':''}); }
  }

  Future<void> _analyze() async {
    final path = _videoPath;
    if (path == null) return;
    setState(() => _processing = true);
    try {
      // Get duration using video_player
      final ctrl = VideoPlayerController.file(File(path));
      await ctrl.initialize();
      final durationMs = ctrl.value.duration.inMilliseconds;
      await ctrl.dispose();

      final reps = <Map<String,dynamic>>[];
      final stepMs = 300; // ~3.3 fps sampling
      for (int t = 0; t <= durationMs; t += stepMs) {
        final thumb = await vt.VideoThumbnail.thumbnailFile(video: path, timeMs: t, quality: 60);
        if (thumb == null) continue;
        final input = InputImage.fromFilePath(thumb);
        final poses = await _detector.processImage(input);
        if (poses.isNotEmpty) {
          final pose = poses.first;
          // determine size from decoded image
          final decoded = img.decodeImage(await File(thumb).readAsBytes());
          if (decoded == null) continue;
          final w = decoded.width.toDouble();
          final h = decoded.height.toDouble();
          final sec = t / 1000.0;
          final act = widget.activity.toLowerCase();
          if (act.contains('push')) _countPushup(pose, sec, w, h, reps);
          else if (act.contains('pull')) _countPullup(pose, sec, w, h, reps);
          else if (act.contains('jump')) _countVerticalJump(pose, sec, w, h, reps);
          else if (act.contains('shuttle') || act.contains('run')) _countShuttleRun(pose, sec, w, h, reps);
          else if (act.contains('sit')) _countSitup(pose, sec, w, h, reps);
        }
      }

      // Build CSV
      final file = File('.upload_offline_${widget.activity.toLowerCase().replaceAll(' ', '_')}.csv');
      final sb = StringBuffer()
        ..writeln('count,down_time,up_time,dip_duration_sec,min_angle,correct,activity,timestamp,notes');
      for (final r in reps) {
        sb.writeln('${r['count']},${r['down_time']},${r['up_time']},${r['dip_duration_sec']},${r['min_angle']},${r['correct']},${r['activity']},${r['timestamp']},${r['notes']}');
      }
      await file.writeAsString(sb.toString());

      final summary = ProcessSummary(
        activity: widget.activity,
        totalReps: reps.length,
        correctReps: reps.where((e) => e['correct'] == true).length,
        accuracyPct: reps.isEmpty ? 0.0 : (reps.where((e) => e['correct'] == true).length / reps.length * 100.0),
        durationSec: durationMs / 1000.0,
      );
      final resp = ProcessResponse(
        annotatedVideoUrl: '',
        csvUrl: file.path,
        summary: summary,
        warnings: reps.isEmpty ? ['No reps detected. Ensure full body in frame and good lighting.'] : const [],
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ResultPage(response: resp)));
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Upload (offline) - ${widget.activity}')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Choose a video to analyze locally (stays on device).'),
            const SizedBox(height: 12),
            Row(children: [
              FilledButton.icon(onPressed: () async {
                final picker = ImagePicker();
                final x = await picker.pickVideo(source: ImageSource.gallery);
                if (x != null) {
                  setState(() => _videoPath = x.path);
                }
              }, icon: const Icon(Icons.video_library), label: const Text('Pick Video')),
              const SizedBox(width: 12),
              if (_videoPath != null) const Icon(Icons.check_circle, color: Colors.green),
            ]),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (_videoPath != null && !_processing) ? _analyze : null,
                child: Text(_processing ? 'Analyzing…' : 'Analyze Offline'),
              ),
            )
          ],
        ),
      ),
    );
  }
}
