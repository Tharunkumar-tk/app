import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/prefs_provider.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final notifier = ref.read(prefsProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Processing mode', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          RadioListTile<ProcessingPreference>(
            value: ProcessingPreference.server,
            groupValue: prefs.processing,
            title: const Text('Server (backend) analysis'),
            subtitle: const Text('Uploads/records video and processes on your backend'),
            onChanged: (v) => notifier.setProcessing(v!),
          ),
          RadioListTile<ProcessingPreference>(
            value: ProcessingPreference.offline,
            groupValue: prefs.processing,
            title: const Text('Offline (on-device) analysis'),
            subtitle: const Text('Live pose detection and rep counting on this device'),
            onChanged: (v) => notifier.setProcessing(v!),
          ),
        ],
      ),
    );
  }
}