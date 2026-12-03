extends GutTest
## Tests for electric charge: fading, running through conductive spills, the
## charge trigger, and shocks.

var grid: WorldGrid
var reactions: Reactions
var spills: Spills


func before_each() -> void:
	var level := Node2D.new()
	add_child_autofree(level)
	grid = WorldGrid.new()
	grid.setup(Rect2i(0, 0, 20, 20), [])
	level.add_child(grid)
	spills = Spills.new()
	level.add_child(spills)
	reactions = Reactions.new()
	reactions.grid = grid
	level.add_child(reactions)
	reactions.set_process(false)  # Tests call tick() themselves.


## The point at the middle of a cell.
func center(x: int, y: int) -> Vector2:
	return Vector2(x * 16 + 8, y * 16 + 8)


func ingredient(file: String) -> Ingredient:
	return load("res://data/ingredients/%s.tres" % file)


## Pours a small Brine spill on each cell from (x0, y) to (x1, y), making a wire.
func brine_line(x0: int, x1: int, y: int) -> void:
	for x in range(x0, x1 + 1):
		var amounts: Dictionary[Ingredient, float] = {ingredient("brine"): 4.0}
		spills.add(center(x, y), amounts)


func test_charge_fades() -> void:
	grid.add_charge(center(5, 5), 100.0)
	for i in 10:
		grid.step_charge()
	assert_lt(grid.charge_at(center(5, 5)), 30.0, "most of it is gone after a second")


func test_charge_stays_put_on_dry_ground() -> void:
	grid.add_charge(center(5, 5), 100.0)
	grid.step_charge()
	assert_eq(grid.charge_at(center(6, 5)), 0.0)


func test_charge_is_capped() -> void:
	grid.add_charge(center(5, 5), 500.0)
	assert_eq(grid.charge_at(center(5, 5)), WorldGrid.MAX_CHARGE)


func test_charge_runs_along_a_brine_line() -> void:
	brine_line(2, 12, 5)
	reactions.tick()  # marks the line conductive
	grid.add_charge(center(2, 5), 100.0)
	reactions.tick()
	assert_gt(grid.charge_at(center(12, 5)), 50.0, "the far end got it")


func test_a_gap_breaks_the_wire() -> void:
	brine_line(2, 5, 5)
	brine_line(9, 12, 5)
	reactions.tick()
	grid.add_charge(center(2, 5), 100.0)
	reactions.tick()
	assert_eq(grid.charge_at(center(12, 5)), 0.0)


func test_a_spill_picks_up_charge_from_the_ground() -> void:
	var trigger := PropertyTrigger.new()
	trigger.property = Property.Kind.CHARGE
	trigger.value = 30.0
	var amounts: Dictionary[Ingredient, float] = {ingredient("brine"): 20.0}
	var spill: Spill = spills.add(center(3, 3), amounts)[0]
	var context := RuleContext.new()
	context.chamber = spill.chamber
	assert_false(trigger.fires(context))
	grid.add_charge(center(3, 3), 60.0)
	reactions.tick()
	assert_true(trigger.fires(context), "the spill took on the ground's charge")


func test_charge_in_a_mixture_fades() -> void:
	var amounts: Dictionary[Ingredient, float] = {ingredient("brine"): 20.0}
	var spill: Spill = spills.add(center(3, 3), amounts)[0]
	spill.chamber.charge = 80.0
	for i in 20:
		reactions.tick()
	assert_lt(spill.chamber.charge, 10.0)


func test_spark_salt_shatter_charges_the_ground() -> void:
	var amounts: Dictionary[Ingredient, float] = {ingredient("spark_salt"): 40.0}
	var spill: Spill = spills.add(center(5, 5), amounts)[0]
	reactions.notify(spill, &"aggravated")
	reactions.tick()
	assert_almost_eq(grid.charge_at(center(5, 5)), 80.0, 0.01)


func test_wire_shocks_a_creature() -> void:
	var body := Node2D.new()
	body.name = "Test body"
	body.position = center(12, 5)
	grid.get_parent().add_child(body)
	var creature := Creature.new()
	body.add_child(creature)
	brine_line(2, 12, 5)
	var amounts: Dictionary[Ingredient, float] = {ingredient("spark_salt"): 50.0}
	var salt: Spill = spills.add(center(1, 5), amounts)[0]
	reactions.notify(salt, &"aggravated")
	for i in 3:
		reactions.tick()
	assert_true(creature.statuses.has(Status.Kind.SHOCKED))
	assert_false(creature.can_move, "stunned")
	assert_eq(creature.health, creature.max_health - Creature.SHOCK_DAMAGE, "hurt once")


func test_charge_beside_a_wire_gets_in() -> void:
	brine_line(2, 8, 5)
	reactions.tick()
	grid.add_charge(center(1, 5), 100.0)
	reactions.tick()
	assert_gt(grid.charge_at(center(8, 5)), 50.0)
