library;

import 'dart:math' as math;

import 'package:flutter/painting.dart' show Offset;
import 'package:just_game_engine/just_game_engine.dart';

import '../level/camera_platform_snap_component.dart';
import 'player_control_component.dart';

/// Runs [CameraPlatformSnapComponent]: a platformer camera's vertical axis,
/// measured from the ground its target stands on.
///
/// A body stage after the engine's framing (order 0): the framing places
/// the camera sideways, lookahead and all, and this replaces where it put
/// the camera vertically. `PlatformerKit.install` registers it for every
/// brain of the engine.
class CameraPlatformSnapStage extends CameraStage<CameraPlatformSnapComponent> {
  /// Stateless; what it remembers is in each camera's memory.
  const CameraPlatformSnapStage();

  @override
  CameraStagePhase get phase => CameraStagePhase.body;

  /// After the framing, whose vertical result it replaces; before the
  /// confiner and the noise, which work on what it leaves.
  @override
  int get order => 10;

  @override
  CameraState apply(
    CameraStageContext context,
    CameraPlatformSnapComponent snap,
    CameraState state,
    double dt,
  ) {
    final memory = context.memory;
    final framing = context.entity.getComponent<CameraFramingComponent>();
    if (framing == null || !framing.followY) {
      memory.extra.remove(_key);
      return state;
    }
    final targetAt = context.targetPosition;
    final view = context.viewAt(state.zoom);
    var held = memory.extra[_key] as _Held?;
    if (targetAt == null || view.isEmpty) {
      // The framing holds where the camera settled. Whatever comes back is
      // measured from where it is then, not from where it vanished.
      held?.ground = null;
      return state;
    }

    final h = view.height;
    final y = targetAt.dy;
    // The camera's y with the target exactly on its screen spot is y - spot.
    final spot = framing.screenY * h;

    if (held == null || context.snap) {
      // A first frame, or a cut: straight onto the target, as the framing
      // does.
      held = _Held(ground: y, cameraY: y - spot);
      memory.extra[_key] = held;
    } else {
      var ground = held.ground ?? y;
      var falling = false;
      if (_standing(context) ?? true) {
        // Stairs, slopes, a landing higher or lower: the camera follows.
        ground = y;
      } else {
        // In the air. Below where it left the ground, it is falling; the
        // camera goes down with it.
        if (y > ground) {
          ground = y;
          falling = true;
        }
        // Too far above, it rises with it.
        final room = math.max(0.0, snap.jumpRoom) * h;
        if (y < ground - room) ground = y + room;
      }
      held.ground = ground;

      final ideal = ground - spot;
      final gap = ideal - held.cameraY;
      final dead = math.max(0.0, framing.deadZoneHeight) * h / 2;
      final owed = gap.abs() <= dead ? 0.0 : gap - gap.sign * dead;
      var next =
          held.cameraY +
          owed *
              CameraStage.damp(
                falling ? snap.fallDamping : framing.dampingY,
                dt,
              );
      // However lazily it follows, the target itself never leaves the
      // framing's soft zone.
      final soft =
          math.max(framing.softZoneHeight, framing.deadZoneHeight) * h / 2;
      final left = (y - spot) - next;
      if (left.abs() > soft) next = (y - spot) - left.sign * soft;
      held.cameraY = next;
    }

    // The framing starts next frame from where the camera really is.
    memory.position = Offset(memory.position.dx, held.cameraY);
    return state.copyWith(position: Offset(state.position.dx, held.cameraY));
  }

  /// Whether the camera's target stands on something: for a target group,
  /// whether every member that can say does. Null when nothing can say.
  static bool? _standing(CameraStageContext context) {
    final target = context.target;
    if (target == null) return null;
    final group = target.getComponent<CameraTargetGroupComponent>();
    if (group == null) return _stands(target);
    bool? all;
    for (final member in group.members) {
      for (final entity in context.brain.targets.resolveTargetAll(
        member.target,
        owner: target,
      )) {
        if (identical(entity, target)) continue;
        final stands = _stands(entity);
        if (stands == null) continue;
        if (!stands) return false;
        all = true;
      }
    }
    return all;
  }

  /// Whether [entity] stands on something, by its platformer controller,
  /// its character body or its dynamic rigid body; null when it has none.
  static bool? _stands(Entity entity) {
    final control = entity.getComponent<PlayerControlComponent>();
    if (control != null) return control.isGrounded;
    final character = entity.getComponent<CharacterBody2DComponent>();
    if (character != null) return character.isGrounded;
    final body = entity.getComponent<RigidBody2DComponent>();
    if (body != null && body.bodyType == Body2DType.dynamic) {
      return body.isGrounded;
    }
    return null;
  }

  static const Object _key = #cameraPlatformSnap;
}

/// What one camera remembers: the height its target last stood at, as
/// this stage keeps it, and where it left the camera.
class _Held {
  _Held({required this.ground, required this.cameraY});

  /// The target's y the camera is framing, or null to take it afresh.
  double? ground;

  /// The camera's y as this stage left it last frame.
  double cameraY;
}
