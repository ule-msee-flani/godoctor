// A test of Amani in 3D, built apart from the GoDoctor app.
//
// Pick a feeling and she acts it out, or change her look; drag across her to
// turn her round; the Face button brings the camera close. On the web, the
// address can set the starting state, e.g.
// ?feel=happy&t=16&yaw=0.6&face=1&still=1&hair=braids&top=dress&topc=1
// (the build uses it to take pictures of her; still=1 keeps her at that
// moment).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'amani_face.dart';
import 'amani_look.dart';
import 'amani_rig.dart';

void main() => runApp(const AmaniApp());

const _page = Color(0xFFF3EFE7);
const _ink = Color(0xFF1D1B19);
const _muted = Color(0xFF6A645C);

class AmaniApp extends StatelessWidget {
  const AmaniApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Amani 3D',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0F766E),
        scaffoldBackgroundColor: _page,
      ),
      home: const AmaniPage(),
    );
  }
}

class AmaniPage extends StatefulWidget {
  const AmaniPage({super.key});

  @override
  State<AmaniPage> createState() => _AmaniPageState();
}

enum _Panel { feelings, look }

enum _Part { skin, hair, top, bottom, shoes }

extension on _Part {
  String get label => switch (this) {
    _Part.skin => 'Skin',
    _Part.hair => 'Hair',
    _Part.top => 'Top',
    _Part.bottom => 'Bottom',
    _Part.shoes => 'Shoes',
  };
}

class _AmaniPageState extends State<AmaniPage> {
  final Scene scene = Scene();
  final WidgetTextureController faceTexture = WidgetTextureController();
  AmaniRig? rig;
  String? error;
  Object? _shownTexture;

  Feeling feeling = Feeling.hello;
  late Look look;
  double t = 0;
  double yaw = 0;
  bool close = false;
  bool still = false;
  _Panel panel = _Panel.feelings;
  _Part part = _Part.hair;

  /// 0 is the whole of her, 1 her face; eased toward [close].
  double zoom = 0;

  @override
  void initState() {
    super.initState();
    final q = Uri.base.queryParameters;
    feeling = Feeling.values.firstWhere(
      (f) => f.name == q['feel'],
      orElse: () => Feeling.hello,
    );
    look = Look.fromQuery(q);
    t = double.tryParse(q['t'] ?? '') ?? 0;
    yaw = double.tryParse(q['yaw'] ?? '') ?? 0;
    close = q['face'] == '1';
    zoom = close ? 1 : 0;
    still = q['still'] == '1';
    faceTexture.addListener(_faceDrawn);
    _start();
  }

  @override
  void dispose() {
    faceTexture.removeListener(_faceDrawn);
    faceTexture.dispose();
    super.dispose();
  }

  void _faceDrawn() {
    final tex = faceTexture.texture;
    final r = rig;
    if (tex == null || r == null || identical(tex, _shownTexture)) return;
    _shownTexture = tex;
    r.setFaceTexture(GpuTextureSource(tex));
  }

  Future<void> _start() async {
    try {
      await Scene.initializeStaticResources();
      final r = AmaniRig.create(scene, look);

      final floor = PhysicallyBasedMaterial()
        ..baseColorFactor = vm.Vector4(0.80, 0.74, 0.65, 1)
        ..metallicFactor = 0
        ..roughnessFactor = 0.95;
      scene.add(
        Node(
          name: 'floor',
          mesh: Mesh(DiscGeometry(radius: r.height * 0.45, segments: 72), floor),
        )..position = r.feet,
      );
      scene.directionalLight = DirectionalLight(
        direction: r.forward * -0.7 - r.up + r.left * 0.35,
        intensity: 2.2,
        castsShadow: true,
      );
      r.blinking = !still;
      if (mounted) setState(() => rig = r);
      _shownTexture = null;
      _faceDrawn();
    } catch (e, stack) {
      debugPrint('Amani failed to load: $e\n$stack');
      if (mounted) setState(() => error = '$e');
    }
  }

  Camera _camera() {
    final r = rig!;
    const fov = 34 * math.pi / 180;
    final z = zoom * zoom * (3 - 2 * zoom);
    final span = r.height * (0.62 + (0.2 - 0.62) * z);
    final dist = span / math.tan(fov / 2);
    final around = r.forward * math.cos(yaw) + r.left * math.sin(yaw)
      // Close up, the camera dips to meet her face when she looks down.
      ..add(r.up * (math.min(0.0, r.faceForward.dot(r.up)) * 0.9 * z))
      ..normalize();
    final body = r.centre + r.up * (r.height * 0.04);
    final target = body + (r.faceCentre - body) * z;
    return PerspectiveCamera(
      fovRadiansY: fov,
      position: target + around * dist + r.up * (r.height * 0.08 * (1 - z)),
      target: target,
      up: r.up,
    );
  }

  void _pick(Feeling f) => setState(() {
    feeling = f;
    t = 0;
  });

