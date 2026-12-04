class_name Level
extends Node2D
## Builds a playable level from a text map (see tools/level/make_gloamwood.py
## for the legend): terrain tiles with normal maps, walls with collision and
## light occluders, props, creatures, lighting and the HUD. Everything the
## chemistry needs (WorldGrid, Reactions, Spills) is set up the same way as in
## the sandbox room, so all ingredient rules work here unchanged.

const TILE := 16
const TERRAIN := preload("res://assets/art/tiles/terrain.png")
const TERRAIN_N := preload("res://assets/art/tiles/terrain_n.png")
const PLAYER_SCENE := preload("res://game/player/player.tscn")
const HUD_SCENE := preload("res://game/ui/hud/hud.tscn")
const BENCH_SCENE := preload("res://game/ui/mixing/mixing_bench.tscn")
const TREE_SHADER := preload("res://game/fx/sway.gdshader")

## Atlas rows in terrain.png.
enum Row { GRASS, PATH, FLAG, FOREST, WALL_FACE, WALL_TOP, THICKET_FACE, THICKET_TOP }

const GROUND := {".": Row.GRASS, ",": Row.PATH, "_": Row.FLAG, ":": Row.FOREST}
const SOLID := ["#", "T"]

@export_file("*.txt") var map_path := "res://game/levels/gloamwood.txt"
## The colour of unlit areas. Lights add to it.
@export var darkness := Color(0.17, 0.19, 0.3)
## What the pouch holds at the start of the chapter, in mL.
@export var starting_pouch: Dictionary[Ingredient, float] = {}
@export var starting_flasks := 3

var rows: PackedStringArray
var size_cells := Vector2i.ZERO
var floor_layer: TileMapLayer
var walls_layer: TileMapLayer
var entities: Node2D
var decor: Node2D
var spills: Spills
var grid: WorldGrid
var reactions: Reactions
var player: Player
var hud: CanvasLayer
var bench_ui: CanvasLayer
var start_position := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	Game.in_chapter = true
	_rng.seed = 1234
	_load_map()
	_build_lighting()
	_build_tiles()
	_build_world_systems()
	_build_things()
	_build_trees_and_decor()
	_build_player_and_ui()
	_build_atmosphere()
	Game.in_chapter = true
	if Game.checkpoint == start_position:
		_intro()
	Sfx.music(&"music_gloamwood")
	Sfx.ambience(&"amb_forest")


func _exit_tree() -> void:
	Game.in_chapter = false


# ---------------------------------------------------------------- map

func _load_map() -> void:
	var text := FileAccess.get_file_as_string(map_path)
	rows = text.strip_edges(false, true).split("\n")
	size_cells = Vector2i(rows[0].length(), rows.size())


func char_at(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return "T"
	return rows[cell.y][cell.x]


## The terrain under a cell: things stand on whatever is to their left.
func terrain_at(cell: Vector2i) -> String:
	var c := cell
	for i in 6:
		var ch := char_at(c)
		if GROUND.has(ch) or ch in SOLID or ch == "=":
			return "." if ch in SOLID or ch == "=" else ch
		c.x -= 1
	return "."


func is_solid_terrain(cell: Vector2i) -> bool:
	return char_at(cell) in SOLID


func cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell) * TILE + Vector2(TILE, TILE) * 0.5


func cell_bottom(cell: Vector2i) -> Vector2:
	return Vector2(cell) * TILE + Vector2(TILE * 0.5, TILE - 2)


# ---------------------------------------------------------------- tiles

func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.add_occlusion_layer()
	var tex := CanvasTexture.new()
	tex.diffuse_texture = TERRAIN
	tex.normal_texture = TERRAIN_N
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	var h := TILE / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	var lip := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, -h + 5), Vector2(-h, -h + 5)])
	# Ruin wall tops block light with a cross through the middle of the tile,
	# so the half facing a light is lit and walls still cast shadows.
	var bar_h := PackedVector2Array([Vector2(-h, -2), Vector2(h, -2), Vector2(h, 2), Vector2(-h, 2)])
	var bar_v := PackedVector2Array([Vector2(-2, -h), Vector2(2, -h), Vector2(2, h), Vector2(-2, h)])
	for r in 8:
		for c in 4:
			var coords := Vector2i(c, r)
			src.create_tile(coords)
			var td := src.get_tile_data(coords, 0)
			if r >= Row.WALL_FACE:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, square)
				var shapes: Array[PackedVector2Array] = []
				match r:
					Row.THICKET_TOP: shapes = [square]
					Row.WALL_TOP: shapes = [bar_h, bar_v]
					_: shapes = [lip]
				td.set_occluder_polygons_count(0, shapes.size())
				for i in shapes.size():
					var occ := OccluderPolygon2D.new()
					occ.polygon = shapes[i]
					td.set_occluder_polygon(0, i, occ)
	return ts


