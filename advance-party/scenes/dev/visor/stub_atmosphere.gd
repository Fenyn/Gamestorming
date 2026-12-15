# Stands in for scripts/world/atmosphere.gd in the visor tests: the sun lies along `sun` at any time.
extends Node3D

var sun: Vector3 = Vector3(0.0, 0.0, -1.0)


func sun_direction(_t: float) -> Vector3:
	return sun
