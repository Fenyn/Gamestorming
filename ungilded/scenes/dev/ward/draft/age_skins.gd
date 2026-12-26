extends Node3D
## DRAFT. Four ages of building, told apart by a tint over the walls. The finished pass would repaint the atlases.

const TINTS := {"old_stone": Color(1.24, 1.14, 1.08), "old_timber": Color(1.08, 1.0, 0.91), "guild_brick": Color(0.82, 0.72, 0.69), "late_boards": Color(0.8, 0.84, 0.88)}
const AGES := {"D": "old_stone", "F": "old_stone", "R": "old_stone", "B": "old_timber", "C": "old_timber", "T": "old_timber", "U": "old_timber", "N": "old_timber", "M": "old_timber", "O": "old_timber", "K": "old_timber", "Q": "old_timber",
	"E": "guild_brick", "P": "guild_brick", "W": "guild_brick", "X": "guild_brick", "J": "late_boards", "G": "late_boards", "S": "late_boards", "V": "late_boards", "L": "late_boards", "Y": "late_boards", "Z": "late_boards"}
var made := {}


func _ready() -> void:
	for house in $Houses.get_children():
		var letter := house.name.trim_prefix("House")
		if not AGES.has(letter) or not house.has_node("Model"): continue
		for part in house.get_node("Model").get_children():
			if not part is MeshInstance3D or not part.mesh: continue
			for i in part.mesh.get_surface_count():
				var skin: Material = part.mesh.surface_get_material(i)
				if not skin is StandardMaterial3D or skin.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: continue
				var key := [skin, AGES[letter]]
				if not made.has(key):
					made[key] = skin.duplicate()
					made[key].albedo_color = TINTS[AGES[letter]]
				part.set_surface_override_material(i, made[key])
