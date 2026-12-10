import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_client.dart';

/// A pass into a consultation's video call (LiveKit).
class CallPass {
  const CallPass({required this.url, required this.token, required this.role});

  final String url;
  final String token;

  /// 'patient', 'doctor' or 'family'.
  final String role;
}

/// The server said no: not part of this consultation, or it isn't live.
/// Trying again won't help.
class CallRefused implements Exception {
  const CallRefused(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Video calls: the `livekit-token` Edge Function checks that the caller
/// belongs to the consultation and hands back a short-lived pass.
class CallRepository {
  SupabaseClient get _client => SupabaseService.client;

  /// A pass for this consultation's call, or null when video calling isn't
  /// set up on the server yet (the call screen keeps its preview look).
  Future<CallPass?> pass(String consultationId) async {
    try {
      final res = await _client.functions.invoke(
        'livekit-token',
        body: {'consultation_id': consultationId},
      );
      final data = res.data;
      if (data is! Map) throw const FormatException('Unexpected reply');
      return CallPass(
        url: data['url'] as String,
        token: data['token'] as String,
        role: data['role'] as String? ?? '',
      );
    } on FunctionException catch (e) {
      if (e.status == 503) return null;
      final details = e.details;
      final message = details is Map && details['error'] is String
          ? details['error'] as String
          : 'Could not join the call.';
      if (e.status >= 400 && e.status < 500) throw CallRefused(message);
      rethrow;
    }
  }
}
