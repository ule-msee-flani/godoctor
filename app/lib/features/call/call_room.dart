import 'dart:async';
import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../data/providers/repository_providers.dart';
import '../../data/repositories/call_repository.dart';
import '../../services/data_saver.dart';
import 'active_call.dart';

/// Where the live connection is.
enum CallLink {
  /// Not started yet.
  idle,
  connecting,
  live,

  /// Lost the network for a moment; LiveKit is getting it back.
  reconnecting,

  /// Not connected; see [CallRoom.problem].
  lost,

  /// Video calling isn't set up on the server: the call keeps its preview
  /// look (photos, no camera).
  preview,
}

/// One person's connection to a consultation's video call (LiveKit): joins
/// the room, publishes the camera and microphone as asked, and tells the
/// call screen whose video to show.
class CallRoom extends ChangeNotifier {
  CallRoom({
    required this.consultationId,
    required this.otherRole,
    required this._pass,
    this._mic = true,
    bool camera = true,
    this._speaker = true,
    this.lowData = false,
    this.canUseCamera = true,
  }) : _camera = camera && canUseCamera;

  final String consultationId;

  /// Whose picture fills the screen: 'doctor' or 'patient'.
  final String otherRole;

  /// Data saver: send a smaller picture and ask for a smaller one.
  final bool lowData;

  /// Family members listen in: microphone only.
  final bool canUseCamera;

  final Future<CallPass?> Function(String consultationId) _pass;

  bool _mic;
  bool _camera;
  bool _speaker;
  bool? _speakerSet;
  bool _back = false;
  lk.VideoParameters _video = _sharp;

  lk.Room? _room;
  lk.EventsListener<lk.RoomEvent>? _events;
  Future<void> _devices = Future.value();
  Timer? _retryTimer;
  int _attempts = 0;
  bool _retryable = true;
  bool _disposed = false;

  CallLink link = CallLink.idle;

  /// Why the call isn't connected, for the person, when [link] is lost.
  String? problem;

  /// The camera or microphone couldn't start (permission refused).
  String? deviceProblem;

  bool get isLive => link == CallLink.live || link == CallLink.reconnecting;

  bool get canRetry => link == CallLink.lost && _retryable;

  /// The browser is holding back the sound until the person taps (Safari).
  bool get needsSoundTap {
    final room = _room;
    return room != null && isLive && !room.canPlaybackAudio;
  }

  /// The person this call is with, once they're connected.
  lk.RemoteParticipant? get other {
    final room = _room;
    if (room == null) return null;
    lk.RemoteParticipant? anyone;
    for (final p in room.remoteParticipants.values) {
      final role = _roleOf(p);
      if (role == otherRole) return p;
      if (role != 'family') anyone ??= p;
    }
    return anyone;
  }

  /// The other person's camera, while it's on.
  lk.VideoTrack? get otherVideo {
    final p = other;
    if (p == null) return null;
    for (final pub in p.videoTrackPublications) {
      final track = pub.track;
      if (pub.source == lk.TrackSource.camera && !pub.muted && track != null) {
        return track;
      }
    }
    return null;
  }

  /// My own camera, while it's on.
  lk.VideoTrack? get selfVideo {
    final me = _room?.localParticipant;
    if (me == null) return null;
    for (final pub in me.videoTrackPublications) {
      final track = pub.track;
      if (pub.source == lk.TrackSource.camera && !pub.muted && track != null) {
        return track;
      }
    }
    return null;
  }

  /// They're connected but their camera is off.
  bool get otherCameraOff => isLive && other != null && otherVideo == null;

  /// LiveKit rates my connection as poor right now.
  bool get myLinkWeak =>
      link == CallLink.live &&
      _room?.localParticipant?.connectionQuality == lk.ConnectionQuality.poor;

  /// LiveKit rates the other person's connection as poor right now.
  bool get otherLinkWeak =>
      link == CallLink.live &&
      other?.connectionQuality == lk.ConnectionQuality.poor;

  /// My connection as 0 (lost) to 3 (excellent) bars; null before LiveKit
  /// has measured it.
  int? get signal => !isLive
      ? null
      : switch (_room?.localParticipant?.connectionQuality) {
          lk.ConnectionQuality.excellent => 3,
          lk.ConnectionQuality.good => 2,
          lk.ConnectionQuality.poor => 1,
          lk.ConnectionQuality.lost => 0,
          _ => null,
        };

  bool get otherSpeaking => isLive && (other?.isSpeaking ?? false);

  bool get selfSpeaking =>
      isLive && (_room?.localParticipant?.isSpeaking ?? false);

