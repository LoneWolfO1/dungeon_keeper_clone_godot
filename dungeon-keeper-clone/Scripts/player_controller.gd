# player_controller.gd
extends Node2D

@export var world: Node2D
@export var imp_scene: PackedScene
@export var knight_scene: PackedScene
@export var goblin_scene: PackedScene
@export var owner_id: int = 0

var selected_scene: PackedScene 
var start_selection: Vector2
var end_selection: Vector2
var pressed: bool = false

func _ready() -> void:
	selected_scene = imp_scene


func _draw() -> void:
	if pressed:
		var pos = Vector2(min(start_selection.x, end_selection.x), min(start_selection.y, end_selection.y))
		var size = Vector2(abs(start_selection.x - end_selection.x), abs(start_selection.y - end_selection.y))
		draw_rect(Rect2(pos, size), Color(1, 0.04, 0, 0.3), true)

func _process(_delta: float) -> void:
	if Input.is_action_just_released("restart"):
		world.restart()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			selected_scene = imp_scene
		elif event.keycode == KEY_2:
			selected_scene = goblin_scene
		elif event.keycode == KEY_3:
			selected_scene = knight_scene
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if event.shift_pressed:
				world.spawn_creature(get_global_mouse_position(),selected_scene,1)
			else:
				world.spawn_creature(get_global_mouse_position(), selected_scene, owner_id)
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				for creature in get_tree().get_nodes_in_group("creatures"):
					if creature.owner_id != owner_id or not creature.type.can_fight:
						continue
					creature.path_array = world.find_path_to_point(creature.position,get_global_mouse_position())
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				start_selection = get_global_mouse_position()
				end_selection = start_selection
				pressed = true
			else:
				pressed = false
				if not event.shift_pressed:
					world.mark_area(world.conv_to_map(start_selection), world.conv_to_map(end_selection))
				else:
					world.deselect_area(world.conv_to_map(start_selection), world.conv_to_map(end_selection))
			queue_redraw()
	if event is InputEventMouseMotion and pressed:
		end_selection = get_global_mouse_position()
		queue_redraw()


func _on_imp_button_pressed() -> void:
	selected_scene = imp_scene


func _on_goblin_button_pressed() -> void:
	selected_scene = goblin_scene


func _on_knight_button_pressed() -> void:
	selected_scene = knight_scene
