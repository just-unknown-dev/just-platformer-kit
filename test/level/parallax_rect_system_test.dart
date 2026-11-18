// Parallax decorations are where they were placed in the shot play opens
// on, and scroll from there — not from the world's origin, which put every
// layer off by the camera's whole start position as play began.
//
// Driven through a bare World with the engine's camera systems and the
// parallax system only.

import 'package:flutter/painting.dart' show Offset, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

const _step = 1 / 60;

void main() {
  late World world;
  late CameraEngine cameras;
  late Entity player;

  setUp(() {
    world = World()..initialize();
    cameras = CameraEngine()..initialize();
    cameras.mainCamera.viewportSize = const Size(800, 600);
    cameras.brain.defaultBlend = CameraBlend.cut;
    registerCameraSystems(world, cameras);
    world.addSystem(ParallaxRectSystem(camera: cameras.mainCamera));

    world.createEntityWithComponents([
      TransformComponent(position: Vector3.zero()),
      VirtualCameraComponent(follow: const EntityTarget.tag('player')),
      CameraFramingComponent(
        deadZoneWidth: 0,
        deadZoneHeight: 0,
        dampingX: 0,
        dampingY: 0,
      ),
    ], name: 'MainCamera');
    // Far from the origin, as a level's start is.
    player = world.createEntityWithComponents([
      TransformComponent(position: Vector3(1500, 400, 0)),
      TagComponent('player'),
    ], name: 'Player');
  });
  tearDown(() => world.dispose());

  Entity layer(Offset at, {double factor = 0.25}) =>
      world.createEntityWithComponents([
        TransformComponent(position: Vector3(at.dx, at.dy, 0)),
        ParallaxRectComponent(scrollFactorX: factor, scrollFactorY: factor),
      ], name: 'Layer');

  Offset where(Entity e) =>
      e.getComponent<TransformComponent>()!.position.toOffset();

  void moveTo(Entity e, Offset to) =>
      e.getComponent<TransformComponent>()!.setPositionXY(to.dx, to.dy);

  /// One game frame: the fixed update, then the per-frame phase.
  void tick() {
    world.update(_step);
    world.frame(_step, 1);
  }

  test('the first frame of play shows every layer where it was placed', () {
    final sky = layer(const Offset(1400, 300), factor: 0);
    final hills = layer(const Offset(1600, 500), factor: 0.4);

    tick();

    expect(cameras.mainCamera.position, const Offset(1500, 400));
    expect(where(sky), const Offset(1400, 300));
    expect(where(hills), const Offset(1600, 500));
  });

  test('then each scrolls by the camera move times 1 - factor', () {
    final sky = layer(const Offset(1400, 300), factor: 0);
    final hills = layer(const Offset(1600, 500), factor: 0.25);
    final ground = layer(const Offset(1700, 600), factor: 1);
    tick();

    moveTo(player, const Offset(1900, 200));
    tick();

    // The camera moved (+400, -200).
    expect(where(sky), const Offset(1800, 100)); // pinned to the camera
    expect(where(hills), const Offset(1900, 350)); // 3/4 of the move
    expect(where(ground), const Offset(1700, 600)); // with the world
  });

  test('the start is taken after the camera is placed, even when a frame '
      'is drawn before the first fixed update', () {
    // The camera is somewhere else before play places it — the editor's
    // view, or a camera not placed yet.
    cameras.mainCamera.position = const Offset(-3000, -3000);
    final hills = layer(const Offset(1600, 500));

    world.frame(_step, 0); // a frame before any fixed update
    expect(where(hills), const Offset(1600, 500));
    tick();

    expect(where(hills), const Offset(1600, 500));
  });

  test('with a brain placing the camera per frame, the start is taken in '
      'the frame', () {
    cameras.brain.updateMode = CameraUpdateMode.frame;
    cameras.mainCamera.position = const Offset(-3000, -3000);
    final hills = layer(const Offset(1600, 500));

    world.update(_step); // the brain only samples its targets here
    world.frame(_step, 1); // and places the camera here

    expect(cameras.mainCamera.position, const Offset(1500, 400));
    expect(where(hills), const Offset(1600, 500));
  });

  test('a layer switched on later appears where it was put', () {
    final later = layer(const Offset(2000, 300))..isActive = false;
    tick();
    moveTo(player, const Offset(1800, 400));
    tick();

    later.isActive = true;
    tick();
    expect(where(later), const Offset(2000, 300));

    moveTo(player, const Offset(2200, 400));
    tick();
    expect(where(later), const Offset(2300, 300)); // 3/4 of +400
  });

  test('time standing still (paused, authoring) moves nothing', () {
    final hills = layer(const Offset(1600, 500));
    cameras.mainCamera.position = const Offset(9000, 9000);
    world.update(0);
    world.frame(0, 1);
    expect(where(hills), const Offset(1600, 500));
    expect(hills.getComponent<ParallaxRectComponent>()!.baseX, isNull);
  });
}
