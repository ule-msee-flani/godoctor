import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:godoctor_app/core/widgets/video_call_panel.dart';

Future<void> _show(WidgetTester tester, Widget panel) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: panel)));
  await tester.pump();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final _myWindow = find.bySemanticsLabel(RegExp('^Your camera'));

void main() {
  testWidgets('tapping the small window swaps who fills the screen', (
    tester,
  ) async {
    await _show(
      tester,
      const VideoCallPanel(
        otherPartyName: 'Dr Jane Wanjiru',
        remoteCameraOff: true,
        startWithCameraOff: true,
      ),
    );
    expect(find.text('Camera off'), findsOneWidget);
    expect(find.text('Your camera is off'), findsNothing);

    await tester.tap(_myWindow);
    await _settle(tester);
    expect(find.text('Your camera is off'), findsOneWidget);
    expect(find.text('Camera off'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Tap to show them')), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(RegExp('Tap to show them')));
    await _settle(tester);
    expect(find.text('Camera off'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the small window can be dragged to another corner', (
    tester,
  ) async {
    await _show(tester, const VideoCallPanel(otherPartyName: 'Amina'));
    final start = tester.getTopLeft(_myWindow);
    expect(start.dx, greaterThan(200), reason: 'starts top right');

    await tester.drag(_myWindow, const Offset(-300, 500));
    await _settle(tester);
    final end = tester.getTopLeft(_myWindow);
    expect(end.dx, lessThan(40), reason: 'rests on the left');
    expect(end.dy, greaterThan(500), reason: 'rests at the bottom');
    expect(tester.takeException(), isNull);
  });

  testWidgets('switch camera shows while my camera is on', (tester) async {
    var flips = 0;
    var off = false;
    await _show(
      tester,
      StatefulBuilder(
        builder: (context, setState) => VideoCallPanel(
          otherPartyName: 'Amina',
          cameraOff: off,
          onCameraChanged: (v) => setState(() => off = v),
          onFlipCamera: () => flips++,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Switch camera'));
    expect(flips, 1);

    await tester.tap(find.byTooltip('Turn camera off'));
    await tester.pump();
    expect(find.byTooltip('Switch camera'), findsNothing);
  });

  testWidgets('in a live call the buttons fade away and a tap brings them '
      'back', (tester) async {
    await _show(
      tester,
      const VideoCallPanel(
        otherPartyName: 'Amina',
        live: true,
        remoteVideo: ColoredBox(color: Colors.teal),
        onEndCall: _noop,
      ),
    );
    double opacity() => tester
        .widget<AnimatedOpacity>(
          find
              .ancestor(
                of: find.byTooltip('End call'),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        )
        .opacity;

    expect(opacity(), 1);
    await tester.pump(const Duration(seconds: 6));
    await _settle(tester);
    expect(opacity(), 0);

    await tester.tapAt(const Offset(206, 450));
    await _settle(tester);
    expect(opacity(), 1);
  });
}

void _noop() {}
