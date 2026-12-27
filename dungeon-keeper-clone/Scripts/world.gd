class_name World
extends Node2D

# ==================== Variables ====================


var grid: Array = []
var astar := AStarGrid2D.new()
var noise := FastNoiseLite.new()
var jobs: Dictionary = {}
var wall_atlas: Dictionary = {}

@export var rock: TileType
@export var dug_floor: TileType
@export var gold: TileType

@onready var tile_map: TileMapLayer = $TileMapLayer
@onready var mark_layer: TileMapLayer = $MarkLayer


# ================== AUX ==========================

func conv_to_map(pos)-> Vector2i:
	return tile_map.local_to_map(pos)

func conv_to_local(pos) -> Vector2:
	return tile_map.to_local(pos)

func release_workers(job: Job):
	for worker in job.workers.duplicate():
		worker.job = null
		worker.path_array = []
		give_work(worker)
	job.workers.clear()

func get_neighbors(cell: Vector2i) -> Array[Vector2i]:
	return [Vector2i(cell.x-1, cell.y),
			Vector2i(cell.x+1, cell.y),
			Vector2i(cell.x, cell.y-1),
			Vector2i(cell.x, cell.y+1)]

func has_walkable_neighbor(cell: Vector2i) -> bool:
	var neighbors = get_neighbors(cell)
	for n in neighbors:
		if is_inside(n) and grid[n.x][n.y].type.walkable :
			return true
	return false 

func is_wall(cell: Vector2i) -> bool:
	if not is_inside(cell):
		return true
	return not grid[cell.x][cell.y].type.walkable

# ==================== Start ====================


func _ready() -> void:
	build_grid(100,100,rock)
	generate_terrain()
	build_astar()
	build_wall_atlas()
	draw_grid()



# ==================== Grid ====================


func build_grid(width: int,height: int , rock_type: TileType ) -> void:
	for x in width:
		grid.append([])
		for y in height:
			var tile := Tile.new()
			tile.type = rock_type
			grid[x].append(tile)



func is_inside(cell: Vector2i) -> bool:
		return cell.x >= 0 and cell.x < grid.size() \
		and cell.y >= 0 and cell.y < grid[0].size()


# ==================== Terrain Generation ====================


func generate_terrain() -> void:
	noise.seed = randi()
	noise.frequency = 0.3
	for x in grid.size():
		for y in grid[x].size():
			var value = noise.get_noise_2d(x, y)
			if (value >= 0.05):
				grid[x][y].type = dug_floor
				grid[x][y].marked = false
			else:
				if value <0:
					grid[x][y].type = rock
					grid[x][y].marked = false
				else:
					grid[x][y].type = gold
					grid[x][y].marked = false
			grid[x][y].health = grid[x][y].type.max_health




func restart():
	generate_terrain()
	mark_layer.clear()
	build_astar()
	draw_grid()
	jobs.clear()
	for imp in get_tree().get_nodes_in_group("creatures"):
		imp.queue_free()


# ==================== Draw ====================

func cell_mask(cell: Vector2i) -> int:
	var neighbors = [Vector2i(cell.x,cell.y-1),
					 Vector2i(cell.x+1,cell.y-1),
					 Vector2i(cell.x+1,cell.y),
					 Vector2i(cell.x+1,cell.y+1),
					 Vector2i(cell.x,cell.y+1),
					 Vector2i(cell.x-1,cell.y+1),
					 Vector2i(cell.x-1,cell.y),
					 Vector2i(cell.x-1,cell.y-1)]
	var mask := 0
	for i in neighbors.size():
		if is_wall(neighbors[i]):
			mask |= 1 << i
	return mask

func clean_mask(mask: int) -> int:
	for i in [1, 3, 5, 7]:
		var diagonal = 1 << i
		var side_a = 1 << (i - 1)
		var side_b = 1 << ((i + 1) % 8)
		var has_both_sides = (mask & side_a) != 0 and (mask & side_b) != 0
		if (mask & diagonal) != 0 and not has_both_sides:
			mask -= diagonal
	return mask

func build_wall_atlas() -> void:
	var n := 0
	for mask in range(256):
		if clean_mask(mask) == mask:
			wall_atlas[mask] = Vector2i(n % 8, n / 8)
			n += 1


func draw_grid() -> void:
	for x in grid.size():
		for y in grid[x].size():
			draw_cell(Vector2i(x, y))

func redraw_around(cell: Vector2i) -> void:
	for x in range(cell.x - 1, cell.x + 2):
		for y in range(cell.y - 1, cell.y + 2):
			if is_inside(Vector2i(x, y)):
				draw_cell(Vector2i(x, y))

func draw_cell(cell: Vector2i) -> void:
	var tile = grid[cell.x][cell.y]
	if tile.type == dug_floor:
		tile_map.set_cell(cell, 0, Vector2i(0, 0))
	elif tile.type == gold:
		tile_map.set_cell(cell, 0, Vector2i(0, 1))
	elif tile.type == rock:
		var mask := clean_mask(cell_mask(cell))
		tile_map.set_cell(cell, 1, wall_atlas[mask])


func update_selected_mark(x: int, y :int):
	var tile = grid[x][y]
	if tile.marked:
		mark_layer.set_cell(Vector2i(x, y), 0, Vector2i(1,1))
	else:
		mark_layer.erase_cell(Vector2i(x,y))


