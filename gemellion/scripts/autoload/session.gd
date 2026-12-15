extends Node
## What the menus hand to the duel screen, and what the duel screen hands back. Autoload `Session`.
## It holds choices only: no rules, no duel state.

const TITLE_SCENE: String = "res://scenes/menu/title.tscn"
const SETUP_SCENE: String = "res://scenes/menu/setup.tscn"
const SETTINGS_SCENE: String = "res://scenes/menu/settings.tscn"
const DUEL_SCENE: String = "res://scenes/duel/duel.tscn"

## Who sits behind a seat.
const HUMAN: StringName = &"human"
const AI: StringName = &"ai"
const RANDOM: StringName = &"random"

## The classes the roster offers, in menu order. Each id has `data/classes/<id>.json` and
## `assets/portraits/<id>.png`.
const ROSTER: Array[StringName] = [&"mason", &"fencer"]

## The class in each seat. Seat 0 is the left board.
var class_ids: Array[StringName] = [&"mason", &"fencer"]
## HUMAN, AI or RANDOM for each seat.
var players: Array[StringName] = [HUMAN, AI]
## The duel seed. 0 means the duel screen picks one and writes it back here.
var seed_value: int = 0
## Set by the duel screen when a duel ends: the winning seat, or -1 for a draw or no duel yet.
var last_winner: int = -1


func goto(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)
