// Draws the self-care scenes (lib/features/selfcare/stick_scene.dart) to PNG
// contact sheets, so the animation can be checked frame by frame without a
// phone:
//
//   flutter test tool/render_scenes_test.dart --dart-define=OUT=<folder>
//       [--dart-define=ONLY=celebrate,sadRain] [--dart-define=FRAMES=6]
//       [--dart-define=GRID=1500]   (every scene at 1.5 s, on one sheet)
//       [--dart-define=TAP=true]    (tap her, frames over her reaction)
//       [--dart-define=CROP=160,50,80,80]   (close up: x,y,w,h of a frame)
//       [--dart-define=CONTROL=0.6]   (StickScene.control: how far she reaches...)
//       [--dart-define=GARDEN=2.5]    (today's flowers)
//       [--dart-define=PULSE=true]    (a sip or a bite: frames over it)
//       [--dart-define=SPAN=24000]    (spread the frames over this many ms)
//       [--dart-define=START=5800]    (the first frame this many ms in)
//       [--dart-define=ACROSS=6]      (frames to a row; more rows below)
//       [--dart-define=SIZE=412x180]  (a frame, in logical pixels)
//
// Writes <folder>/<scene>.png: FRAMES frames spread over the loop (four
// seconds unless SPAN says otherwise; acting a feeling out takes 24).
// It's a "test" only because that's the easiest way to get dart:ui drawing
// without a device.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:godoctor_app/features/selfcare/stick_scene.dart';

const _out = String.fromEnvironment('OUT');
const _only = String.fromEnvironment('ONLY');
const _frames = int.fromEnvironment('FRAMES', defaultValue: 6);

/// With `GRID=ms`, one frame per scene at that time into the loop, all on
/// one sheet (`grid.png` in the OUT folder), six to a row.
const _grid = int.fromEnvironment('GRID');

/// Tap her first, and spread the frames over her 0.8 s reaction.
const _tap = bool.fromEnvironment('TAP');

/// One frame, in logical pixels (drawn at 2x).
const _size = String.fromEnvironment('SIZE', defaultValue: '320x240');
final _w = double.parse(_size.split('x').first);
final _h = double.parse(_size.split('x').last);

const _span = int.fromEnvironment('SPAN');
const _start = int.fromEnvironment('START', defaultValue: -1);
const _across = int.fromEnvironment('ACROSS');

/// With `CROP=x,y,w,h` (logical pixels of a frame), each frame is just
/// that part, blown up to a frame's height: for checking faces up close.
const _crop = String.fromEnvironment('CROP');

const _control = String.fromEnvironment('CONTROL');
const _garden = String.fromEnvironment('GARDEN');
const _pulse = bool.fromEnvironment('PULSE');

void main() {
  testWidgets('render scenes', (tester) async {
    expect(_out, isNotEmpty, reason: 'pass --dart-define=OUT=<folder>');
    Directory(_out).createSync(recursive: true);
    final wanted = _only.isEmpty ? null : _only.split(',').toSet();
    tester.view.physicalSize = Size(_w * 2, _h * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final tiles = <ui.Image>[];
    for (final kind in StickSceneKind.values) {
      if (wanted != null && !wanted.contains(kind.name)) continue;
      final key = GlobalKey();
      var pulse = 0;
      Future<void> show() => tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: _w,
              height: _h,
              child: StickScene(
                key: ValueKey(kind),
                scene: kind,
                control: double.tryParse(_control),
                garden: double.tryParse(_garden),
                pulse: pulse,
              ),
            ),
          ),
        ),
      );
      await show();
      if (_pulse) {
        pulse++;
        await show();
      }
      final images = <ui.Image>[];
      if (_grid > 0) {
        await tester.pump(Duration(milliseconds: _grid));
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        tiles.add(
          await tester.runAsync(() => boundary.toImage(pixelRatio: 1))
              as ui.Image,
        );
        continue;
      }
      if (_tap) await tester.tap(find.byType(StickScene));
      final span = _span > 0
          ? _span
          : _tap
          ? 800
          : _pulse
          ? 1100
          : 4000;
      final crop = _crop.isEmpty
          ? Rect.fromLTWH(0, 0, _w, _h)
          : (() {
              final v = _crop.split(',').map(double.parse).toList();
              return Rect.fromLTWH(v[0], v[1], v[2], v[3]);
            })();
      final zoom = 2 * _h / crop.height;
      final tileW = crop.width * zoom;
      for (var f = 0; f < _frames; f++) {
        // Spread over the loop (or the reaction), starting a little in.
        await tester.pump(
          f == 0
              ? Duration(milliseconds: _start >= 0 ? _start : (_tap ? 20 : 100))
              : Duration(milliseconds: span ~/ _frames),
        );
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        images.add(
          await tester.runAsync(() => boundary.toImage(pixelRatio: zoom))
              as ui.Image,
        );
      }
      final across = _across > 0 ? _across : images.length;
      final rows = (images.length + across - 1) ~/ across;
      final bytes = await tester.runAsync(() async {
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec);
        for (var i = 0; i < images.length; i++) {
          canvas.drawImageRect(
            images[i],
            Rect.fromLTWH(
              crop.left * zoom,
              crop.top * zoom,
              crop.width * zoom,
              crop.height * zoom,
            ),
            Rect.fromLTWH(
              (i % across) * (tileW + 8),
              (i ~/ across) * (_h * 2 + 8),
              tileW,
              _h * 2,
            ),
            Paint()..filterQuality = FilterQuality.medium,
          );
        }
        final sheet = await rec.endRecording().toImage(
          (across * (tileW + 8)).round(),
          (rows * (_h * 2 + 8)).round(),
        );
        return sheet.toByteData(format: ui.ImageByteFormat.png);
      });
      File(
        '$_out/${kind.name}.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    }
    if (tiles.isNotEmpty) {
      const across = 6;
      final rows = (tiles.length + across - 1) ~/ across;
      final bytes = await tester.runAsync(() async {
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec);
        for (var i = 0; i < tiles.length; i++) {
          canvas.drawImage(
            tiles[i],
            Offset((i % across) * (_w + 6), (i ~/ across) * (_h + 6)),
            Paint(),
          );
        }
        final sheet = await rec.endRecording().toImage(
          (across * (_w + 6)).round(),
          (rows * (_h + 6)).round(),
        );
        return sheet.toByteData(format: ui.ImageByteFormat.png);
      });
      File('$_out/grid.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    }
  });
}
