library;

import 'package:just_game_engine/just_game_engine.dart';

import 'parallax_rect_component.dart';

/// Scrolls decorative entities slower than the camera, giving depth without
/// any image assets.
///
/// The engine's [ParallaxRenderSystem] draws the image layers of a
/// [ParallaxComponent] in screen space before the camera transform. This is
/// the rectangle-only equivalent for ordinary world-space entities, so a
/// template with no art still reads as having a background.
///
/// A layer is where it was placed while the camera is where it was when
/// play started, and moves by how far the camera has moved since, times
/// `1 - scrollFactor`. So the level reads in the editor as it opens in the
/// game: what the editor's game preview shows is the first frame of play.
/// (It used to be measured from the world's origin, which put every layer
/// off by the camera's whole start position as play began.) An entity that
/// first appears later — switched on, spawned — is measured from the camera
/// as it is then, and appears where it was put.
///
/// The start is taken once the camera has been placed for play: in the
/// update a camera brain driving [camera] runs in — the fixed update, or,
/// with `CameraUpdateMode.frame`, the frame — after the brain (it runs at
/// [SystemPriorities.camera], before this). Taken before, it would be the
/// editor's view, or a camera not placed yet.
///
/// Runs just before render, after the camera has settled for the frame —
/// running earlier would use the previous frame's camera position and the
/// background would lag by one frame during fast movement. It is also a
/// [PerFrame], so with a camera that moves once per rendered frame
/// (`CameraUpdateMode.frame`) the background moves with it rather than once
/// per fixed step.
///
/// It stands still while time does (a `deltaTime` of 0: paused, or an editor
/// authoring the level): the editor's view moves the camera, and the
/// decorations must stay where the designer put them.
class ParallaxRectSystem extends System implements PerFrame {
  ParallaxRectSystem({required this.camera});

  /// The camera parallax is measured against.
  final GameCamera camera;

  @override
  int get priority => SystemPriorities.render + 1;

  @override
  List<Type> get requiredComponents => const [
    TransformComponent,
    ParallaxRectComponent,
  ];

  @override
  void update(double deltaTime) {
    if (deltaTime > 0) _apply(start: !_placedPerFrame);
  }

  @override
  void frame(double deltaTime, double alpha) {
    if (deltaTime > 0) _apply(start: _placedPerFrame);
  }

  /// Whether [camera] is placed once per rendered frame: by a camera brain
  /// in this world, in `CameraUpdateMode.frame`. Otherwise it is placed in
  /// the fixed update — by a brain, or by the game.
  bool get _placedPerFrame {
    final cameras = world.getSystem<CameraBrainSystem>()?.cameraEngine;
    if (cameras == null || !cameras.isInitialized) return false;
    final brain = cameras.brain;
    return identical(brain.output, camera) &&
        brain.updateMode == CameraUpdateMode.frame;
  }

  /// Moves every layer for where the camera is. [start] is whether the
  /// camera has been placed for this update, so layers not yet started
  /// start now; otherwise they wait.
  void _apply({required bool start}) {
    final cameraPos = camera.position;

    forEach((entity) {
      if (!entity.isActive) return;

      final parallax = entity.getComponent<ParallaxRectComponent>()!;
      final transform = entity.getComponent<TransformComponent>()!;

      if (parallax.baseX == null || parallax.cameraX == null) {
        if (!start) return;
        // Capture where the designer placed this entity, and where the
        // camera is now. Everything below is an offset from that, so the
        // authored position stays the source of truth and the effect is
        // idempotent across frames.
        parallax
          ..baseX ??= transform.position.x
          ..baseY ??= transform.position.y
          ..cameraX = cameraPos.dx
          ..cameraY = cameraPos.dy;
      }

      // A layer at scrollFactor 1 sits still relative to the world; at 0 it is
      // pinned to the camera (infinitely distant). Shifting by the camera's
      // displacement times (1 - factor) produces exactly that.
      transform.setPositionXY(
        parallax.baseX! +
            (cameraPos.dx - parallax.cameraX!) * (1.0 - parallax.scrollFactorX),
        parallax.baseY! +
            (cameraPos.dy - parallax.cameraY!) * (1.0 - parallax.scrollFactorY),
      );
    });
  }
}
