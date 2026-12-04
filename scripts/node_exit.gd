class_name NodeExit
extends Resource
## Directional edge or doorway portal connecting one PanoramaNode to another
## in the branching neighborhood graph.

enum ExitType { EDGE_NORTH, EDGE_SOUTH, EDGE_EAST, EDGE_WEST, DOOR_PORTAL }

@export var target_node_id: String = ""
@export var direction_label: String = ""
@export var exit_type: ExitType = ExitType.EDGE_EAST
## Center of the trigger zone in the source node's local 3D coordinates (y = ground_y).
@export var trigger_position_local: Vector3 = Vector3.ZERO
## Radius in meters around trigger_position_local to activate the transition.
@export_range(0.3, 4.0, 0.1) var trigger_radius_m: float = 0.85
## Character spawn position in the destination node's local 3D coordinates.
@export var spawn_position_local: Vector3 = Vector3(0.0, -1.2, -4.0)
## Optional yaw adjustment applied cleanly during node transition.
@export_range(-180.0, 180.0, 1.0) var yaw_offset_degrees: float = 0.0
## True if crossing this exit traverses a signalized crosswalk.
@export var requires_walk_signal: bool = false
