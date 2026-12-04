class_name PanoramaNode
extends Resource
## Data resource representing a single panoramic viewpoint inside the
## branching neighborhood graph (streets, 4-way intersections, parks, and interiors).

enum EnvironmentType { OUTDOOR_STREET, INTERSECTION, SIDEWALK, PARK_PLAZA, INDOOR_ROOM }

@export var node_id: String = ""
@export var display_name: String = ""
@export var street_name: String = ""
@export var environment_type: EnvironmentType = EnvironmentType.OUTDOOR_STREET
@export var is_indoor: bool = false
@export var panorama_texture: Texture2D
@export var depth_map: Texture2D
@export var emissive_mask: Texture2D
@export_range(0.05, 0.95, 0.01) var near_max_depth: float = 0.32
@export_range(0.10, 0.99, 0.01) var mid_max_depth: float = 0.96
@export var capture_position_world_m: Vector3 = Vector3.ZERO
@export_range(-180.0, 180.0, 0.5) var capture_heading_degrees: float = 0.0
@export_range(-180.0, 180.0, 0.5) var yaw_center_degrees: float = 0.0
@export var gps_lat: float = 37.7749
@export var gps_lon: float = -122.4194
## Full 2D XZ walkable rectangle in node-local coordinates (centered near x=0, z=-4).
@export var walkable_bounds_xz: Rect2 = Rect2(-3.5, -7.0, 7.0, 6.0)
## Local XZ collision boxes (parked cars, counters, planters, walls) inside this node.
@export var obstacle_boxes_xz: Array[Rect2] = []
## Branching outgoing exits (N/S/E/W edges and indoor/outdoor door portals).
@export var exits: Array[NodeExit] = []
## Legacy linear fields retained for backwards compatibility with older test scenes.
@export var exit_forward_texture: Texture2D
@export var exit_back_texture: Texture2D
@export_range(1.0, 30.0, 0.5) var walkable_half_width_m: float = 3.5
