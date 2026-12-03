# Alchemist

A top-down exploration game. You hunt for the recipe and ingredients for the
elixir of life, travel to dangerous places full of ingredients, and brew potions
to deal with whatever comes up.

Potions are systems-based. Each ingredient has triggers (heated, ingested,
thrown, electrified and so on) and effects (produce heat, release gas, apply a
status, and so on). Reactions come from ingredients changing shared conditions,
not from scripted recipes.

## Running it

1. Install [Godot 4.7](https://godotengine.org/download/) (the standard build,
   not the .NET one).
2. In the Godot project manager, choose **Import** and pick `project.godot` in
   this folder.
3. Press **F5** to run.

## Running the tests

The tests use [GUT](https://github.com/bitwes/Gut) 9.7.0, which is included in
`addons/gut/`. In the editor, open the **GUT** panel at the bottom and press
**Run All**. From a terminal:

```
godot --headless -s addons/gut/gut_cmdln.gd
```

Settings are in `.gutconfig.json`. Tests live in `test/`.

## Layout

Folders are added as the features that need them arrive:

```
game/          scenes and scripts, grouped by feature (player, world, alchemy, ui, ...)
data/          ingredient definitions and other data files
assets/        art and sound
test/          automated tests, run with GUT
addons/        third-party Godot addons (GUT)
```
