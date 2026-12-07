import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:three_js/three_js.dart' as three;

import '../../domain/models/app_settings.dart';
import '../../shared/theme.dart';
import '../../shared/widgets/bike_picture.dart';

class Bike3DView extends StatefulWidget {
  const Bike3DView({super.key, required this.model, required this.lean});

  final BikeModel model;
  final double lean;

  @override
  State<Bike3DView> createState() => _Bike3DViewState();
}

class _Bike3DViewState extends State<Bike3DView> {
  three.ThreeJS? _viewer;
  three.OrbitControls? _controls;
  Size? _viewerSize;
  bool _initializing = false;
  bool _modelLoaded = false;
  Object? _loadError;
  double _renderedLean = 0;

  bool get _supportsThreeD =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  @override
  void dispose() {
    _controls?.dispose();
    final viewer = _viewer;
    if (viewer != null && viewer.mounted) viewer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_supportsThreeD) return _fallback();

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        if (size.width <= 0 ||
            size.height <= 0 ||
            !size.width.isFinite ||
            !size.height.isFinite) {
          return _fallback();
        }
        if (_viewer == null && !_initializing) _scheduleViewer(size);

        return Stack(
          fit: StackFit.expand,
          children: [
            if (_viewer != null)
              ClipRect(
                child: SizedBox.fromSize(
                  size: _viewerSize,
                  child: _viewer!.build(),
                ),
              ),
            if (!_modelLoaded) Center(child: _fallback()),
            if (_loadError != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 4,
                child: Center(
                  child: AppText(
                    '3D preview unavailable',
                    style: TextStyles.caption2,
                    color: AppColors.secondaryLabel,
                  ),
                ),
              ),
            if (_modelLoaded)
              Semantics(
                label: 'Your ${widget.model.label}',
                image: true,
                child: const SizedBox.expand(),
              ),
          ],
        );
      },
    );
  }

  Widget _fallback() {
    return AnimatedRotation(
      turns: widget.lean / 360,
      duration: const Duration(milliseconds: 100),
      child: BikePicture(model: widget.model, height: 120),
    );
  }

  void _scheduleViewer(Size size) {
    _initializing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      late final three.ThreeJS viewer;
      viewer = three.ThreeJS(
        size: size,
        settings: three.Settings(
          alpha: true,
          clearAlpha: 0,
          antialias: true,
          enableShadowMap: false,
        ),
        loadingWidget: const SizedBox.shrink(),
        onSetupComplete: () {
          if (!mounted) {
            viewer.dispose();
            return;
          }
          if (identical(_viewer, viewer)) {
            setState(() {});
          }
        },
        setup: () => _setup(viewer),
      );
      setState(() {
        _viewer = viewer;
        _viewerSize = size;
      });
    });
  }

  Future<void> _setup(three.ThreeJS viewer) async {
    final scene = three.Scene();
    viewer.scene = scene;

    final camera = three.PerspectiveCamera(
      38,
      viewer.width / viewer.height,
      0.1,
      100,
    );
    camera.position.setValues(2.2, 1.35, 2.8);
    camera.lookAt(three.Vector3(0, 0.72, 0));
    viewer.camera = camera;

    final controls = three.OrbitControls(camera, viewer.globalKey)
      ..enableDamping = true
      ..dampingFactor = 0.08
      ..enablePan = false
      ..minDistance = 1.6
      ..maxDistance = 7.5
      ..minPolarAngle = 0.15
      ..maxPolarAngle = math.pi - 0.15;
    controls.target.setValues(0, 0.72, 0);
    controls.update();
    _controls = controls;

    scene.add(three.HemisphereLight(0xffffff, 0x343434, 1.4));
    final keyLight = three.DirectionalLight(0xffffff, 2.2)
      ..position.setValues(3, 5, 4);
    scene.add(keyLight);

    final leanGroup = three.Group();
    scene.add(leanGroup);
    viewer.addAnimationEvent((dt) {
      controls.update();
      final target = widget.lean.clamp(-45.0, 45.0).toDouble();
      _renderedLean += (target - _renderedLean) * (1 - math.exp(-7 * dt));
      leanGroup.rotation.x = _renderedLean * math.pi / 180;
    });

    final loader = three.GLTFLoader();
    try {
      final gltf = await loader.fromAsset(_modelAsset);
      if (gltf == null) throw StateError('The motorcycle model was empty.');
      _normalize(gltf.scene);
      leanGroup.add(gltf.scene);
      if (mounted) setState(() => _modelLoaded = true);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Raider 3D bike preview',
          context: ErrorDescription('while loading ${widget.model.label}'),
        ),
      );
      if (mounted) setState(() => _loadError = error);
    } finally {
      loader.dispose();
    }
  }

  String get _modelAsset => switch (widget.model) {
    BikeModel.mt15 => 'assets/models/mt15.glb',
    BikeModel.duke => 'assets/models/duke.glb',
    BikeModel.bullet => 'assets/models/bullet.glb',
  };

  void _normalize(three.Object3D model) {
    final bounds = three.BoundingBox()..setFromObject(model);
    final sourceSize = bounds.getSize(three.Vector3.zero());
    final needsRotation = sourceSize.z > sourceSize.x;
    final needsFlip =
        widget.model == BikeModel.mt15 || widget.model == BikeModel.bullet;
    model.rotation.y =
        (needsRotation ? math.pi / 2 : 0) + (needsFlip ? math.pi : 0);

    bounds.setFromObject(model);
    final size = bounds.getSize(three.Vector3.zero());
    final scale = 2.05 / math.max(size.x, 1e-6);
    model.scale.setValues(scale, scale, scale);
    bounds.setFromObject(model);
    final center = bounds.getCenter(three.Vector3.zero());
    model.position.setValues(-center.x, -bounds.min.y, -center.z);
  }
}
