// Lock movement, the animator behaviour the kit registers: while a state
// running it plays, the player's running (and, set so, jumping) is held;
// leaving the state lets go.

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

void main() {
  late Physics2DEngine physics;
  late World world;

  setUp(() {
    physics = Physics2DEngine.pureDart()..initialize();
    physics.setGravity(0, 2000);
    world = World(context: EngineContext(extensions: [PlatformerKit.extension]))
      ..initialize();
    world
      ..addSystem(PlayerControlSystem())
      ..addSystem(Physics2DSystem(physics))
      ..addSystem(PlatformerGameplaySystem());
  });
  tearDown(() {
    world.dispose();
    physics.dispose();
  });

  void run(int frames) {
    for (var i = 0; i < frames; i++) {
      world.update(1 / 60);
    }
  }

  test('a state running it holds the player; leaving it lets go', () {
    world.createEntityWithComponents([
      TransformComponent(position: Vector3(0, 120, 0)),
      RigidBody2DComponent(bodyType: Body2DType.static),
      Collider2DComponent(size: Vector2(4000, 40)),
    ]);
    final p = world.createEntityWithComponents([
      TransformComponent(position: Vector3(0, 60, 0)),
      CharacterBody2DComponent(shape: CharacterBody2DShape.box),
      PlayerControlComponent(),
      InputComponent(),
      TagComponent(PlatformerTags.player),
    ], name: 'Player');
    final body = p.getComponent<CharacterBody2DComponent>()!;
    final input = p.getComponent<InputComponent>()!;
    final control = p.getComponent<PlayerControlComponent>()!;
    run(20);

    final behaviour = world.context.animatorBehaviours.of(
      LockMovementBehaviour.id,
    )!;
    expect(behaviour.label, 'Lock movement');
    final call = AnimatorBehaviourCall(
      entity: p,
      animator: AnimatorComponent(),
      behaviour: behaviour,
      use: const AnimatorStateBehaviour(
        id: LockMovementBehaviour.id,
        params: {'jump': true},
      ),
      state: const AnimatorState(name: 'attack'),
      path: 'attack',
    );
    behaviour.onEnter(call);
    expect(control.isMovementLocked && control.isJumpLocked, isTrue);
    input
      ..setVector('move', const Offset(1, 0))
      ..setDown('jump', true);
    run(30);
    expect(body.velocity.dx, 0, reason: 'running held');
    expect(control.isGrounded, isTrue, reason: 'jumping held');

    input.setDown('jump', false);
    behaviour.onExit(call);
    expect(control.isMovementLocked || control.isJumpLocked, isFalse);
    run(60);
    expect(body.velocity.dx, closeTo(control.moveSpeed, 1));
  });

  test('by default only running is held', () {
    final p = world.createEntityWithComponents([PlayerControlComponent()]);
    final behaviour = world.context.animatorBehaviours.of(
      LockMovementBehaviour.id,
    )!;
    behaviour.onEnter(
      AnimatorBehaviourCall(
        entity: p,
        animator: AnimatorComponent(),
        behaviour: behaviour,
        use: const AnimatorStateBehaviour(id: LockMovementBehaviour.id),
        state: const AnimatorState(name: 'land'),
        path: 'land',
      ),
    );
    final control = p.getComponent<PlayerControlComponent>()!;
    expect(control.isMovementLocked, isTrue);
    expect(control.isJumpLocked, isFalse);
  });
}
