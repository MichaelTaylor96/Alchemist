extends GutTest
## Tests for the physical dials every mixture has (temperature, pH, charge,
## mana, density), the Property trigger and Change Property effect,
## concentration scaling, mana costs, and the step 6a effects.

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
	grid.cooling = 0.0
	level.add_child(grid)
	spills = Spills.new()
	level.add_child(spills)
	reactions = Reactions.new()
	reactions.grid = grid
	level.add_child(reactions)
	reactions.set_process(false)  # Tests call tick() themselves.
	body = Node2D.new()
	body.name = "Test body"
	body.position = Vector2(250, 250)
	level.add_child(body)
	creature = Creature.new()
	body.add_child(creature)


func ingredient(file: String) -> Ingredient:
	return load("res://data/ingredients/%s.tres" % file)


func ticks(count: int) -> void:
	for i in count:
		reactions.tick()


## An ingredient with one rule.
func make_ingredient(trigger: Trigger, effect: Effect, share := 1.0, mana_cost := 0.0) -> Ingredient:
	var rule := Rule.new()
	rule.trigger = trigger
	rule.effect = effect
	rule.uses_share = share
	rule.mana_per_ml = mana_cost
	var made := Ingredient.new()
	made.display_name = "Test"
	made.rules = [rule]
	return made


func heat(per_ml: float) -> ChangePropertyEffect:
	var effect := ChangePropertyEffect.new()
	effect.property = Property.Kind.TEMPERATURE
	effect.per_ml = per_ml
	return effect


func filler() -> Ingredient:
	var water := Ingredient.new()
	water.display_name = "Water"
	return water


# --- Mixing the dials ---

func test_acid_and_base_neutralize() -> void:
	var chamber := Chamber.new()
	chamber.add(ingredient("vitriol"), 50.0)
	assert_almost_eq(chamber.ph, 2.0, 0.01)
	chamber.add(ingredient("lye"), 50.0)
	assert_almost_eq(chamber.ph, 7.0, 0.01)


func test_density_is_averaged_by_volume() -> void:
	var chamber := Chamber.new()
	var heavy := filler()
	heavy.density = 3.0
	chamber.add(heavy, 25.0)
	chamber.add(filler(), 75.0)
	assert_almost_eq(chamber.level(Property.Kind.DENSITY), 1.5, 0.001)


func test_mana_is_diluted_but_not_lost() -> void:
	var chamber := Chamber.new()
	chamber.add(ingredient("aether_dew"), 20.0)
	chamber.add(filler(), 80.0)
	assert_almost_eq(chamber.mana, 1.0, 0.001, "100 mana in 100 mL")
	chamber.remove(chamber.contents.keys()[1], 50.0)
	assert_almost_eq(chamber.mana_total(), 100.0, 0.01, "using up an ingredient leaves its mana behind")


func test_poured_mixture_keeps_its_dials() -> void:
	var source := Chamber.new()
	source.add(ingredient("vitriol"), 40.0)
	var levels := source.levels()
	var taken := source.take(20.0)
	var target := Chamber.new()
	for each in taken:
		target.add(each, taken[each], levels)
	assert_almost_eq(target.ph, 2.0, 0.01)


# --- Triggers and effects ---

func test_property_trigger_reads_ph() -> void:
	var trigger := PropertyTrigger.new()
	trigger.property = Property.Kind.PH
	trigger.compare = PropertyTrigger.Compare.BELOW
	trigger.value = 4.0
	var context := RuleContext.new()
	context.chamber = Chamber.new()
	context.chamber.add(filler(), 10.0)
	assert_false(trigger.fires(context))
	context.chamber.add(ingredient("vitriol"), 90.0)
	assert_true(trigger.fires(context))


func test_change_property_effect_changes_ph() -> void:
	var effect := ChangePropertyEffect.new()
	effect.property = Property.Kind.PH
	effect.per_ml = -1.0
	var context := RuleContext.new()
	context.chamber = Chamber.new()
	context.chamber.add(filler(), 10.0)
	effect.apply(context, null, 20.0)
	assert_almost_eq(context.chamber.ph, 5.0, 0.01, "-20 pH·mL spread over 10 mL")


func test_vitriol_and_lye_get_hot_together() -> void:
	var amounts: Dictionary[Ingredient, float] = {ingredient("vitriol"): 30.0, ingredient("lye"): 30.0}
	var spill: Spill = spills.add(Vector2(88, 88), amounts)[0]
	ticks(5)
	assert_gt(spill.chamber.temperature, Heat.AMBIENT + 5.0)


func test_pure_vitriol_stays_cool() -> void:
	var amounts: Dictionary[Ingredient, float] = {ingredient("vitriol"): 30.0}
	var spill: Spill = spills.add(Vector2(88, 88), amounts)[0]
	ticks(5)
	assert_almost_eq(spill.chamber.temperature, Heat.AMBIENT, 0.5)


# --- Concentration ---

