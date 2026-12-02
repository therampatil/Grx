class_name PanoramaNode
extends Resource
## Lightweight data resource representing a single panoramic viewpoint in a corridor.

@export var node_id: String = ""
@export var display_name: String = ""
@export var panorama_texture: Texture2D
@export var depth_map: Texture2D
@export_range(0.05, 0.95, 0.01) var near_max_depth: float = 0.4
@export_range(0.10, 0.99, 0.01) var mid_max_depth: float = 0.75
@export var capture_position_world_m: Vector3 = Vector3.ZERO
@export_range(-180.0, 180.0, 0.5) var capture_heading_degrees: float = 0.0
@export_range(-180.0, 180.0, 0.5) var yaw_center_degrees: float = 0.0
@export var exit_forward_texture: Texture2D
@export var exit_back_texture: Texture2D
@export_range(1.0, 30.0, 0.5) var walkable_half_width_m: float = 2.0
