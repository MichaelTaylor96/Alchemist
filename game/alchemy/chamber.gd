class_name Chamber
extends Resource
## One compartment of a vessel. Holds a mix of ingredients, by volume in mL.
## Any forms can be mixed in the same chamber.
##
## Everything inside is one mixture and shares the same physical dials:
## temperature, pH, charge and mana (see Property). Pouring something in
## mixes its dials with what's there, weighted by volume (temperature is
## weighted by heat capacity instead).

## The most volume this chamber can hold, in mL.
@export var capacity: float = 100.0
## Which ingredients are inside, and how many mL of each.
@export var contents: Dictionary[Ingredient, float] = {}
## How hot the contents are, in °C.
@export var temperature: float = Heat.AMBIENT
## 0 to 14, 7 is neutral.
@export var ph: float = Property.NEUTRAL_PH
## 0 to 100. Fades every tick (see Reactions).
@export var charge: float = 0.0
## Mana per mL of mixture. Only rules make it or use it up.
@export var mana: float = 0.0


## Total volume currently inside, in mL.
func total() -> float:
	var sum := 0.0
	for volume in contents.values():
		sum += volume
	return sum


func free_space() -> float:
	return maxf(capacity - total(), 0.0)


func is_empty() -> bool:
	return contents.is_empty()


## How much heat it takes to warm everything inside by 1 °C. See Heat.
func heat_capacity() -> float:
	var sum := 0.0
	for ingredient in contents:
		sum += contents[ingredient] * ingredient.heat_capacity
	return sum


## The mixture's density in g/mL, averaged by volume. 0 when empty.
func density() -> float:
	var sum := total()
	if sum <= 0.0:
		return 0.0
	var mass := 0.0
	for ingredient in contents:
		mass += contents[ingredient] * ingredient.density
	return mass / sum


## The current value of one dial. See Property.
func level(kind: Property.Kind) -> float:
	match kind:
		Property.Kind.TEMPERATURE:
			return temperature
		Property.Kind.PH:
			return ph
		Property.Kind.CHARGE:
			return charge
		Property.Kind.MANA:
			return mana
		_:
			return density()


## The share of the mixture that is `ingredient`, from 0 to 1.
func concentration(ingredient: Ingredient) -> float:
	var sum := total()
	return volume_of(ingredient) / sum if sum > 0.0 else 0.0


## A copy of the dials, to send along with ingredients taken out.
func levels() -> Levels:
	var copy := Levels.new()
	copy.temperature = temperature
	copy.ph = ph
	copy.charge = charge
	copy.mana = mana
	return copy


## How many mL of an ingredient are inside.
func volume_of(ingredient: Ingredient) -> float:
	return contents.get(ingredient, 0.0)


## Takes up to `volume` mL of one ingredient out, such as when a reaction
## uses it up. Returns how much was removed. The mana stays behind in what's
## left, since only rules use mana up.
func remove(ingredient: Ingredient, volume: float) -> float:
	var removed := minf(volume, volume_of(ingredient))
	if removed <= 0.0:
		return 0.0
	var before := total()
	contents[ingredient] -= removed
	if contents[ingredient] < 0.01:
		contents.erase(ingredient)
	if contents.is_empty():
		_reset_levels()
	else:
		mana *= before / total()
	emit_changed()
	return removed


## Pours up to `volume` mL of an ingredient in. Returns how much actually fit.
## `levels` are the dials of what's poured in; leave it out for a fresh
## ingredient from the pouch. The chamber's dials become the mix of the two.
func add(ingredient: Ingredient, volume: float, levels: Levels = null) -> float:
	var added := minf(volume, free_space())
	if added <= 0.0:
		return 0.0
	if levels == null:
		levels = Levels.of_ingredient(ingredient)
	var old_capacity := heat_capacity()
	var new_capacity := added * ingredient.heat_capacity
	if old_capacity + new_capacity > 0.0:
		temperature = (temperature * old_capacity + levels.temperature * new_capacity) / (old_capacity + new_capacity)
	var old_volume := total()
	var share := added / (old_volume + added)
	ph = lerpf(ph, levels.ph, share)
	charge = lerpf(charge, levels.charge, share)
	mana = lerpf(mana, levels.mana, share)
	contents[ingredient] = contents.get(ingredient, 0.0) + added
	emit_changed()
	return added


## Adds heat to the contents, or removes it if `heat` is negative.
## Does nothing to an empty chamber.
func add_heat(heat: float) -> void:
	var capacity_now := heat_capacity()
	if capacity_now > 0.0:
		temperature += heat / capacity_now


## Changes a dial by `amount`. For pH and mana, `amount` is spread through
## the whole mixture, so the same amount moves a big mixture less. For
## temperature it's heat (see Heat). For charge it's added directly, capped
## at 100. Density can't be changed. Does nothing to an empty chamber.
func change(kind: Property.Kind, amount: float) -> void:
	var sum := total()
	if sum <= 0.0:
		return
	match kind:
		Property.Kind.TEMPERATURE:
			add_heat(amount)
		Property.Kind.PH:
			ph = clampf(ph + amount / sum, 0.0, 14.0)
		Property.Kind.CHARGE:
			charge = clampf(charge + amount, 0.0, WorldGrid.MAX_CHARGE)
		Property.Kind.MANA:
			mana = maxf(mana + amount / sum, 0.0)


## Total mana in the chamber (mana per mL times volume).
func mana_total() -> float:
	return mana * total()


## Uses up `amount` of the chamber's mana. Returns false, and uses none, if
## there isn't that much.
func spend_mana(amount: float) -> bool:
	var sum := total()
	if amount <= 0.0:
		return true
	if sum <= 0.0 or mana * sum < amount - 0.0001:
		return false
	mana = maxf(mana - amount / sum, 0.0)
	return true


## Removes up to `volume` mL, taking the same share of every ingredient, the
## way a real mix pours out. Returns what was removed, {Ingredient: mL}. Call
## levels() first to know the dials of what was taken.
func take(volume: float) -> Dictionary[Ingredient, float]:
	var taken: Dictionary[Ingredient, float] = {}
	var sum := total()
	if sum <= 0.0 or volume <= 0.0:
		return taken
	var share := minf(volume / sum, 1.0)
	for ingredient in contents.keys():
		var amount: float = contents[ingredient] * share
		taken[ingredient] = amount
		contents[ingredient] -= amount
		if contents[ingredient] < 0.01:
			contents.erase(ingredient)
	if contents.is_empty():
		_reset_levels()
	emit_changed()
	return taken


func clear() -> void:
	contents.clear()
	_reset_levels()
	emit_changed()


func _reset_levels() -> void:
	temperature = Heat.AMBIENT
	ph = Property.NEUTRAL_PH
	charge = 0.0
	mana = 0.0


## The ingredients' colors averaged by volume. Transparent when empty.
func mixed_color() -> Color:
	var sum := total()
	var color := Color(0, 0, 0, 0)
	if sum <= 0.0:
		return color
	for ingredient in contents:
		color += ingredient.color * (contents[ingredient] / sum)
	return color
