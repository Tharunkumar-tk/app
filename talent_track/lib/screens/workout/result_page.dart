import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/process.dart';
import '../../state/gamification_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/config_loader.dart';
import 'consent_and_mode_sheet.dart';
import 'record_video_page.dart';
import 'upload_video_flow.dart';

class ResultPage extends ConsumerStatefulWidget {
  final ProcessResponse response;
  const ResultPage({super.key, required this.response});

  @override
  ConsumerState<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends ConsumerState<ResultPage> {
  VideoPlayerController? _vc;

  bool _awarded = false;
  @override
  void initState() {
    super.initState();
    final path = widget.response.annotatedVideoUrl;
    if (!_awarded) {
      // Award default coins/XP on completion
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_awarded) {
          ref.read(gamificationProvider.notifier).award(coins: 5, xp: 10);
          setState(() => _awarded = true);
        }
      });
    }
    // Challenge progress and badge unlock
    final current = ref.read(gamificationProvider).currentChallengeId;
    if (current != null) {
      ref.read(gamificationProvider.notifier).incChallengeProgress(current);
      final attempts = ref.read(gamificationProvider).challengeProgress[current] ?? 0;
      ConfigLoader.loadBadges().then((all) {
        final forChallenge = all.where((b) => b.challengeId == current);
        for (final b in forChallenge) {
          if (b.type == 'milestone' && attempts == 1) {
            ref.read(gamificationProvider.notifier).unlockBadge(b.id, coins: b.coins, xp: b.xp);
          }
          if (b.type == 'mastery' && attempts == 5) {
            ref.read(gamificationProvider.notifier).unlockBadge(b.id, coins: b.coins, xp: b.xp);
          }
        }
      });
      ref.read(gamificationProvider.notifier).setCurrentChallenge(null);
    }
    if (path.startsWith('http')) {
      _vc = VideoPlayerController.networkUrl(Uri.parse(path))
        ..initialize().then((_) { setState(() {}); _vc!.setLooping(true); _vc!.play(); });
    } else if (File(path).existsSync()) {
      _vc = VideoPlayerController.file(File(path))
        ..initialize().then((_) { setState(() {}); _vc!.setLooping(true); _vc!.play(); });
    }
  }

  @override
  void dispose() {
    _vc?.dispose();
    super.dispose();
  }

  Future<Widget> _buildCsvSnippet(String urlOrPath) async {
    String content;
    try {
      if (urlOrPath.startsWith('http')) {
        final res = await http.get(Uri.parse(urlOrPath));
        content = res.statusCode == 200 ? res.body : 'Unable to fetch CSV';
      } else {
        content = await File(urlOrPath).readAsString();
      }
    } catch (_) {
      content = 'CSV unavailable';
    }
    final preview = content.split('\n').take(4).join('\n');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)]),
      child: Text(preview, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
    );
  }

  Uri _toUri(String s) {
    if (s.startsWith('http')) return Uri.parse(s);
    // treat as file path
    return Uri.file(s);
  }

  Future<void> _openUrlOrFile(String s) async {
    final uri = _toUri(s);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open file/URL')));
    }
  }

  void _redoWorkout() {
    final activity = widget.response.summary.activity;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => ConsentAndModeSheet(onChoose: (mode) {
        Navigator.of(context).pop();
        if (mode == 'record') {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordVideoPage(activity: activity)));
        } else {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => UploadVideoFlow(activity: activity)));
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.response.summary;
    return Scaffold(
      appBar: AppBar(title: const Text('Result')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_vc != null && _vc!.value.isInitialized)
              AspectRatio(aspectRatio: _vc!.value.aspectRatio, child: VideoPlayer(_vc!))
            else
              const Placeholder(fallbackHeight: 180),
            const SizedBox(height: 12),
            Text('Activity: ${s.activity}'),
            Text('Total reps: ${s.totalReps}  |  Correct reps: ${s.correctReps}  |  Accuracy: ${s.accuracyPct.toStringAsFixed(1)}%'),
            Text('Duration: ${s.durationSec}s'),
            const SizedBox(height: 12),
            const Text('CSV snippet:'),
            FutureBuilder<Widget>(
              future: _buildCsvSnippet(widget.response.csvUrl),
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(height: 40, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                  );
                }
                return snap.data ?? const SizedBox.shrink();
              },
            ),
            const SizedBox(height: 12),
            if (widget.response.warnings.isNotEmpty) ...[
              const Text('Detection notes:', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(12), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)]),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: widget.response.warnings.map((w) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('• '), Expanded(child: Text(w)),
                    ]),
                  )).toList(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Gamification summary (defaults)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFF3E5F5), borderRadius: BorderRadius.circular(12)),
              child: const Text('+10 XP, +5 coins awarded'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openUrlOrFile(widget.response.csvUrl),
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Download CSV'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openUrlOrFile(widget.response.annotatedVideoUrl),
                    icon: const Icon(Icons.play_circle_outline),
                    label: const Text('Open Video'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _redoWorkout,
                    icon: const Icon(Icons.replay_outlined),
                    label: const Text('Redo workout'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      final msg = 'Activity: ${s.activity}\nReps: ${s.totalReps} (correct: ${s.correctReps})\nAccuracy: ${s.accuracyPct.toStringAsFixed(1)}%\nDuration: ${s.durationSec}s\nCSV: ${widget.response.csvUrl}\nVideo: ${widget.response.annotatedVideoUrl}';
                      Share.share(msg, subject: 'Workout result - ${s.activity}');
                    },
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Share'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}