  /// They're connected with their microphone off.
  bool get otherMuted {
    final p = other;
    return isLive && p != null && !p.isMicrophoneEnabled();
  }

  /// The back camera is in use (front by default).
  bool get facingBack => _back;

  /// My camera is on and can be switched.
  bool get canFlip => isLive && canUseCamera && selfVideo != null;

  /// The other person's video filling its box, or null without one.
  Widget? otherVideoView() {
    final track = otherVideo;
    if (track == null) return null;
    return lk.VideoTrackRenderer(
      track,
      key: ObjectKey(track),
      fit: lk.VideoViewFit.cover,
    );
  }

  /// My camera for the self-view (the front camera mirrored, as in a
  /// mirror; the back camera as it is), or null.
  Widget? selfVideoView() {
    final track = selfVideo;
    if (track == null) return null;
    return lk.VideoTrackRenderer(
      track,
      // A new view after switching cameras, so the mirroring follows.
      key: ValueKey('${identityHashCode(track)}-$_back'),
      fit: lk.VideoViewFit.cover,
    );
  }

  static String? _roleOf(lk.Participant p) {
    try {
      final data = jsonDecode(p.metadata ?? '');
      return data is Map ? data['role'] as String? : null;
    } catch (_) {
      return null;
    }
  }

  /// The camera: 540p at 20 frames a second, sent with 360p and 180p copies.
  /// WebRTC lowers the picture by itself when the network can't carry it,
  /// and each viewer gets the sharpest copy their own connection allows, so
  /// a weak network falls back to a smaller copy instead of freezing, and
  /// the top copy only costs data when there's room for it (at most about
  /// 5 MB a minute, see estimateCallData).
  static const _sharp = lk.VideoParameters(
    dimensions: lk.VideoDimensionsPresets.h540_169,
    encoding: lk.VideoEncoding(maxBitrate: 600 * 1000, maxFramerate: 20),
  );
  static const _sharpCopies = [
    lk.VideoParameters(
      dimensions: lk.VideoDimensionsPresets.h180_169,
      encoding: lk.VideoEncoding(maxBitrate: 100 * 1000, maxFramerate: 15),
    ),
    lk.VideoParameters(
      dimensions: lk.VideoDimensionsPresets.h360_169,
      encoding: lk.VideoEncoding(maxBitrate: 300 * 1000, maxFramerate: 20),
    ),
  ];

  /// Data saver: 360p at 15 frames with a 180p copy, at most about 2 MB a
  /// minute.
  static const _saver = lk.VideoParameters(
    dimensions: lk.VideoDimensionsPresets.h360_169,
    encoding: lk.VideoEncoding(maxBitrate: 220 * 1000, maxFramerate: 15),
  );
  static const _saverCopies = [
    lk.VideoParameters(
      dimensions: lk.VideoDimensionsPresets.h180_169,
      encoding: lk.VideoEncoding(maxBitrate: 80 * 1000, maxFramerate: 12),
    ),
  ];

  /// WebRTC's options can only be set before it starts, once per app run.
  static Future<void>? _sdkReady;
  static Future<void> _initSdk() =>
      _sdkReady ??= lk.LiveKitClient.initialize().catchError((Object _) {});