func _build_tiles() -> void:
	var ts := _make_tileset()
	floor_layer = TileMapLayer.new()
	floor_layer.name = "Floor"
	floor_layer.tile_set = ts
	floor_layer.z_index = -10
	add_child(floor_layer)
	walls_layer = TileMapLayer.new()
	walls_layer.name = "Walls"
	walls_layer.tile_set = ts
	walls_layer.z_index = -9
	walls_layer.occlusion_enabled = true
	add_child(walls_layer)
	for y in size_cells.y:
		for x in size_cells.x:
			var cell := Vector2i(x, y)
			var ch := char_at(cell)
			var v := _variant(cell)
			if ch == "#" or ch == "T":
				var open_below := not is_solid_terrain(cell + Vector2i.DOWN)
				var row: int
				if ch == "#":
					row = Row.WALL_FACE if open_below else Row.WALL_TOP
				else:
					row = Row.THICKET_FACE if open_below else Row.THICKET_TOP
				walls_layer.set_cell(cell, 0, Vector2i(v, row))
				floor_layer.set_cell(cell, 0, Vector2i(v, Row.FOREST))
			else:
				floor_layer.set_cell(cell, 0, Vector2i(v, GROUND[terrain_at(cell)]))


func _variant(cell: Vector2i) -> int:
	return int(abs(hash(cell))) % 4


# ---------------------------------------------------------------- systems

func _build_lighting() -> void:
	var cm := CanvasModulate.new()
	cm.color = darkness
	add_child(cm)
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.04))


func _build_world_systems() -> void:
	spills = Spills.new()
	spills.name = "Spills"
	spills.z_index = -5
	add_child(spills)
	grid = WorldGrid.new()
	grid.name = "WorldGrid"
	grid.walls = walls_layer
	add_child(grid)
	reactions = Reactions.new()
	reactions.name = "Reactions"
	reactions.grid = grid
	add_child(reactions)
	var sim_fx := SimFx.new()
	sim_fx.name = "SimFx"
	sim_fx.grid = grid
	add_child(sim_fx)
	entities = Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	add_child(entities)
	decor = Node2D.new()
	decor.name = "Decor"
	decor.z_index = -6
	add_child(decor)


# ---------------------------------------------------------------- things

func _build_things() -> void:
	var door_done := {}
	for y in size_cells.y:
		for x in size_cells.x:
			var cell := Vector2i(x, y)
			var ch := char_at(cell)
			if GROUND.has(ch) or ch in SOLID:
				continue
			var at := cell_bottom(cell)
			match ch:
				"@": start_position = cell_center(cell)
				"F": _add(Campfire.new(), at)
				"B": _add(AlchemyBench.new(), at)
				"L": _add(Lectern.create(_lore_for(cell)), at)
				"e": _add(Harvestable.create(&"ember"), at)
				"f": _add(Harvestable.create(&"frost"), at)
				"m": _add(Harvestable.create(&"moon"), at)
				"h": _add(Harvestable.create(&"heart"), at)
				"g": _add(Harvestable.create(&"gale"), at)
				"p": _add(Harvestable.create(&"bog"), at)
				"q": _add(Harvestable.create(&"spark"), at)
				"w": _add(Harvestable.create(&"brine"), at)
				"k": _add(FlaskPickup.new(), at)
				"S": _add(Enemy.create(Enemy.Kind.SHAMBLER), at)
				"W": _add(Enemy.create(Enemy.Kind.WISP), at)
				"R": _add(Enemy.create(Enemy.Kind.WARDEN), at)
				"x": _add(Bramble.new(), at)
				"X": _add(Bramble.create_warden_thorn(), at)
				"i": _add(IceWall.new(), at)
				"D":
					_add(RuneDoor.new(), Vector2(cell) * TILE + Vector2(TILE, TILE - 1))
				"P": _add(CopperPlate.new(), cell_center(cell))
				"=": _add(Grate.new(), at)
				"Z": _add(Shrine.new(), at)
				"b": _add(Brazier.create(_rng.randf() < 0.5 or cell.y < 28), at)
				"o": _add(Decoration.create("rock_%d" % _rng.randi_range(0, 1), true), at)
				"u": _add(Decoration.create_mushrooms(_rng.randf() < 0.7), at)
				"c": _add(Decoration.create("pillar", true), at)
				"v": _add(Decoration.create("pillar_broken", true), at)
				"r": _add(Decoration.create("grave_%d" % _rng.randi_range(0, 1), true), at)
				"l": _add(Decoration.create("log", true), at)
				"n": _add(Decoration.create("bones", false), at)
				"t": _add(Decoration.create_tree(_rng.randi_range(0, 2), TREE_SHADER), at)


