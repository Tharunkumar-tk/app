import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ProcessingPreference { server, offline }

class PrefsState {
  final ProcessingPreference processing;
  const PrefsState({this.processing = ProcessingPreference.server});

  PrefsState copyWith({ProcessingPreference? processing}) =>
      PrefsState(processing: processing ?? this.processing);
}

class PrefsNotifier extends StateNotifier<PrefsState> {
  PrefsNotifier() : super(const PrefsState()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getString('processing_pref');
    if (val == 'offline') {
      state = state.copyWith(processing: ProcessingPreference.offline);
    }
  }

  Future<void> setProcessing(ProcessingPreference pref) async {
    state = state.copyWith(processing: pref);
    final sp = await SharedPreferences.getInstance();
    await sp.setString('processing_pref', pref == ProcessingPreference.offline ? 'offline' : 'server');
  }
}

final prefsProvider = StateNotifierProvider<PrefsNotifier, PrefsState>((ref) => PrefsNotifier());