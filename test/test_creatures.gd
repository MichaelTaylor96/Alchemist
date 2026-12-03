extends GutTest
## Tests for creatures: body temperature, the stomach, statuses, breathing
## gas and explosions.

var grid: WorldGrid
var reactions: Reactions
var spills: Spills
var body: Node2D
var creature: Creature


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
	body = Node2D.new()
	body.name = "Test body"
	body.position = Vector2(88, 88)
	level.add_child(body)
	creature = Creature.new()
	creature.name = "Creature"
	body.add_child(creature)


func ingredient(file: String) -> Ingredient:
	return load("res://data/ingredients/%s.tres" % file)


func ticks(count: int) -> void:
	for i in count:
		reactions.tick()


func test_starts_healthy() -> void:
	assert_eq(creature.health, creature.max_health)
	assert_eq(creature.body_temperature, Creature.NORMAL_TEMPERATURE)
	assert_true(creature.can_move)


func test_a_sip_of_ember_warms_you() -> void:
	var amounts: Dictionary[Ingredient, float] = {ingredient("ember_tincture"): 10.0}
	creature.ingest(amounts, Heat.AMBIENT)
	ticks(3)
	assert_gt(creature.body_temperature, Creature.NORMAL_TEMPERATURE + 3.0)
	assert_false(creature.statuses.has(Status.Kind.BURNING), "a sip isn't enough to burn")


func test_a_lot_of_ember_sets_you_burning() -> void:
	var amounts: Dictionary[Ingredient, float] = {ingredient("ember_tincture"): 50.0}
	creature.ingest(amounts, Heat.AMBIENT)
	ticks(5)
	assert_true(creature.statuses.has(Status.Kind.BURNING))
	ticks(10)
	assert_lt(creature.health, creature.max_health, "burning hurts")


func test_body_returns_to_normal() -> void:
	creature.body_temperature = 55.0
	ticks(200)
	assert_almost_eq(creature.body_temperature, Creature.NORMAL_TEMPERATURE, 0.5)


func test_hot_air_warms_the_body() -> void:
	grid.hold(Vector2(88, 88), 300.0)
	ticks(100)
	assert_true(creature.statuses.has(Status.Kind.BURNING))


func test_marsh_vapor_puts_you_to_sleep() -> void:
	var amounts: Dictionary[Ingredient, float] = {ingredient("marsh_vapor"): 25.0}
	creature.ingest(amounts, Heat.AMBIENT)
	reactions.tick()
	assert_true(creature.statuses.has(Status.Kind.ASLEEP))
	assert_false(creature.can_move)
	assert_almost_eq(creature.statuses[Status.Kind.ASLEEP], 25.0 * 0.3, 0.001, "0.3 s per mL")


func test_getting_hurt_wakes_you() -> void:
	creature.add_status(Status.Kind.ASLEEP, 10.0)
	creature.hurt(1.0)
	assert_true(creature.can_move)


func test_sleep_wears_off() -> void:
	creature.add_status(Status.Kind.ASLEEP, 1.0)
	ticks(11)
	assert_true(creature.can_move)


func test_breathing_a_gas_cloud() -> void:
	var amounts: Dictionary[Ingredient, float] = {ingredient("marsh_vapor"): 50.0}
	spills.add(body.position, amounts)
	ticks(3)
	assert_true(creature.statuses.has(Status.Kind.ASLEEP), "breathed the gas and fell asleep")


func test_stomach_digests() -> void:
	var amounts: Dictionary[Ingredient, float] = {ingredient("brine"): 10.0}
	creature.ingest(amounts, Heat.AMBIENT)
	ticks(25)
	assert_true(creature.stomach.is_empty())


func test_explosion_hurts_and_reaches_only_so_far() -> void:
	var far_body := Node2D.new()
	far_body.position = Vector2(280, 280)
	body.get_parent().add_child(far_body)
	var far := Creature.new()
	far_body.add_child(far)
	reactions.explode(Vector2(100, 88), 40.0, 0.0, 30.0)
	assert_lt(creature.health, creature.max_health, "the near creature was hurt")
	assert_eq(far.health, far.max_health, "the far one wasn't")


func test_hot_carried_flask_cracks() -> void:
	var inventory := Inventory.new()
	body.add_child(inventory)
	var chamber := inventory.vessels[0].chambers[0]
	chamber.add(ingredient("brine"), 50.0, 350.0)
	reactions.tick()
	assert_eq(inventory.vessels.size(), 2, "the hot flask cracked")
	assert_eq(spills.get_child_count(), 1, "its contents spilled")


func test_warm_carried_flask_warms_you() -> void:
	var inventory := Inventory.new()
	body.add_child(inventory)
	inventory.vessels[0].chambers[0].add(ingredient("brine"), 100.0, 250.0)
	ticks(20)
	assert_gt(creature.body_temperature, Creature.NORMAL_TEMPERATURE + 2.0)
