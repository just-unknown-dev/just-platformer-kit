// CameraPlatformSnapStage: a platformer camera holds its height through
// jumps, and follows the ground, falls and jumps that go too high.
//
// Driven through a bare World with the camera systems only: the player is
// moved and grounded by hand, so no physics world is needed.

import 'package:flutter/painting.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

void main() {
  // An 800 × 600 viewport at zoom 1: the view is 600 tall, so a jump room
  // of 0.25 is 150 world units.
  late World world;
  late CameraEngine cameras;
  late Entity camera;

  setUp(() {
    world = World()
      ..context.install(PlatformerKit.extension)
      ..initialize();
    cameras = CameraEngine()..initialize(context: world.context);
    cameras.mainCamera.viewportSize = const Size(800, 600);
    registerCameraSystems(world, cameras);
  });
  tearDown(() => world.dispose());

  Entity addCamera({
    EntityTarget follow = const EntityTarget.tag('player'),
    bool snap = true,
    bool framing = true,
    double dampingY = 0,
    double deadZoneHeight = 0,
  }) => camera = world.createEntityWithComponents([
    TransformComponent(),
    VirtualCameraComponent(follow: follow),
    if (framing)
      CameraFramingComponent(
        deadZoneWidth: 0,
        deadZoneHeight: deadZoneHeight,
        softZoneHeight: 0.9,
        dampingX: 0,
        dampingY: dampingY,
        lookaheadTime: 0.5,
      ),
    if (snap) CameraPlatformSnapComponent(jumpRoom: 0.25, fallDamping: 0),
  ], name: 'Camera');

  Entity addPlayer({double x = 0, double y = 0, String name = 'Player'}) =>
      world.createEntityWithComponents([
        TransformComponent(position: Vector3(x, y, 0)),
        PlayerControlComponent()..isGrounded = true,
        TagComponent('player'),
      ], name: name);

  void moveTo(Entity player, double y, {required bool grounded}) {
    final t = player.getComponent<TransformComponent>()!;
    t.setPositionXY(t.position.x, y);
    player.getComponent<PlayerControlComponent>()!.isGrounded = grounded;
    world.update(1 / 60);
  }

  double cameraY() => cameras.mainCamera.position.dy;

  test('the stage is registered for every brain of the engine', () {
    expect(
      world.context.cameraRegistries.stages.stageFor(
        CameraPlatformSnapComponent(),
      ),
      isA<CameraPlatformSnapStage>(),
    );
  });

  test('a jump that stays within its room does not move the camera', () {
    addCamera();
    final player = addPlayer();
    world.update(1 / 60);
    expect(cameraY(), 0);

    // Up 140 — under the 150 of room — and back down, in the air.
    for (final y in <double>[-40, -90, -130, -140, -120, -70, -10]) {
      moveTo(player, y, grounded: false);
      expect(cameraY(), 0, reason: 'at $y in the air');
    }
    moveTo(player, 0, grounded: true);
    expect(cameraY(), 0);
  });

  test('without it, the same jump moves the camera', () {
    addCamera(snap: false);
    final player = addPlayer();
    world.update(1 / 60);
    moveTo(player, -140, grounded: false);
    expect(cameraY(), lessThan(-100));
  });

  test('a jump higher than its room lifts the camera, only so far', () {
    addCamera();
    final player = addPlayer();
    world.update(1 / 60);
    moveTo(player, -250, grounded: false);
    // The player is held 150 (the room) above the camera's spot.
    expect(cameraY(), closeTo(-100, 1e-6));
    // Coming down, the camera stays until the player is below it…
    moveTo(player, -150, grounded: false);
    expect(cameraY(), closeTo(-100, 1e-6));
    // …then follows the fall.
    moveTo(player, -40, grounded: false);
    expect(cameraY(), closeTo(-40, 1e-6));
    moveTo(player, 0, grounded: true);
    expect(cameraY(), closeTo(0, 1e-6));
  });

  test('landing on a higher ledge brings the camera up to it', () {
    addCamera(dampingY: 0.4);
    final player = addPlayer();
    world.update(1 / 60);
    moveTo(player, -120, grounded: false);
    expect(cameraY(), 0);
    moveTo(player, -96, grounded: true);
    // Eased, not cut.
    expect(cameraY(), inExclusiveRange(-96, 0));
    for (var i = 0; i < 60; i++) {
      world.update(1 / 60);
    }
    expect(cameraY(), closeTo(-96, 1));
  });

  test('a fall below where it left the ground is followed', () {
    addCamera(dampingY: 0.5);
    final player = addPlayer();
    world.update(1 / 60);
    // fallDamping 0: the camera keeps up exactly, though dampingY is slow.
    for (final y in <double>[20, 80, 200, 400]) {
      moveTo(player, y, grounded: false);
      expect(cameraY(), closeTo(y, 1e-6));
    }
  });

  test('the target never leaves the soft zone', () {
    addCamera(dampingY: 5);
    final player = addPlayer();
    world.update(1 / 60);
    // Standing on a lift that jumps 500 in one frame: the 0.9 soft zone
    // keeps it within 270 of the screen spot, whatever the damping.
    moveTo(player, -500, grounded: true);
    expect(cameraY(), closeTo(-230, 1e-6));
  });

  test('a group holds while any member is in the air', () {
    world.createEntityWithComponents([
      TransformComponent(),
      CameraTargetGroupComponent(
        members: [CameraGroupMember(target: const EntityTarget.tag('player'))],
      ),
    ], name: 'Players');
    addCamera(follow: const EntityTarget.name('Players'));
    final one = addPlayer(x: -50);
    final two = addPlayer(x: 50, name: 'Player2');
    world.update(1 / 60);
    expect(cameraY(), 0);

    // Player two jumps 200: the group's centre rises 100, within the room.
    moveTo(two, -200, grounded: false);
    expect(cameraY(), 0);
    moveTo(two, 0, grounded: true);
    expect(cameraY(), 0);

    // Both on a ledge 64 up: followed.
    one.getComponent<TransformComponent>()!.setPositionXY(-50, -64);
    moveTo(two, -64, grounded: true);
    expect(cameraY(), closeTo(-64, 1e-6));
  });

  test('does nothing without framing', () {
    addCamera(framing: false);
    camera.getComponent<TransformComponent>()!.setPositionXY(0, 30);
    final player = addPlayer();
    world.update(1 / 60);
    moveTo(player, -300, grounded: false);
    expect(cameraY(), 30);
  });

  test('a dead zone still lets small steps go', () {
    addCamera(deadZoneHeight: 0.1);
    final player = addPlayer();
    world.update(1 / 60);
    // 0.1 of 600 is 60 tall: 30 either way.
    moveTo(player, -24, grounded: true);
    expect(cameraY(), 0);
    moveTo(player, -50, grounded: true);
    expect(cameraY(), closeTo(-20, 1e-6));
  });
}