  /// Join the call (does nothing while joining or joined).
  Future<void> connect() async {
    if (_disposed || _room != null || link == CallLink.connecting) return;
    _retryTimer?.cancel();
    problem = null;
    _set(CallLink.connecting);

    final CallPass? pass;
    try {
      pass = await _pass(consultationId);
    } on CallRefused catch (e) {
      _fail(e.message, retry: false);
      return;
    } catch (_) {
      _fail('No connection. Check your internet.', retry: true);
      return;
    }
    if (_disposed) return;
    if (pass == null) {
      _set(CallLink.preview);
      return;
    }

    // The size goes to the camera and the bit rate to the encoder: LiveKit
    // takes the encoder's limits from the publish options only.
    final video = _video = lowData ? _saver : _sharp;
    final room = lk.Room(
      roomOptions: lk.RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultCameraCaptureOptions: _cameraOptions(),
        defaultVideoPublishOptions: lk.VideoPublishOptions(
          videoEncoding: video.encoding,
          videoSimulcastLayers: lowData ? _saverCopies : _sharpCopies,
        ),
      ),
    );
    try {
      await _initSdk();
      await room.connect(pass.url, pass.token);
    } catch (_) {
      await room.dispose();
      if (!_disposed) {
        _fail('Could not reach the call. Check your internet.', retry: true);
      }
      return;
    }
    if (_disposed) {
      unawaited(_close(room, null));
      return;
    }
    _room = room;
    _events = room.createListener()
      ..on<lk.RoomReconnectingEvent>((_) => _set(CallLink.reconnecting))
      ..on<lk.RoomReconnectedEvent>((_) => _set(CallLink.live))
      ..on<lk.RoomDisconnectedEvent>(_disconnected)
      ..on<lk.TrackSubscribedEvent>((e) => _limitIncoming(e.publication))
      ..listen((_) => _changed());
    room.addListener(_changed);
    for (final p in room.remoteParticipants.values) {
      p.videoTrackPublications.forEach(_limitIncoming);
    }
    _attempts = 0;
    _set(CallLink.live);
    _queueDevices();
  }

  /// Data saver: ask for the other camera's 360p copy at most.
  void _limitIncoming(lk.RemoteTrackPublication pub) {
    if (lowData && pub.source == lk.TrackSource.camera && pub.subscribed) {
      unawaited(pub.setVideoQuality(lk.VideoQuality.MEDIUM));
    }
  }

  /// Try again after the call couldn't connect.
  void retry() {
    _attempts = 0;
    unawaited(connect());
  }

  /// The call buttons changed.
  void apply({bool? mic, bool? camera, bool? speaker}) {
    final changed =
        (mic != null && mic != _mic) ||
        (camera != null && camera != _camera) ||
        (speaker != null && speaker != _speaker);
    if (!changed) return;
    _mic = mic ?? _mic;
    _camera = (camera ?? _camera) && canUseCamera;
    _speaker = speaker ?? _speaker;
    if (_room != null) _queueDevices();
  }

  /// Safari: start the call's sound after a tap.
  Future<void> turnOnSound() async {
    try {
      await _room?.startAudio();
    } catch (_) {}
    _changed();
  }

  /// Switch between the front and back cameras.
  void flipCamera() {
    if (!canFlip) return;
    _back = !_back;
    _changed();
    _devices = _devices.then((_) async {
      final me = _room?.localParticipant;
      if (me == null || _disposed) return;
      lk.LocalVideoTrack? track;
      for (final pub in me.videoTrackPublications) {
        if (pub.source == lk.TrackSource.camera) track = pub.track;
      }
      try {
        await track?.setCameraPosition(
          _back ? lk.CameraPosition.back : lk.CameraPosition.front,
        );
      } catch (_) {
        _back = !_back;
        deviceProblem = 'Could not switch the camera.';
      }
      _changed();
    });
  }

  lk.CameraCaptureOptions _cameraOptions() => lk.CameraCaptureOptions(
    params: _video,
    cameraPosition: _back ? lk.CameraPosition.back : lk.CameraPosition.front,
  );

  /// One device change at a time, in order.
  void _queueDevices() {
    _devices = _devices.then((_) => _applyDevices());
  }

  Future<void> _applyDevices() async {
    final me = _room?.localParticipant;
    if (me == null || _disposed) return;
    var micFailed = false;
    var cameraFailed = false;
    try {
      await me.setMicrophoneEnabled(_mic);
    } catch (_) {
      micFailed = _mic;
    }
    if (canUseCamera) {
      try {
        await me.setCameraEnabled(
          _camera,
          cameraCaptureOptions: _cameraOptions(),
        );
      } catch (_) {
        cameraFailed = _camera;
      }
    }
    if (_speakerSet != _speaker) {
      _speakerSet = _speaker;
      try {
        await lk.AudioManager.instance.setSpeakerOutputPreferred(_speaker);
      } catch (_) {}
    }
    deviceProblem = micFailed && cameraFailed
        ? 'Allow the camera and microphone so they can see and hear you.'
        : micFailed
        ? 'Allow the microphone so they can hear you.'
        : cameraFailed
        ? 'Allow the camera so they can see you.'
        : null;
    _changed();
  }

  void _disconnected(lk.RoomDisconnectedEvent e) {
    if (_disposed) return;
    final room = _room;
    final events = _events;
    _room = null;
    _events = null;
    room?.removeListener(_changed);
    unawaited(_close(null, events).then((_) => room?.dispose()));
    switch (e.reason) {
      case lk.DisconnectReason.clientInitiated:
        _set(CallLink.idle);
      case lk.DisconnectReason.duplicateIdentity:
        _fail('You joined this call on another device.', retry: false);
      case lk.DisconnectReason.roomDeleted ||
          lk.DisconnectReason.participantRemoved:
        _fail('The call was closed.', retry: false);
      default:
        _fail('The connection dropped.', retry: true);
    }
  }

  void _fail(String message, {required bool retry}) {
    problem = message;
    _retryable = retry;
    _set(CallLink.lost);
    // A few quiet retries first; after that the person taps "Try again".
    if (retry && _attempts < 3) {
      _attempts++;
      _retryTimer = Timer(Duration(seconds: 2 * _attempts), connect);
    }
  }

  void _set(CallLink next) {
    link = next;
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  static Future<void> _close(
    lk.Room? room,
    lk.EventsListener<lk.RoomEvent>? events,
  ) async {
    await events?.dispose();
    if (room == null) return;
    try {
      await room.disconnect();
    } catch (_) {}
    await room.dispose();
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    final room = _room;
    final events = _events;
    _room = null;
    _events = null;
    room?.removeListener(_changed);
    unawaited(_close(room, events));
    super.dispose();
  }
}

