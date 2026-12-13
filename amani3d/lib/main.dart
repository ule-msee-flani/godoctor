// A test of Amani in 3D, built apart from the GoDoctor app.
//
// Pick a feeling and she acts it out; drag across her to turn her round; the
// swatches change her skin, hair and clothes. On the web, the address can set
// the starting state, e.g. ?feel=happy&t=16&yaw=0.6&skin=2&still=1 (the build
// uses it to take pictures of her; still=1 keeps her at that moment).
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
  bool still = false;
  Part editing = Part.skin;
  final chosen = <Part, int>{
    Part.skin: 1,
    Part.hair: 0,
    Part.top: 0,
    Part.trousers: 1,
  };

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
    still = q['still'] == '1';
    for (final part in Part.values) {
      final i = int.tryParse(q[part.name] ?? '');
      if (i != null && i >= 0 && i < looks[part]!.length) chosen[part] = i;
    }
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
        intensity: 2.4,
        castsShadow: true,
      );

      for (final part in Part.values) {
        r.paint(part, looks[part]![chosen[part]!]);
      }
      if (mounted) setState(() => rig = r);
    } catch (e, stack) {
      debugPrint('Amani failed to load: $e\n$stack');
      if (mounted) setState(() => error = '$e');
    }
  }

  Camera _camera() {
    final r = rig!;
    const fov = 34 * math.pi / 180;
    final dist = r.height * 0.68 / math.tan(fov / 2);
    final around = r.forward * math.cos(yaw) + r.left * math.sin(yaw);
    final target = r.centre + r.up * (r.height * 0.02);
    return PerspectiveCamera(
      fovRadiansY: fov,
      position: target + around * dist + r.up * (r.height * 0.1),
      target: target,
      up: r.up,
    );
  }

  void _pick(Feeling f) => setState(() {
    feeling = f;
    t = 0;
  });

  void _paint(Part part, int i) {
    setState(() => chosen[part] = i);
    rig?.paint(part, looks[part]![i]);
  }

  @override
  Widget build(BuildContext context) {
    final r = rig;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Text(
                'Amani',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 2, 20, 0),
              child: Text(
                'Drag across her to turn her round.',
                style: TextStyle(fontSize: 14, color: Color(0xFF6A645C)),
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
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                itemCount: Feeling.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final f = Feeling.values[i];
                  return ChoiceChip(
                    label: Text(f.label),
                    selected: f == feeling,
                    onSelected: (_) => _pick(f),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: SegmentedButton<Part>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: Part.skin, label: Text('Skin')),
                  ButtonSegment(value: Part.hair, label: Text('Hair')),
                  ButtonSegment(value: Part.top, label: Text('Top')),
                  ButtonSegment(value: Part.trousers, label: Text('Trousers')),
                ],
                selected: {editing},
                onSelectionChanged: (s) => setState(() => editing = s.first),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < looks[editing]!.length; i++)
                    _Swatch(
                      color: looks[editing]![i],
                      selected: chosen[editing] == i,
                      onTap: () => _paint(editing, i),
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
              r.tick(scene, feeling, t, step);
            },
            errorBuilder: (context, e, retry) => Center(
              child: Text('The 3D view failed:\n$e', textAlign: TextAlign.center),
            ),
          ),
          if (r.missing.isNotEmpty)
            Positioned(
              left: 12,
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

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.selected, required this.onTap});

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? _ink : const Color(0x33000000),
            width: selected ? 3 : 1,
          ),
        ),
      ),
    );
  }
}
