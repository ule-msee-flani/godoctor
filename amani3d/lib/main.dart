// A test of Amani in 3D, built apart from the GoDoctor app.
//
// Pick a feeling and she acts it out; drag across her to turn her round; the
// Face button brings the camera close. On the web, the address can set the
// starting state, e.g. ?feel=happy&t=16&yaw=0.6&face=1&still=1 (the build uses
// it to take pictures of her; still=1 keeps her at that moment).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'amani_rig.dart';

void main() => runApp(const AmaniApp());

const _page = Color(0xFFF3EFE7);
const _ink = Color(0xFF1D1B19);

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

class _AmaniPageState extends State<AmaniPage> {
  final Scene scene = Scene();
  AmaniRig? rig;
  String? error;

  Feeling feeling = Feeling.hello;
  double t = 0;
  double yaw = 0;
  bool close = false;
  bool still = false;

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
    t = double.tryParse(q['t'] ?? '') ?? 0;
    yaw = double.tryParse(q['yaw'] ?? '') ?? 0;
    close = q['face'] == '1';
    zoom = close ? 1 : 0;
    still = q['still'] == '1';
    _start();
  }

  Future<void> _start() async {
    try {
      await Scene.initializeStaticResources();
      final r = await AmaniRig.load(scene);

      final floor = PhysicallyBasedMaterial()
        ..baseColorFactor = vm.Vector4(0.80, 0.74, 0.65, 1)
        ..metallicFactor = 0
        ..roughnessFactor = 0.95;
      scene.add(
        Node(
          name: 'floor',
          mesh: Mesh(DiscGeometry(radius: r.height * 0.5, segments: 72), floor),
        )..position = r.feet,
      );
      scene.directionalLight = DirectionalLight(
        direction: r.forward * -0.7 - r.up + r.left * 0.35,
        intensity: 2.2,
        castsShadow: true,
      );
      r.blinking = !still;
      if (mounted) setState(() => rig = r);
    } catch (e, stack) {
      debugPrint('Amani failed to load: $e\n$stack');
      if (mounted) setState(() => error = '$e');
    }
  }

  Camera _camera() {
    final r = rig!;
    const fov = 34 * math.pi / 180;
    final z = zoom * zoom * (3 - 2 * zoom);
    final span = r.height * (0.68 + (0.16 - 0.68) * z);
    final dist = span / math.tan(fov / 2);
    final around = r.forward * math.cos(yaw) + r.left * math.sin(yaw);
    final body = r.centre + r.up * (r.height * 0.02);
    final target = body + (r.face - body) * z;
    return PerspectiveCamera(
      fovRadiansY: fov,
      position: target + around * dist + r.up * (r.height * 0.1 * (1 - z)),
      target: target,
      up: r.up,
    );
  }

  void _pick(Feeling f) => setState(() {
    feeling = f;
    t = 0;
  });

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
                          style: TextStyle(fontSize: 14, color: Color(0xFF6A645C)),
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
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Wrap(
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
              ),
            ),
          ],
        ),
      ),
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
              r.tick(scene, feeling, t, step);
            },
            errorBuilder: (context, e, retry) => Center(
              child: Text('The 3D view failed:\n$e', textAlign: TextAlign.center),
            ),
          ),
          if (r.missing.isNotEmpty)
            Positioned(
              left: 12,
              right: 12,
              bottom: 8,
              child: Text(
                'Not found in the model: ${r.missing.join(', ')}',
                style: const TextStyle(fontSize: 11, color: Color(0xFF8A2C1D)),
              ),
            ),
        ],
      ),
    );
  }
}