func _add(node: Node2D, at: Vector2) -> Node2D:
	node.position = at
	entities.add_child(node)
	return node


## Lore text for the lectern in a given cell, in reading order across the map.
func _lore_for(cell: Vector2i) -> Dictionary:
	return LoreText.for_cell(cell)


# ---------------------------------------------------------------- trees

func _build_trees_and_decor() -> void:
	var taken := {}
	for y in size_cells.y:
		for x in size_cells.x:
			var cell := Vector2i(x, y)
			var ch := char_at(cell)
			if ch == "T":
				if _near_open(cell, 2) and not _taken(taken, cell, 2) and _rng.randf() < 0.75:
					taken[cell] = true
					var tree := Decoration.create_tree(_rng.randi_range(0, 2), TREE_SHADER, false)
					tree.position = cell_bottom(cell) + Vector2(_rng.randf_range(-3, 3), 0)
					entities.add_child(tree)
			elif GROUND.has(ch):
				_scatter(cell, ch)


func _near_open(cell: Vector2i, reach: int) -> bool:
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			if not is_solid_terrain(cell + Vector2i(dx, dy)):
				return true
	return false


func _taken(taken: Dictionary, cell: Vector2i, spacing: int) -> bool:
	for dy in range(-spacing + 1, spacing):
		for dx in range(-spacing + 1, spacing):
			if taken.has(cell + Vector2i(dx, dy)):
				return true
	return false


func _scatter(cell: Vector2i, ch: String) -> void:
	var base := Vector2(cell) * TILE
	var r := _rng.randf()
	if ch == "." and r < 0.45:
		var s := Sprite2D.new()
		s.texture = load("res://assets/art/props/tuft_%d.png" % _rng.randi_range(0, 3))
		s.position = base + Vector2(_rng.randf_range(3, 13), _rng.randf_range(4, 12))
		decor.add_child(s)
	elif ch == ":" and r < 0.3:
		var s := Sprite2D.new()
		s.texture = load("res://assets/art/props/fern_%d.png" % _rng.randi_range(0, 1))
		s.position = base + Vector2(_rng.randf_range(4, 12), _rng.randf_range(4, 12))
		decor.add_child(s)
	elif ch == ",":
		# Grass creeping over the edges of the path softens the seam.
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := char_at(cell + d)
			if n == "." or n == ":":
				for k in 2:
					var s := Sprite2D.new()
					s.texture = load("res://assets/art/props/tuft_%d.png" % _rng.randi_range(0, 3))
					var along := _rng.randf_range(2, 14)
					var edge := Vector2(along, _rng.randf_range(1, 4)) if d == Vector2i.UP else Vector2(along, _rng.randf_range(12, 15)) if d == Vector2i.DOWN else Vector2(_rng.randf_range(1, 4), along) if d == Vector2i.LEFT else Vector2(_rng.randf_range(12, 15), along)
					s.position = base + edge
					decor.add_child(s)
	if (ch == "." or ch == ":") and _rng.randf() < 0.06 and _near_wall(cell):
		var b := Decoration.create("bush_%d" % _rng.randi_range(0, 1), false)
		b.position = cell_bottom(cell)
		entities.add_child(b)


func _near_wall(cell: Vector2i) -> bool:
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if char_at(cell + d) == "T":
			return true
	return false


# ---------------------------------------------------------------- player

func _build_player_and_ui() -> void:
	player = PLAYER_SCENE.instantiate()
	var inv: Inventory = player.get_node("Inventory")
	inv.starting_ingredients = starting_pouch.duplicate()
	inv.flask_count = starting_flasks
	if Game.checkpoint != Vector2.INF:
		player.position = Game.checkpoint
	else:
		player.position = start_position
		Game.checkpoint = start_position
	entities.add_child(player)
	var cam: Camera2D = player.get_node("Camera2D")
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = size_cells.x * TILE
	cam.limit_bottom = size_cells.y * TILE

	hud = HUD_SCENE.instantiate()
	hud.hands = player.get_node("VesselHands")
	hud.creature = player.get_node("Creature")
	add_child(hud)
	bench_ui = BENCH_SCENE.instantiate()
	bench_ui.inventory = inv
	bench_ui.require_station = true
	add_child(bench_ui)
	add_child(PauseMenu.new())


func _intro() -> void:
	await get_tree().create_timer(1.2).timeout
	Game.notify("The Gloamwood. Somewhere beyond it waits the Phoenix Ember.", Color(0.95, 0.85, 0.6))
	await get_tree().create_timer(3.5).timeout
	Game.notify("Read the notes by the camp, and gather what grows here.", Color(0.85, 0.8, 0.7))


# ---------------------------------------------------------------- atmosphere

func _build_atmosphere() -> void:
	var amb := Ambience.new()
	amb.name = "Ambience"
	amb.level = self
	add_child(amb)
