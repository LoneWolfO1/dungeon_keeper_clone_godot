class_name Creature
extends Node2D
signal arrived(creature)
signal hit(creature)  

var  job: Job
var  target: Vector2
var  indice: int = 1
enum State{IDLE,WALKING,DIGGING}
var  health: int
var  speed: float
var  dig_timer: float 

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
	modulate = (Color.BLUE)
	return state == State.IDLE

func _process(delta: float) -> void:
	match state:
		State.WALKING:
			modulate = (Color.RED)
			if indice < path_array.size():
				target = path_array[indice]
				
				var reach := 10.0
				if indice == path_array.size() - 1:
					reach = 1.0
				position = position.move_toward(target,speed * delta)
				
				if position.distance_to(target) < reach: 
					indice += 1
			else:
				state = State.DIGGING
				dig_timer = type.dig_interval
				arrived.emit(self) 
		State.DIGGING:
			modulate = (Color.GREEN)
			dig_timer -= delta
			if dig_timer <= 0:
				hit.emit(self)
				dig_timer = type.dig_interval
