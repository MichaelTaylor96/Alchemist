extends GutTest
## Tests for the F4 sandbox panel's tools.

var level: Node2D
var grid: WorldGrid
var reactions: Reactions
var spills: Spills
var inventory: Inventory
var panel: SandboxPanel


func before_each() -> void:
	level = Node2D.new()
	add_child_autofree(level)
	grid = WorldGrid.new()
	grid.setup(Rect2i(0, 0, 20, 20), [])
	grid.cooling = 0.0
	level.add_child(grid)
	spills = Spills.new()
	level.add_child(spills)
	reactions = Reactions.new()
	reactions.grid = grid
	level.add_child(reactions)
	reactions.set_process(false)
	inventory = Inventory.new()
	level.add_child(inventory)
	panel = SandboxPanel.new()
	panel.inventory = inventory
	panel.spills = spills
	panel.grid = grid
	panel.reactions = reactions
	level.add_child(panel)


func after_each() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false


func test_loads_every_ingredient() -> void:
	var names: Array = panel._ingredients.map(func(i: Ingredient) -> String: return i.display_name)
	assert_has(names, "Vitriol")
	assert_has(names, "Ember Tincture")


func test_spawn_drops_the_chosen_ingredient() -> void:
	var names: Array = panel._ingredients.map(func(i: Ingredient) -> String: return i.display_name)
	panel._ingredient_picker.selected = names.find("Lye")
	panel._volume.value = 30.0
	panel.spawn(Vector2(100, 100))
	var spill: Spill = spills.get_child(0)
	assert_almost_eq(spill.chamber.total(), 30.0, 0.01)
	assert_almost_eq(spill.chamber.ph, 12.0, 0.01)


func test_erase_removes_what_is_under_the_mouse() -> void:
	panel.spawn(Vector2(100, 100))
	panel.spawn(Vector2(250, 250))
	panel.erase(Vector2(102, 100))
	assert_true(spills.get_child(0).is_queued_for_deletion())
	assert_false(spills.get_child(1).is_queued_for_deletion())


func test_heat_and_cold_brushes() -> void:
	panel.tool = SandboxPanel.Tool.HEAT
	panel._paint(Vector2(88, 88), 0.5)
	assert_gt(grid.temperature_at(Vector2(88, 88)), Heat.AMBIENT + 10.0)
	panel.tool = SandboxPanel.Tool.COLD
	panel._paint(Vector2(250, 250), 0.5)
	assert_lt(grid.temperature_at(Vector2(250, 250)), Heat.AMBIENT - 10.0)


func test_charge_brush() -> void:
	panel.tool = SandboxPanel.Tool.CHARGE
	panel._paint(Vector2(88, 88), 0.1)
	assert_gt(grid.charge_at(Vector2(88, 88)), 20.0)


func test_place_and_erase_a_prop() -> void:
	var dummy := panel.place("Test dummy", Vector2(150, 150))
	assert_not_null(dummy.get_node_or_null("Creature"))
	panel.erase(Vector2(150, 150))
	assert_true(dummy.is_queued_for_deletion())


func test_inspect_shows_every_dial() -> void:
	panel.spawn(Vector2(100, 100))
	var text := panel.describe_at(Vector2(100, 100))
	for word in ["Spill", "°C", "pH", "charge", "mana", "g/mL", "Ground"]:
		assert_string_contains(text, word)


func test_refill_pouch() -> void:
	var ember: Ingredient = load("res://data/ingredients/ember_tincture.tres")
	inventory.starting_ingredients = {ember: 50.0}
	inventory.ingredients = {}
	inventory.refill()
	assert_almost_eq(inventory.volume_of(ember), 50.0, 0.01)


func test_step_runs_one_tick_while_paused() -> void:
	get_tree().paused = true
	var ember: Ingredient = load("res://data/ingredients/ember_tincture.tres")
	var amounts: Dictionary[Ingredient, float] = {ember: 20.0}
	var spill: Spill = spills.add(Vector2(88, 88), amounts, 1.0, Levels.at(200.0))[0]
	var event := InputEventAction.new()
	event.action = "sandbox_step"
	event.pressed = true
	panel._unhandled_input(event)
	get_tree().paused = false
	assert_lt(spill.chamber.volume_of(ember), 20.0, "one tick of burning")
