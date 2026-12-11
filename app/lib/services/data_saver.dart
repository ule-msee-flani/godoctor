import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Data saver": my camera starts off in consultations (I can still switch
/// it on), and the doctor's camera preference defaults to off. Stored on
/// this device only.
final dataSaverProvider = StateNotifierProvider<DataSaver, bool>(
  (ref) => DataSaver(),
);

class DataSaver extends StateNotifier<bool> {
  DataSaver() : super(false) {
    _load();
  }

  static const _key = 'data_saver';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) state = prefs.getBool(_key) ?? false;
    } catch (_) {
      // No storage (private window, tests): keep the default.
    }
  }

  Future<void> set(bool on) async {
    state = on;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, on);
    } catch (_) {}
  }
}

/// The most mobile data a consultation can use, for the waiting room hint
/// (calls send less when the network is slow). A camera sends at most
/// 600 kbps (CallRoom): with its voice and the network's overhead about
/// 5 MB a minute. With Data saver it sends 220 kbps (2 MB a minute) and
/// takes at most 300 kbps (2.6 MB). A voice alone is about 0.25 MB a minute.
String estimateCallData({
  required bool myVideo,
  required bool theirVideo,
  bool lowData = false,
}) {
  const minutes = 10;
  final sent = myVideo ? (lowData ? 2.0 : 5.0) : 0.25;
  final received = theirVideo ? (lowData ? 2.6 : 5.0) : 0.25;
  final mb = ((sent + received) * minutes).round();
  return 'Up to $mb MB for 10 minutes';
}
