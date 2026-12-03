extends GutTest
## Tests for ingredient rules: when triggers fire, how much gets used up, and
## what effects do. Uses real Spill hosts on a small grid with no walls.

var grid: WorldGrid
var reactions: Reactions
var spills: Spills


func before_each() -> void:
	grid = WorldGrid.new()
	grid.setup(Rect2i(0, 0, 20, 20), [])
	grid.cooling = 0.0
	add_child_autofree(grid)
	# Explosion flashes are added next to Spills, so give them a parent that
	# gets freed too.
	var level := Node2D.new()
	add_child_autofree(level)
	spills = Spills.new()
	level.add_child(spills)
	reactions = Reactions.new()
	reactions.grid = grid
	add_child_autofree(reactions)
	reactions.set_process(false)  # Tests call tick() themselves.


## An ingredient with one rule.
func make_ingredient(trigger: Trigger, effect: Effect, per_second := 4.0, share := 0.0) -> Ingredient:
	var rule := Rule.new()
	rule.trigger = trigger
	rule.effect = effect
	rule.uses_per_second = per_second
	rule.uses_share = share
	var ingredient := Ingredient.new()
	ingredient.display_name = "Test"
	ingredient.rules = [rule]
	return ingredient


func heated(above: float) -> PropertyTrigger:
	var trigger := PropertyTrigger.new()
	trigger.property = Property.Kind.TEMPERATURE
	trigger.value = above
	return trigger


func heat(per_ml: float) -> ChangePropertyEffect:
	var effect := ChangePropertyEffect.new()
	effect.property = Property.Kind.TEMPERATURE
	effect.per_ml = per_ml
	return effect


## A spill at `at` holding `volume` mL of `ingredient` at `celsius`.
func make_spill(ingredient: Ingredient, volume: float, celsius: float, at := Vector2(88, 88)) -> Spill:
	var amounts: Dictionary[Ingredient, float] = {ingredient: volume}
	return spills.add(at, amounts, 1.0, Levels.at(celsius))[0]


func test_condition_fires_above_threshold() -> void:
	var ember := make_ingredient(heated(50.0), heat(10.0))
	var spill := make_spill(ember, 20.0, 200.0)
	reactions.tick()
	assert_lt(spill.chamber.volume_of(ember), 20.0, "some was used")


func test_condition_does_not_fire_below_threshold() -> void:
	var ember := make_ingredient(heated(50.0), heat(10.0))
	var spill := make_spill(ember, 20.0, 40.0)
	reactions.tick()
	assert_eq(spill.chamber.volume_of(ember), 20.0)


func test_condition_uses_its_rate() -> void:
	var ember := make_ingredient(heated(50.0), heat(0.0), 5.0)
	var spill := make_spill(ember, 20.0, 200.0)
	reactions.tick()
	assert_almost_eq(spill.chamber.volume_of(ember), 20.0 - 5.0 * Reactions.TICK, 0.001)


func test_effect_scales_with_dose() -> void:
	# Same 0.4 mL used per tick in both, so 3x the heat per mL should give
	# 3x the warming on top of the heat exchange with the ground, which is
	# the same for both.
	var weak := make_ingredient(heated(0.0), heat(100.0))
	var strong := make_ingredient(heated(0.0), heat(300.0))
	var a := make_spill(weak, 50.0, 20.0, Vector2(40, 40))
	var b := make_spill(strong, 50.0, 20.0, Vector2(200, 200))
	reactions.tick()
	assert_almost_eq((b.chamber.temperature - 20.0) / (a.chamber.temperature - 20.0), 3.0, 0.05)


func test_event_fires_once() -> void:
	var tincture := make_ingredient(AggravatedTrigger.new(), heat(0.0), 0.0, 0.25)
	var spill := make_spill(tincture, 40.0, 20.0)
	reactions.notify(spill, &"aggravated")
	reactions.tick()
	assert_almost_eq(spill.chamber.volume_of(tincture), 30.0, 0.001, "a quarter used")
	reactions.tick()
	assert_almost_eq(spill.chamber.volume_of(tincture), 30.0, 0.001, "nothing more next tick")


