class_name CreatureType
extends Resource

@export var can_fight:bool = true
@export var can_dig: bool = false
@export var max_health: int = 10
@export var min_speed: float = 96.0
@export var max_speed: float = 120.0
@export var dig_damage: float = 5
@export var dig_interval: float = 0.5
@export var attack_range: float
@export var attack_damage: float
@export var attack_interval: float
@export var awareness_radius: float = 64.0
@export var vision_angle: float = 160.0
@export var vision_radius: float = 90.0
