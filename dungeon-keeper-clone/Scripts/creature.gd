class_name Creature
extends CharacterBody2D

signal arrived(creature)
signal hit(creature)  
signal cell_changed(creature)

enum State{IDLE,WALKING,DIGGING,CHASE,ATTACK}

var  enemy: Creature
var  job: Job
var  target: Vector2
var  indice: int = 1
var  health: float
var  speed: float
var  dig_timer: float 
var  attack_timer: float
var  owner_id: int = 0
var  facing: Vector2 = Vector2.RIGHT.rotated(randf() * TAU)
var  world: World 
var  current_cell: Vector2i = Vector2i(-1, -1)
var knockback: Vector2
var look_timer: float
var tween


const SEPARATION_RADIUS : float = 10.0 
const PUSH_SPEED := 30.0
const KNOCKBACK_DECAY := 600.0

@export var debug_draw: bool = true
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
	attack_timer = type.attack_interval
	look_timer = type.look_interval

# Tells the world only when the creature enters a new cell, not every frame
func update_cell() -> void:
	var cell := world.conv_to_map(position)
	if cell != current_cell:
		current_cell = cell
		cell_changed.emit(self)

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

func find_enemy() -> Creature:
	var shortest_distance: float = 0
	var closest_target: Creature 
	for other in get_tree().get_nodes_in_group("creatures"):
		if (other.owner_id == self.owner_id or other == self):
			continue
		var distance := position.distance_to(other.position)
		var in_circle := distance < type.awareness_radius
		var dir_to_other := position.direction_to(other.position)
		var angle := absf(facing.angle_to(dir_to_other))
		var in_cone := distance <= type.vision_radius and angle <= deg_to_rad(type.vision_angle) / 2.0
		if in_circle or in_cone:
			if (closest_target == null or distance <= shortest_distance):
				shortest_distance = distance
				closest_target = other
	return closest_target

func die() -> void:
	if job != null:
		job.remove_worker(self)
	queue_free()

func take_damage(amount: float, push: Vector2):
	health -= amount
	knockback += push
	if tween : 
		tween.kill()
	tween = create_tween()
	tween.tween_property(self, "modulate", Color.RED, 0.1)
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)
	if health <= 0:
		die()

func _draw() -> void:
	if not debug_draw:
		return
	draw_arc(Vector2.ZERO, type.awareness_radius, 0, TAU, 32, Color(1, 1, 1, 0.6), 1.0)
	var half := deg_to_rad(type.vision_angle) / 2.0
	var r := type.vision_radius
	var c := Color(1, 1, 0, 0.6)
	draw_line(Vector2.ZERO, facing.rotated(-half) * r, c, 1.0)
	draw_line(Vector2.ZERO, facing.rotated(half) * r, c, 1.0)
	draw_arc(Vector2.ZERO, r, facing.angle() - half, facing.angle() + half, 24, c, 1.0)
	# facing direction
	draw_line(Vector2.ZERO, facing * 12, Color.CYAN, 2.0)

func _physics_process(delta: float) -> void:
	velocity = get_separation() * PUSH_SPEED
	velocity += knockback
	knockback = knockback.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)
	
	if type.can_fight and (state == State.IDLE or state == State.WALKING):
		var seen := find_enemy()
		if seen != null:
			enemy = seen
			state = State.CHASE

	
	match state:
		State.IDLE:
			look_timer -= delta 
			if look_timer <= 0:
				facing = facing.rotated(deg_to_rad(randf_range(-180, 180)))
				look_timer = randf_range(type.look_interval * 0.5, type.look_interval * 1.5)
		State.WALKING:
			if indice < path_array.size():
				target = path_array[indice]
				
				var reach := 10.0
				if indice == path_array.size() - 1:
					reach = 3.0
				velocity += position.direction_to(target) * min(speed, position.distance_to(target)/delta)
				facing = position.direction_to(target)
				if position.distance_to(target) < reach: 
					indice += 1
			else:
				if job != null:
					state = State.DIGGING
				else : 
					state = State.IDLE
				dig_timer = type.dig_interval
				arrived.emit(self) 
		State.DIGGING:
			#modulate = (Color.GREEN)
			dig_timer -= delta
			if dig_timer <= 0:
				hit.emit(self)
				dig_timer = type.dig_interval
		State.CHASE:
			if not is_instance_valid(enemy):
				enemy = null
				state = State.IDLE
			else:
				velocity += position.direction_to(enemy.position) * min(speed, position.distance_to(enemy.position)/delta)
				facing = position.direction_to(enemy.position)
				if position.distance_to(enemy.position) <= type.attack_range:
					state = State.ATTACK
					attack_timer = type.attack_interval
					
		State.ATTACK:
			if not is_instance_valid(enemy):
				enemy = null
				state = State.IDLE
			else:
				if position.distance_to(enemy.position) > type.attack_range * 1.25:
					state = State.CHASE
				facing = position.direction_to(enemy.position)
				attack_timer -= delta
				if attack_timer <= 0:
					attack_timer = type.attack_interval
					var push := position.direction_to(enemy.position) * type.knockback_strength
					enemy.take_damage(type.attack_damage,push)
	move_and_slide()
	update_cell()
	queue_redraw()