# ==================== ASTAR ====================


func build_astar() -> void:
	astar.region = Rect2i(0, 0, grid.size(), grid.size())
	astar.cell_size = Vector2(16, 16)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for x in grid.size():
		for y in grid[x].size():
			astar.set_point_solid(Vector2i(x, y), not grid[x][y].type.walkable)


# ==================== Select ====================

func cell_select(cell: Vector2i) -> void:
	if (is_inside(cell)):
		var tile = grid[cell.x][cell.y] 
		if (tile.type.diggable and not tile.marked):
			tile.marked = true
			update_selected_mark(cell.x,cell.y)
			var job := Job.new()
			job.cell = cell
			jobs[cell] = job

func mark_area(start: Vector2i,end: Vector2i):
	var range_x = range(min(start.x,end.x),max(end.x,start.x)+1)
	var range_y = range(min(start.y,end.y),max(end.y,start.y)+1)
	for x in range_x:
		for y in range_y:
			cell_select(Vector2i(x, y))
	give_work_to_all()

func cell_deselect(cell: Vector2i):
	if not is_inside(cell) or not jobs.has(cell):
		return
	var tile = grid[cell.x][cell.y] 
	var job: Job = jobs[cell]
	jobs.erase(cell)
	mark_layer.erase_cell(cell)
	tile.marked = false 
	release_workers(job)

func deselect_area(start: Vector2i,end: Vector2i):
	var range_x = range(min(start.x,end.x),max(end.x,start.x)+1)
	var range_y = range(min(start.y,end.y),max(end.y,start.y)+1)
	for x in range_x:
		for y in range_y:
			cell_deselect(Vector2i(x, y))


# ==================== Creatures ====================


func get_best_path(inicial_pos: Vector2i,selected_pos: Vector2i) -> PackedVector2Array:
	var neighbors: = get_neighbors(selected_pos)
	var path
	var best: Array = []
	var pts := PackedVector2Array()
	for n in neighbors:
		if (!is_inside(n)):
			continue
		path = astar.get_id_path(inicial_pos,n)
		if (path.is_empty()):
			continue
		if (best.is_empty() or path.size() <= best.size()):
			best = path
	if best.is_empty() : return pts
	for p in best:
			pts.append(tile_map.map_to_local(p))
	pts.append(dig_spot(best.back(),selected_pos))
	return pts 

func find_path_to_point(from: Vector2, to: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var from_cell: Vector2i= conv_to_map(from)
	var to_cell:Vector2i = conv_to_map(to)
	if is_inside(from_cell) and is_inside(to_cell) and grid[to_cell.x][to_cell.y].type.walkable:
		var path:= astar.get_id_path(from_cell,to_cell)
		if (path.is_empty()):
			return pts
		for p in path:
			pts.append(tile_map.map_to_local(p))
		pts.push_back(to)
		return pts
	else: return pts


func dig_spot(last_cell: Vector2i,wall_cell: Vector2i) -> Vector2:
	var dir : Vector2 = Vector2(wall_cell - last_cell).normalized()
	var sideways := dir.orthogonal()
	var center_pos = tile_map.map_to_local(last_cell)
	return center_pos + dir * 4 + sideways * randf_range(-6, 6)

func spawn_creature(pos: Vector2,creature_scene: PackedScene,owner_id: int) -> void:
	var cell = conv_to_map(pos)
	if is_inside(cell):
		var tile = grid[cell.x][cell.y]
		if tile.type.walkable:
			var creature = creature_scene.instantiate()
			creature.position = pos
			creature.owner_id = owner_id
			creature.world = self
			add_child(creature)
			creature.hit.connect(on_creature_hit)
			creature.add_to_group("creatures")
			give_work(creature)


func give_work(creature: Creature):
	if not creature.is_idle() or !creature.type.can_dig: 
		return
	var from_cell = conv_to_map(conv_to_local(creature.position))
	var job = find_job(from_cell)
	if job == null : 
		return
	var path = get_best_path(from_cell, job.cell)
	if path.is_empty() : 
		return 
	job.add_worker(creature)
	creature.job = job
	creature.path_array = path


func find_job(creature_position: Vector2i ) -> Job:
	var shortest_distance: int = 0
	var closest_target: Job 
	for job in jobs.values():
		if !job.has_free_slot():
			continue
		if !has_walkable_neighbor(job.cell):
			continue
		var target_creature_distance = creature_position.distance_squared_to(job.cell)
		if (closest_target == null or target_creature_distance <= shortest_distance):
			shortest_distance = target_creature_distance
			closest_target = job
	return closest_target


func on_creature_hit(creature: Creature):
	var job:Job = creature.job
	if job == null:
		return
	var cell := job.cell
	var tile = grid[cell.x][cell.y] 
	tile.health = tile.health - creature.type.dig_damage 
	if tile.health <= 0 :
		if tile.type == gold:
			GameState.add_gold(creature.owner_id,10)
		tile.type = dug_floor
		tile.marked = false
		update_selected_mark(cell.x,cell.y)
		redraw_around(cell)
		astar.set_point_solid(cell,false)
		jobs.erase(cell)
		release_workers(job)
		give_work_to_all()

func give_work_to_all():
	for imp in get_tree().get_nodes_in_group("creatures"):
		give_work(imp)
