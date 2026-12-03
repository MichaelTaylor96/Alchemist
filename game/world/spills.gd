class_name Spills
extends Node2D
## Holds every spill and gas cloud in the level, and decides where newly
## poured or splashed ingredients end up. Each level has one, and it's found
## through the "spills" group.


func _enter_tree() -> void:
	add_to_group("spills")


## Puts ingredients on the ground at a point. Liquids and powders join a
## nearby spill (or start a new one); gases form a cloud.
## `spread` makes the spill cover more ground, for splashes. `levels` are the
## dials (temperature, pH...) of what lands; leave it out for fresh ingredients. Returns the spills and clouds
## that received something, so callers can tell Reactions what happened to them.
func add(at: Vector2, amounts: Dictionary[Ingredient, float], spread := 1.0, levels: Levels = null) -> Array[Node2D]:
	var touched: Array[Node2D] = []
	var settled: Dictionary[Ingredient, float] = {}
	var gas: Dictionary[Ingredient, float] = {}
	for ingredient in amounts:
		if ingredient.form == Ingredient.Form.GAS:
			gas[ingredient] = amounts[ingredient]
		else:
			settled[ingredient] = amounts[ingredient]
	if not settled.is_empty():
		var spill: Spill = _find_near(at, Spill)
		if spill == null:
			spill = Spill.new()
			spill.position = at
			add_child(spill)
		spill.spread = maxf(spill.spread, spread)
		for ingredient in settled:
			spill.chamber.add(ingredient, settled[ingredient], levels)
		touched.append(spill)
	if not gas.is_empty():
		var cloud: GasCloud = _find_near(at, GasCloud)
		if cloud == null:
			cloud = GasCloud.new()
			cloud.position = at
			add_child(cloud)
		for ingredient in gas:
			cloud.chamber.add(ingredient, gas[ingredient], levels)
		touched.append(cloud)
	return touched


## Removes every spill and cloud.
func clear() -> void:
	for child in get_children():
		child.queue_free()


## The closest spill or cloud of the given type that `at` falls inside, or null.
func _find_near(at: Vector2, type: Variant) -> Node2D:
	for child in get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			if child.position.distance_to(at) <= child.radius() * 0.8 + 4.0:
				return child
	return null
