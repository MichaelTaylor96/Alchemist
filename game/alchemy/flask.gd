class_name Flask
extends Resource
## A container made of one or more chambers. Every flask has a single chamber
## for now. Flask modifications (dividers, fuses) will add more later.

@export var chambers: Array[Chamber] = []


## Makes a flask with one empty chamber of the given capacity in mL.
static func create(capacity: float) -> Flask:
	var flask := Flask.new()
	flask.add_chamber(capacity)
	return flask


func add_chamber(capacity: float) -> Chamber:
	var chamber := Chamber.new()
	chamber.capacity = capacity
	# Any change inside a chamber counts as a change to the flask.
	chamber.changed.connect(emit_changed)
	chambers.append(chamber)
	emit_changed()
	return chamber


## Total capacity of all chambers, in mL.
func capacity() -> float:
	var sum := 0.0
	for chamber in chambers:
		sum += chamber.capacity
	return sum


## Total volume in all chambers, in mL.
func total() -> float:
	var sum := 0.0
	for chamber in chambers:
		sum += chamber.total()
	return sum


func is_empty() -> bool:
	for chamber in chambers:
		if not chamber.is_empty():
			return false
	return true