/// The live connection for the call that's under way: joined once the call
/// screen is showing and (for the patient) the doctor is there, left when
/// the call ends. Follows the call buttons (mute, camera, speaker).
final callRoomProvider = Provider<CallRoom?>((ref) {
  final key = ref.watch(
    activeCallProvider.select(
      (c) => c == null || !c.joined
          ? null
          : (id: c.consultationId, doctor: c.isDoctor),
    ),
  );
  if (key == null) return null;
  final call = ref.read(activeCallProvider)!;
  final room = CallRoom(
    consultationId: key.id,
    otherRole: key.doctor ? 'patient' : 'doctor',
    pass: ref.read(callRepositoryProvider).pass,
    mic: !call.muted,
    camera: !call.cameraOff,
    speaker: call.speakerOn,
    lowData: ref.read(dataSaverProvider),
  );
  ref.listen(activeCallProvider, (_, c) {
    if (c != null && c.consultationId == key.id) {
      room.apply(mic: !c.muted, camera: !c.cameraOff, speaker: c.speakerOn);
    }
  });
  ref.onDispose(room.dispose);
  unawaited(room.connect());
  return room;
});

/// Rebuilds [builder] whenever the call's connection changes.
class CallRoomBuilder extends StatelessWidget {
  const CallRoomBuilder({super.key, required this.room, required this.builder});

  final CallRoom? room;
  final Widget Function(BuildContext context, CallRoom? room) builder;

  @override
  Widget build(BuildContext context) {
    final r = room;
    if (r == null) return builder(context, null);
    return ListenableBuilder(
      listenable: r,
      builder: (context, _) => builder(context, r),
    );
  }
}

/// A short line over the video about the connection ("Connecting…",
/// "Waiting for Dr Jane to connect…", "Try again"), or null when all is well.
Widget? callLinkNotice(CallRoom? room, String otherName) {
  if (room == null) return null;
  return switch (room.link) {
    CallLink.connecting => const _LinkChip(busy: true, text: 'Connecting…'),
    CallLink.reconnecting => const _LinkChip(busy: true, text: 'Reconnecting…'),
    CallLink.lost => _LinkChip(
      icon: LucideIcons.wifiOff,
      text: room.problem ?? 'Not connected.',
      action: room.canRetry ? 'Try again' : null,
      onTap: room.canRetry ? room.retry : null,
    ),
    CallLink.live when room.needsSoundTap => _LinkChip(
      icon: LucideIcons.volume2,
      text: 'Tap to turn on the sound',
      onTap: room.turnOnSound,
    ),
    CallLink.live when room.other == null => _LinkChip(
      busy: true,
      text: 'Waiting for $otherName to connect…',
    ),
    CallLink.live when room.deviceProblem != null => _LinkChip(
      icon: LucideIcons.videoOff,
      text: room.deviceProblem!,
    ),
    CallLink.live when room.myLinkWeak => const _LinkChip(
      icon: LucideIcons.wifiLow,
      text: 'Weak connection. The picture may blur for a while.',
    ),
    CallLink.live when room.otherLinkWeak => _LinkChip(
      icon: LucideIcons.wifiLow,
      text: '$otherName has a weak connection.',
    ),
    _ => null,
  };
}

class _LinkChip extends StatelessWidget {
  const _LinkChip({
    required this.text,
    this.icon,
    this.busy = false,
    this.action,
    this.onTap,
  });

  final String text;
  final IconData? icon;
  final bool busy;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final chip = ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          color: Colors.black.withValues(alpha: 0.4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const SizedBox.square(
                  dimension: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: Colors.white,
                  ),
                )
              else if (icon != null)
                Icon(icon, size: 14, color: Colors.white),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                ),
              ),
              if (action != null) ...[
                const SizedBox(width: 8),
                Text(
                  action!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      child: GestureDetector(onTap: onTap, child: chip),
    );
  }
}