func test_diluted_ingredient_has_a_weaker_effect() -> void:
	var hot := make_ingredient(AggravatedTrigger.new(), heat(100.0))
	var pure := Chamber.new()
	pure.add(hot, 10.0)
	var weak := Chamber.new()
	weak.add(hot, 10.0)
	weak.add(filler(), 90.0)
	# Run both through real hosts so Reactions applies the scaling.
	var a: Spill = spills.add(Vector2(40, 40), pure.take(10.0))[0]
	var b: Spill = spills.add(Vector2(200, 200), weak.take(100.0))[0]
	reactions.notify(a, &"aggravated")
	reactions.notify(b, &"aggravated")
	reactions.tick()
	var heat_a := (a.chamber.temperature - Heat.AMBIENT) * a.chamber.heat_capacity() if not a.is_queued_for_deletion() else 0.0
	var heat_b := (b.chamber.temperature - Heat.AMBIENT) * b.chamber.heat_capacity()
	# Pure: all heat went to the ground (spill used up). Diluted: one tenth of it stayed in the water.
	assert_almost_eq(heat_b, 100.0, 15.0, "10 mL at 10% gives 100 heat, not 1000")
	assert_eq(heat_a, 0.0)
	assert_gt(grid.temperature_at(Vector2(40, 40)), grid.temperature_at(Vector2(200, 200)))


# --- Mana ---

func test_rule_without_mana_does_not_fire() -> void:
	var costly := make_ingredient(AggravatedTrigger.new(), heat(10.0), 1.0, 2.0)
	var amounts: Dictionary[Ingredient, float] = {costly: 10.0}
	var spill: Spill = spills.add(Vector2(88, 88), amounts)[0]
	reactions.notify(spill, &"aggravated")
	reactions.tick()
	assert_almost_eq(spill.chamber.volume_of(costly), 10.0, 0.01, "nothing used")


func test_mana_pays_for_only_part() -> void:
	var costly := make_ingredient(AggravatedTrigger.new(), heat(10.0), 1.0, 2.0)
	var amounts: Dictionary[Ingredient, float] = {costly: 10.0, ingredient("aether_dew"): 2.0}
	var spill: Spill = spills.add(Vector2(88, 88), amounts)[0]
	reactions.notify(spill, &"aggravated")
	reactions.tick()
	assert_almost_eq(spill.chamber.volume_of(costly), 5.0, 0.05, "10 mana paid for 5 mL")
	assert_almost_eq(spill.chamber.mana_total(), 0.0, 0.01)


func test_mending_draught_needs_mana() -> void:
	creature.health = 50.0
	var plain: Dictionary[Ingredient, float] = {ingredient("mending_draught"): 20.0}
	creature.ingest(plain)
	ticks(2)
	assert_almost_eq(creature.health, 50.0, 0.01, "no mana, no healing")
	creature.stomach.clear()
	var with_dew := Chamber.new()
	with_dew.add(ingredient("mending_draught"), 20.0)
	with_dew.add(ingredient("aether_dew"), 20.0)
	var levels := with_dew.levels()
	creature.ingest(with_dew.take(40.0), levels)
	ticks(2)
	assert_almost_eq(creature.health, 60.0, 0.5, "20 mL at 50% concentration heals 10")


# --- New effects ---

func test_health_effect_hurts_when_negative() -> void:
	var before := creature.health
	var acid: Dictionary[Ingredient, float] = {ingredient("vitriol"): 10.0}
	creature.ingest(acid)
	ticks(2)
	assert_almost_eq(creature.health, before - 5.0, 0.1)


func test_push_effect_moves_creatures_away() -> void:
	var mover := CharacterBody2D.new()
	mover.position = Vector2(110, 88)
	body.get_parent().add_child(mover)
	var pushed := Creature.new()
	mover.add_child(pushed)
	var amounts: Dictionary[Ingredient, float] = {ingredient("gale_spore"): 20.0}
	var spill: Spill = spills.add(Vector2(88, 88), amounts)[0]
	reactions.notify(spill, &"aggravated")
	reactions.tick()
	assert_gt(mover.velocity.x, 0.0, "pushed to the right, away from the spores")


func test_noise_wakes_a_sleeper() -> void:
	creature.add_status(Status.Kind.ASLEEP, 10.0)
	var amounts: Dictionary[Ingredient, float] = {ingredient("gale_spore"): 20.0}
	var spill: Spill = spills.add(body.position + Vector2(30, 0), amounts)[0]
	reactions.notify(spill, &"aggravated")
	reactions.tick()
	assert_false(creature.statuses.has(Status.Kind.ASLEEP))


func test_gas_made_in_a_puddle_rises_into_a_cloud() -> void:
	var gas := filler()
	gas.form = Ingredient.Form.GAS
	gas.take_over_path("user://test_gas.tres")
	ResourceSaver.save(gas, "user://test_gas.tres")
	var boil := TransformEffect.new()
	boil.into_path = "user://test_gas.tres"
	var boiling := make_ingredient(AggravatedTrigger.new(), boil)
	var amounts: Dictionary[Ingredient, float] = {boiling: 10.0}
	var spill: Spill = spills.add(Vector2(88, 88), amounts)[0]
	reactions.notify(spill, &"aggravated")
	reactions.tick()
	var clouds := spills.get_children().filter(func(child): return child is GasCloud)
	assert_eq(clouds.size(), 1, "a cloud formed")
	if clouds.size() == 1:
		assert_almost_eq(clouds[0].chamber.total(), 10.0, 0.01)
