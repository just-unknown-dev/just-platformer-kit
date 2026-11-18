import 'package:just_game_engine/just_game_engine.dart';

import 'player_control_component.dart';

/// An animator state that holds the player still while a layer is in it:
/// the character's left and right are ignored and it slows to a stop —
/// and, set so, a press does not jump. An attack that plants the feet, a
/// landing that takes a moment.
///
/// The kit registers it as [id] (`context.animatorBehaviours`); a state
/// runs it from the Animator's Behaviours list. Each state holds its own
/// lock, let go as the state is left, so two layers holding at once both
/// have to let go.
final class LockMovementBehaviour extends AnimatorBehaviour {
  /// The behaviour.
  const LockMovementBehaviour();

  /// What the kit registers it as.
  static const String id = 'platformer.lockMovement';

  @override
  String get label => 'Lock movement';

  @override
  String get description =>
      "Holds the player's running (and, set so, jumping) while the state "
      'plays.';

  @override
  List<AnimatorBehaviourParam> get params => const [
    AnimatorBehaviourParam(
      'move',
      FieldTypes.boolean,
      defaultValue: true,
      description: 'Hold left and right',
    ),
    AnimatorBehaviourParam(
      'jump',
      FieldTypes.boolean,
      defaultValue: false,
      description: 'Hold jumping too',
    ),
  ];

  @override
  void onEnter(AnimatorBehaviourCall call) {
    final control = call.entity.getComponent<PlayerControlComponent>();
    if (control == null) return;
    final key = (call.layer, call.path);
    if (call.flag('move')) control.movementLocks.add(key);
    if (call.flag('jump')) control.jumpLocks.add(key);
  }

  @override
  void onExit(AnimatorBehaviourCall call) {
    final control = call.entity.getComponent<PlayerControlComponent>();
    if (control == null) return;
    final key = (call.layer, call.path);
    control.movementLocks.remove(key);
    control.jumpLocks.remove(key);
  }
}
