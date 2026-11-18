library;

import 'package:just_game_engine/just_game_engine.dart';

/// Platform snapping: a platformer camera's height follows the ground its
/// target stands on, not every jump.
///
/// Put it on a virtual camera beside the engine's `CameraFramingComponent`.
/// It takes over the framing's vertical axis (still with the framing's
/// screen Y, dead zone, soft zone and vertical damping) and leaves the
/// horizontal one, lookahead and all, to the framing:
///
/// * **On the ground** the camera eases to where the target stands, so
///   stairs, slopes and a landing on a higher ledge are followed.
/// * **In the air** it holds the height the target left the ground at.
///   A jump that comes back down where it started does not move the camera.
/// * **Higher than [jumpRoom]** above that height (a double jump, a
///   spring) the camera rises with the target, so it stays on screen.
/// * **Below that height** (off a ledge, into a pit) the camera follows
///   down over [fallDamping], so what the target falls toward is in view.
///
/// The target's vertical velocity never leads the shot: framing's
/// lookahead reaches only sideways while this is on the camera.
///
/// A target that is a `CameraTargetGroupComponent` counts as on the ground
/// when every member that can say so is: one player jumping does not bounce
/// the camera for the others. Whether an entity stands is read from its
/// `PlayerControlComponent`, else its `CharacterBody2DComponent`, else its
/// dynamic `RigidBody2DComponent`; a target that has none of them is
/// followed as if always on the ground.
///
/// Does nothing on a camera without `CameraFramingComponent`, or whose
/// framing does not follow Y.
class CameraPlatformSnapComponent extends Component {
  /// By default the target may rise 0.35 of the view's height above the
  /// ground it left before the camera rises, and a fall is caught over 0.15
  /// seconds.
  CameraPlatformSnapComponent({this.jumpRoom = 0.35, this.fallDamping = 0.15});

  /// How far the target may rise above the height it left the ground at
  /// before the camera rises too, as a fraction of the view's height. A
  /// jump that stays under it does not move the camera at all. The
  /// framing's soft zone still has the last word: the target never leaves
  /// it.
  double jumpRoom;

  /// Seconds for the camera to close 99% of the gap while the target falls
  /// below the height it left the ground at. Shorter than the framing's
  /// vertical damping, so the camera keeps up with a fall; `0` is rigid.
  double fallDamping;

  @override
  String toString() =>
      'CameraPlatformSnap(jumpRoom: $jumpRoom, fallDamping: $fallDamping)';
}