func test_running_out_removes_the_spill() -> void:
	var ember := make_ingredient(heated(0.0), heat(0.0), 10.0)
	var spill := make_spill(ember, 2.0, 30.0)
	for i in 5:
		reactions.tick()
	assert_true(spill.is_queued_for_deletion(), "the empty spill is removed")


func test_heat_from_a_used_up_spill_goes_into_the_ground() -> void:
	var ember := make_ingredient(heated(0.0), heat(1000.0), 100.0)
	make_spill(ember, 1.0, 30.0)
	reactions.tick()
	assert_gt(grid.temperature_at(Vector2(88, 88)), Heat.AMBIENT)


func test_explosion_aggravates_nearby_spills_only() -> void:
	var boom := ExplodeEffect.new()
	boom.radius_per_root_ml = 8.0  # 25 mL -> 40 px
	var gas := make_ingredient(heated(0.0), boom, 0.0, 1.0)
	var touchy := make_ingredient(AggravatedTrigger.new(), heat(0.0), 0.0, 0.5)
	make_spill(gas, 25.0, 30.0, Vector2(100, 100))
	var near := make_spill(touchy, 10.0, 20.0, Vector2(130, 100))
	var far := make_spill(touchy, 10.0, 20.0, Vector2(280, 280))
	reactions.tick()  # explodes
	reactions.tick()  # the aggravated spill reacts
	assert_almost_eq(near.chamber.volume_of(touchy), 5.0, 0.001, "the near spill was aggravated")
	assert_eq(far.chamber.volume_of(touchy), 10.0, "the far spill wasn't")


func test_explosion_heats_the_ground() -> void:
	var boom := ExplodeEffect.new()
	var gas := make_ingredient(heated(0.0), boom, 0.0, 1.0)
	make_spill(gas, 25.0, 30.0, Vector2(100, 100))
	reactions.tick()
	assert_gt(grid.temperature_at(Vector2(100, 100)), Heat.AMBIENT + 1.0)


func test_transform_makes_the_new_ingredient() -> void:
	var melt := TransformEffect.new()
	melt.into_path = "res://data/ingredients/brine.tres"
	melt.heat_per_ml = -30.0
	var ice := make_ingredient(heated(2.0), melt, 1.0)
	var spill := make_spill(ice, 10.0, 20.0)
	reactions.tick()
	var brine: Ingredient = load("res://data/ingredients/brine.tres")
	assert_almost_eq(spill.chamber.volume_of(brine), 0.1, 0.001, "0.1 mL melted in one tick")
	assert_lt(spill.chamber.temperature, 20.0, "melting soaked up heat")


func test_fire_grenade_chain() -> void:
	# The real ingredients: a shattered Ember and Marsh Vapor mix should end
	# with the gas exploding.
	var ember: Ingredient = load("res://data/ingredients/ember_tincture.tres")
	var marsh: Ingredient = load("res://data/ingredients/marsh_vapor.tres")
	var amounts: Dictionary[Ingredient, float] = {ember: 50.0, marsh: 50.0}
	var hosts := spills.add(Vector2(160, 160), amounts, 1.8)
	for host in hosts:
		reactions.notify(host, &"aggravated")
	var cloud: GasCloud = hosts[1]
	for i in 100:  # 10 seconds
		reactions.tick()
		if not is_instance_valid(cloud) or cloud.is_queued_for_deletion():
			break
	assert_true(not is_instance_valid(cloud) or cloud.is_queued_for_deletion(), "the gas exploded")


func test_brine_freezes_into_rime_dust_on_ice() -> void:
	var brine: Ingredient = load("res://data/ingredients/brine.tres")
	var rime: Ingredient = load("res://data/ingredients/rime_dust.tres")
	grid.hold(Vector2(88, 88), -30.0)
	var spill := make_spill(brine, 10.0, -10.0)
	for i in 20:
		reactions.tick()
	assert_gt(spill.chamber.volume_of(rime), 0.0, "some froze")
