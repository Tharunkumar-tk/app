import 'dart:io';

import 'package:http/http.dart' as http;
import 'dart:convert';

import '../models/process.dart';
import 'config.dart';

class ProcessService {
  String _normalizeActivity(String name) {
    final n = name.toLowerCase();
    if (n.contains('push')) return 'pushup';
    if (n.contains('pull')) return 'pullup';
    if (n.contains('vertical') || n.contains('jump')) return 'vertical jump';
    if (n.contains('shuttle') || n.contains('run')) return 'shuttle run';
    if (n.contains('sit') && n.contains('up')) return 'situp';
    // fallbacks by muscle group keywords
    if (n.contains('plank') || n.contains('core')) return 'situp';
    if (n.contains('broad')) return 'vertical jump';
    return name; // default to given
  }

  Future<ProcessResponse> processVideo({
    required File videoFile,
    required String activity,
    String mode = 'server',
  }) async {
    final normalized = _normalizeActivity(activity);
    if (mode == 'server') {
      return _processOnServer(videoFile: videoFile, activity: normalized);
    }
    return _processStub(videoFile: videoFile, activity: activity);
  }

  Future<ProcessResponse> _processOnServer({
    required File videoFile,
    required String activity,
  }) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/process');
    final req = http.MultipartRequest('POST', uri)
      ..fields['user_id'] = 'dev'
      ..fields['activity'] = activity
      ..fields['mode'] = 'server'
      ..files.add(await http.MultipartFile.fromPath('file', videoFile.path));

    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) {
      throw Exception('Server processing failed: ${res.statusCode} ${res.body}');
    }
    final data = _parseJson(res.body);
    final summary = ProcessSummary(
      activity: data['summary']['activity'] ?? activity,
      totalReps: (data['summary']['total_reps'] ?? 0) as int,
      correctReps: (data['summary']['correct_reps'] ?? 0) as int,
      accuracyPct: (data['summary']['accuracy_pct'] ?? 0).toDouble(),
      durationSec: (data['summary']['duration_sec'] ?? 0).toDouble(),
    );
    final List<String> warnings = (data['warnings'] as List?)?.map((e) => e.toString()).toList() ?? const [];
    // The backend returns relative URLs (/work/...), prefix with base
    String abs(String rel) {
      if (rel.startsWith('http')) return rel;
      return '${AppConfig.apiBaseUrl}$rel';
    }
    return ProcessResponse(
      annotatedVideoUrl: abs(data['annotated_video_url'] as String),
      csvUrl: abs(data['csv_url'] as String),
      summary: summary,
      warnings: warnings,
    );
  }

  Future<ProcessResponse> _processStub({
    required File videoFile,
    required String activity,
  }) async {
    await Future.delayed(const Duration(seconds: 2));
    final summary = ProcessSummary(
      activity: activity,
      totalReps: 12,
      correctReps: 10,
      accuracyPct: 83.3,
      durationSec: 30.0,
    );
    final csvPath = await _writeStubCsv(activity: activity);
    return ProcessResponse(
      annotatedVideoUrl: videoFile.path,
      csvUrl: csvPath,
      summary: summary,
      warnings: const [],
    );
  }

  Map<String, dynamic> _parseJson(String body) {
    if (body.isEmpty) return {};
    final decoded = jsonDecode(body);
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  Future<String> _writeStubCsv({required String activity}) async {
    final file = File('.temp_${activity.toLowerCase().replaceAll(' ', '_')}.csv');
    final csv = StringBuffer()
      ..writeln('count,down_time,up_time,dip_duration_sec,min_angle,correct,activity,timestamp,notes')
      ..writeln('1,0.2,0.8,0.6,72.0,true,$activity,0.8,OK')
      ..writeln('2,1.0,1.6,0.6,75.0,true,$activity,1.6,OK');
    await file.writeAsString(csv.toString());
    return file.path;
  }
}
