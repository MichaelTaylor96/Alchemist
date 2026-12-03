extends GutTest
## Tests for the sandbox's ingredient editor.

var editor: IngredientEditor
var ember: Ingredient


func before_each() -> void:
	ember = load("res://data/ingredients/ember_tincture.tres")
	editor = IngredientEditor.new()
	editor.ingredients = [ember, load("res://data/ingredients/vitriol.tres")]
	add_child_autofree(editor)


func after_each() -> void:
	IngredientEditor.revert(ember)


func test_finds_every_trigger_and_effect_type() -> void:
	assert_has(editor._trigger_types.keys(), "Property Trigger")
	assert_has(editor._trigger_types.keys(), "Aggravated Trigger")
	assert_does_not_have(editor._trigger_types.keys(), "Trigger", "the abstract base is left out")
	assert_has(editor._effect_types.keys(), "Change Property Effect")
	assert_has(editor._effect_types.keys(), "Noise Effect")


func test_builds_fields_for_the_ingredient_and_its_rules() -> void:
	editor.select(ember)
	await wait_process_frames(1)
	var spin_boxes := editor._fields.find_children("*", "SpinBox", true, false)
	assert_gt(spin_boxes.size(), 10, "properties plus each rule's numbers")


func test_edits_change_the_shared_ingredient() -> void:
	editor.select(ember)
	await wait_process_frames(1)
	var ph_row: HBoxContainer
	for row in editor._fields.get_children():
		if row is HBoxContainer and row.get_child(0) is Label and row.get_child(0).text == "pH":
			ph_row = row
	assert_not_null(ph_row)
	(ph_row.get_child(1) as SpinBox).value = 3.0
	var same: Ingredient = load("res://data/ingredients/ember_tincture.tres")
	assert_almost_eq(same.ph, 3.0, 0.001, "everyone holding Ember sees the change")


func test_add_rule_and_revert() -> void:
	var before := ember.rules.size()
	editor.add_rule(ember)
	ember.heat_capacity = 9.0
	assert_eq(ember.rules.size(), before + 1)
	IngredientEditor.revert(ember)
	assert_eq(ember.rules.size(), before)
	assert_almost_eq(ember.heat_capacity, 1.0, 0.001)


func test_save_refused_outside_the_editor() -> void:
	if OS.has_feature("editor"):
		pass_test("running inside the editor build")
		return
	assert_false(editor.save(ember))
