class_name LoreText
## The pages found on lecterns in the Gloamwood, keyed by map position.


static func for_cell(cell: Vector2i) -> Dictionary:
	if cell.y > 50:
		return {
			"title": "Mirela's Notes, I",
			"body": "The Elixir of Life is no single draught. It is seven rare things, married in one flask. The first is the Phoenix Ember, kept in the old shrine past the Rootwarden's grove.\n\nThis wood obeys its nature, and so must I. A thing heated may burn. A thing chilled may freeze. A spark runs through salt water like a hound down a lane. Learn what each ingredient does, and the forest will open its doors.",
		}
	if cell.x < 30:
		return {
			"title": "Epitaph of the Gate-Wardens",
			"body": "Here rest the keepers of the eastern hall.\nThey wired their doors with salt water\nand woke them with a spark.\nMay no fool pass who cannot do the same.",
		}
	return {
		"title": "Mirela's Notes, II",
		"body": "The Rootwarden is old wood and older rot. Fire bites it deep. Bog gas seeps up through its grove and gathers in still air.\n\nA careless alchemist breathes it and sleeps forever. A careful one sets it alight from a distance.",
	}