  void _restyle(void Function(Look l) change) {
    setState(() => change(look));
    rig?.setLook(look);
  }

  @override
  Widget build(BuildContext context) {
    final r = rig;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Amani',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                        Text(
                          'Drag across her to turn her round.',
                          style: TextStyle(fontSize: 14, color: _muted),
                        ),
                      ],
                    ),
                  ),
                  FilterChip(
                    label: const Text('Face'),
                    selected: close,
                    onSelected: (v) => setState(() => close = v),
                  ),
                ],
              ),
            ),
            Expanded(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [_page, Color(0xFFE5DDD0)],
                  ),
                ),
                child: _stage(r),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: SegmentedButton<_Panel>(
                segments: const [
                  ButtonSegment(value: _Panel.feelings, label: Text('Feelings')),
                  ButtonSegment(value: _Panel.look, label: Text('Look')),
                ],
                selected: {panel},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => panel = s.first),
              ),
            ),
            SizedBox(
              height: 150,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: panel == _Panel.feelings ? _feelings() : _look(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feelings() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final f in Feeling.values)
        ChoiceChip(
          label: Text(f.label),
          selected: f == feeling,
          onSelected: (_) => _pick(f),
        ),
    ],
  );

  Widget _look() {
    Widget styles<T extends Enum>(
      List<T> values,
      T current,
      String Function(T) label,
      void Function(Look l, T v) set,
    ) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text(label(v)),
            selected: v == current,
            onSelected: (_) => _restyle((l) => set(l, v)),
          ),
      ],
    );

    Widget colours(List<Color> palette, int current, void Function(Look l, int i) set) =>
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < palette.length; i++)
              _Swatch(
                colour: palette[i],
                selected: i == current,
                onTap: () => _restyle((l) => set(l, i)),
              ),
          ],
        );

    final body = switch (part) {
      _Part.skin => colours(skinTones, look.skin, (l, i) => l.skin = i),
      _Part.hair => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          styles(HairStyle.values, look.hair, (h) => h.label, (l, v) => l.hair = v),
          const SizedBox(height: 10),
          colours(hairColours, look.hairColour, (l, i) => l.hairColour = i),
        ],
      ),
      _Part.top => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          styles(TopStyle.values, look.top, (s) => s.label, (l, v) => l.top = v),
          const SizedBox(height: 10),
          colours(clothColours, look.topColour, (l, i) => l.topColour = i),
        ],
      ),
      _Part.bottom => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (look.top == TopStyle.dress)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text(
                'She is wearing a dress; pick a top to see these.',
                style: TextStyle(fontSize: 13, color: _muted),
              ),
            ),
          styles(BottomStyle.values, look.bottom, (s) => s.label, (l, v) => l.bottom = v),
          const SizedBox(height: 10),
          colours(clothColours, look.bottomColour, (l, i) => l.bottomColour = i),
        ],
      ),
      _Part.shoes => colours(shoeColours, look.shoes, (l, i) => l.shoes = i),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          children: [
            for (final p in _Part.values)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: p == part ? _ink : _muted,
                  textStyle: TextStyle(
                    fontSize: 15,
                    fontWeight: p == part ? FontWeight.w800 : FontWeight.w500,
                  ),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                ),
                onPressed: () => setState(() => part = p),
                child: Text(p.label),
              ),
          ],
        ),
        const SizedBox(height: 6),
        body,
      ],
    );
  }

  Widget _stage(AmaniRig? r) {
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Amani could not load:\n$error', textAlign: TextAlign.center),
        ),
      );
    }
    if (r == null) return const Center(child: CircularProgressIndicator());
    return GestureDetector(
      onHorizontalDragUpdate: (d) => setState(() => yaw -= d.delta.dx / 120),
      onDoubleTap: () => setState(() => yaw = 0),
      child: Stack(
        fit: StackFit.expand,
        children: [
          SceneView(
            scene,
            cameraBuilder: (_) => _camera(),
            onTick: (elapsed, dt) {
              final step = dt.clamp(0.0, 0.1);
              if (!still) t += step;
              zoom += ((close ? 1 : 0) - zoom) * math.min(1.0, step * 5);
              r.tick(feeling, t, step);
            },
            errorBuilder: (context, e, retry) => Center(
              child: Text('The 3D view failed:\n$e', textAlign: TextAlign.center),
            ),
          ),
          // Her face is drawn here, off to the side, and worn on her head.
          Positioned(
            left: 0,
            top: 0,
            child: WidgetTexture(
              controller: faceTexture,
              width: faceTextureSize,
              height: faceTextureSize,
              child: CustomPaint(
                size: const Size.square(faceTextureSize),
                painter: FacePainter(r.face),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.colour, required this.selected, required this.onTap});

  final Color colour;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? _ink : Colors.transparent,
            width: 2,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colour,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x33000000), width: 0.5),
          ),
        ),
      ),
    );
  }
}
