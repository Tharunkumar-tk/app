import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/prefs_provider.dart';

class ConsentAndModeSheet extends StatefulWidget {
  final void Function(String mode) onChoose; // 'record' | 'upload'
  const ConsentAndModeSheet({super.key, required this.onChoose});

  @override
  State<ConsentAndModeSheet> createState() => _ConsentAndModeSheetState();
}

class _ConsentAndModeSheetState extends State<ConsentAndModeSheet> {
  bool accepted = false;
  @override
  Widget build(BuildContext context) {
    return Consumer(builder: (context, ref, _) {
      final pref = ref.watch(prefsProvider).processing;
      final offlinePreferred = pref == ProcessingPreference.offline;
      return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Consent', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text('By proceeding, you allow the app to record or upload video for analysis. Videos may be processed on-device or on a secure server as fallback.'),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFE3F2FD), borderRadius: BorderRadius.circular(12)),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tips for better detection', style: TextStyle(fontWeight: FontWeight.w600)),
                SizedBox(height: 6),
                Text('• Good lighting; avoid backlight.'),
                Text('• Keep full body in frame; side angle for push-up/sit-up; front/side for jumps.'),
                Text('• Stable camera; avoid motion blur.'),
                Text('• Wear contrasting clothes from background.'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Checkbox(value: accepted, onChanged: (v)=> setState(()=> accepted = v ?? false)),
              const Expanded(child: Text('I understand and accept the privacy & processing terms.')),
            ],
          ),
          const SizedBox(height: 12),
          if (!offlinePreferred) ...[
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: accepted ? () => widget.onChoose('record') : null,
                    child: const Text('Record (server)'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: accepted ? () => widget.onChoose('upload') : null,
                    child: const Text('Upload (server)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: accepted ? () => widget.onChoose('live_offline') : null,
              icon: const Icon(Icons.wifi_off_outlined),
              label: Text(offlinePreferred ? 'Live (offline, default)' : 'Live (offline, on-device)'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: accepted ? () => widget.onChoose('upload_offline') : null,
              icon: const Icon(Icons.video_file_outlined),
              label: const Text('Upload (offline, on-device)'),
            ),
          )
        ],
      ),
    );
    });
  }
}
