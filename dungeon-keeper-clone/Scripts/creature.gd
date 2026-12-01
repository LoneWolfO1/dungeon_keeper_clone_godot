class_name Creature
extends CharacterBody2D
signal arrived(creature)
signal hit(creature)  

var  job: Job
var  target: Vector2
var  indice: int = 1
enum State{IDLE,WALKING,DIGGING}
var  health: int
var  speed: float
var  dig_timer: float 
var  owner_id: int = 0

const SEPARATION_RADIUS : float = 10.0 
const PUSH_SPEED := 30.0


@export var type: CreatureType
@export var path_array: PackedVector2Array:
			set(value):
				path_array = value
				indice = 1
				#print("value:",value)
				if (path_array.is_empty()):
					state = State.IDLE
				else:
					state = State.WALKING

var state: State = State.IDLE

func _ready() -> void:
	speed = randf_range(type.min_speed, type.max_speed)
	health = type.max_health
	dig_timer = type.dig_interval

func is_idle() -> bool:
	return state == State.IDLE

func get_separation() -> Vector2:
	var others := get_tree().get_nodes_in_group("creatures")
	var push:= Vector2.ZERO
	for other in others:
		if other == self : continue
		var distance := position.distance_to(other.position)
		if distance < SEPARATION_RADIUS :
			var dir: Vector2 = other.position.direction_to(position)
			if distance == 0: 
				dir = (Vector2.RIGHT.rotated(randf() * TAU))
			push += dir * ((SEPARATION_RADIUS - distance) / SEPARATION_RADIUS)
	return push


func _physics_process(delta: float) -> void:
	velocity = get_separation() * PUSH_SPEED
	match state:
		State.IDLE:
			pass#modulate = (Color.BLUE)
		State.WALKING:
			#modulate = (Color.RED)
			if indice < path_array.size():
				target = path_array[indice]
				
				var reach := 10.0
				if indice == path_array.size() - 1:
					reach = 3.0
				velocity += position.direction_to(target) * min(speed, position.distance_to(target)/delta)
				
				if position.distance_to(target) < reach: 
					indice += 1
			else:
				state = State.DIGGING
				dig_timer = type.dig_interval
				arrived.emit(self) 
		State.DIGGING:
			#modulate = (Color.GREEN)
			dig_timer -= delta
			if dig_timer <= 0:
				hit.emit(self)
				dig_timer = type.dig_interval
	move_and_slide()
