import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:godoctor_app/data/providers/auth_providers.dart';
import 'package:godoctor_app/data/providers/repository_providers.dart';
import 'package:godoctor_app/data/repositories/call_repository.dart';
import 'package:godoctor_app/features/call/active_call.dart';
import 'package:godoctor_app/features/call/call_room.dart';

import 'support/fakes.dart';

CallRoom _room(Future<CallPass?> Function(String) pass) =>
    CallRoom(consultationId: 'c1', otherRole: 'doctor', pass: pass);

void main() {
  test('without video calling set up, the call stays a preview', () async {
    final room = _room((_) async => null);
    addTearDown(room.dispose);
    await room.connect();
    expect(room.link, CallLink.preview);
    expect(room.isLive, isFalse);
    expect(callLinkNotice(room, 'Dr Jane'), isNull);
  });

  test('a refusal is shown and not retried', () async {
    final room = _room(
      (_) async => throw const CallRefused('This consultation is not live.'),
    );
    addTearDown(room.dispose);
    await room.connect();
    expect(room.link, CallLink.lost);
    expect(room.problem, 'This consultation is not live.');
    expect(room.canRetry, isFalse);
  });

  testWidgets('no internet: it tries again by itself, then stops when left', (
    tester,
  ) async {
    var tries = 0;
    final room = _room((_) async {
      tries++;
      throw Exception('offline');
    });
    await room.connect();
    expect(room.link, CallLink.lost);
    expect(room.canRetry, isTrue);
    expect(tries, 1);

    await tester.pump(const Duration(seconds: 2));
    expect(tries, 2);

    room.dispose();
    await tester.pump(const Duration(seconds: 10));
    expect(tries, 2);
  });

  test(
    'the call connects once the doctor is there and leaves when it ends',
    () {
      final calls = FakeCalls();
      final container = ProviderContainer(
        overrides: [
          callRepositoryProvider.overrideWithValue(calls),
          currentUserIdProvider.overrideWithValue('p1'),
        ],
      );
      addTearDown(container.dispose);
      final room = container.listen(callRoomProvider, (_, _) {});
      final call = container.read(activeCallProvider.notifier);
      expect(room.read(), isNull);

      // Waiting room: nothing to connect to yet.
      call.showing(
        const ActiveCall(
          consultationId: 'c1',
          isDoctor: false,
          otherName: 'Dr Jane',
          joined: false,
        ),
      );
      expect(room.read(), isNull);
      expect(calls.asked, isEmpty);

      call.markJoined();
      final live = room.read();
      expect(live?.consultationId, 'c1');
      expect(live?.otherRole, 'doctor');
      expect(calls.asked, ['c1']);

      // Minimized, muted: the same connection carries on.
      call
        ..minimize()
        ..toggleMute();
      expect(room.read(), same(live));
      expect(calls.asked, ['c1']);

      call.end('c1');
      expect(room.read(), isNull);
    },
  );
}
