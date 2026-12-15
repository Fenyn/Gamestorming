extends "res://tests/support/test_case.gd"
## Grid: rotation of footprints and ports, reading order, disc and block membership. Every module
## places things with these, so an off-by-one here moves every machine.


func test_quarter_turns_move_each_corner_of_a_2_by_3_footprint_clockwise() -> void:
	var size: Vector2i = Vector2i(2, 3)
	var o: Vector2i = Vector2i(10, 20)
	eq([Grid.to_world(Vector2i(0, 0), size, o, 0), Grid.to_world(Vector2i(0, 0), size, o, 1), Grid.to_world(Vector2i(0, 0), size, o, 2), Grid.to_world(Vector2i(0, 0), size, o, 3)],
		[Vector2i(10, 20), Vector2i(12, 20), Vector2i(11, 22), Vector2i(10, 21)],
		"the north-west corner goes to the north-east, south-east and south-west corners in turn")
	eq([Grid.to_world(Vector2i(1, 0), size, o, 1), Grid.to_world(Vector2i(1, 0), size, o, 2), Grid.to_world(Vector2i(1, 0), size, o, 3)],
		[Vector2i(12, 21), Vector2i(10, 22), Vector2i(10, 20)],
		"the north-east corner moves the same way")


func test_rotated_size_swaps_width_and_depth_on_odd_turns() -> void:
	eq([Grid.rotated_size(Vector2i(2, 3), 0), Grid.rotated_size(Vector2i(2, 3), 1), Grid.rotated_size(Vector2i(2, 3), 2), Grid.rotated_size(Vector2i(2, 3), 3)],
		[Vector2i(2, 3), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 2)], "2x3 turns to 3x2 and back")


func test_footprint_lists_cells_north_row_first_then_west_to_east() -> void:
	eq(Grid.footprint(Vector2i(2, 2), Vector2i(5, 7), 0), [Vector2i(5, 7), Vector2i(6, 7), Vector2i(5, 8), Vector2i(6, 8)], "a 2x2 at (5, 7)")
	eq(Grid.footprint(Vector2i(1, 2), Vector2i(0, 0), 1), [Vector2i(0, 0), Vector2i(1, 0)], "a 1x2 turned once lies along x")


func test_ports_turn_with_the_machine() -> void:
	var ports: Array[Dictionary] = [{"cell": Vector2i(0, 1), "side": Grid.S, "dir": &"in"}, {"cell": Vector2i(0, 0), "side": Grid.N, "dir": &"out"}]
	var east: Array[Dictionary] = Grid.place_ports(ports, Vector2i(2, 2), Vector2i(15, 0), 1)
	eq([east[0]["cell"], east[0]["side"], east[0]["outside"]], [Vector2i(15, 0), Grid.W, Vector2i(14, 0)], "facing east, the input is on the west edge, top cell")
	eq([east[1]["cell"], east[1]["side"], east[1]["outside"]], [Vector2i(16, 0), Grid.E, Vector2i(17, 0)], "and the output on the east edge, top cell")
	var south: Array[Dictionary] = Grid.place_ports(ports, Vector2i(2, 2), Vector2i(0, 0), 2)
	eq([south[0]["cell"], south[0]["side"], south[1]["cell"], south[1]["side"]], [Vector2i(1, 0), Grid.N, Vector2i(1, 1), Grid.S],
		"facing south, input on the north edge and output on the south edge, both in the east column")


func test_cell_in_disc_tests_the_cell_centre() -> void:
	var c: Vector2 = Vector2(0, 0)
	eq([Grid.cell_in_disc(Vector2i(1, 0), c, 2.0), Grid.cell_in_disc(Vector2i(-2, 0), c, 2.0)], [true, true], "centres (1.5, 0.5) and (-1.5, 0.5) are within 2 m")
	eq([Grid.cell_in_disc(Vector2i(1, 1), c, 2.0), Grid.cell_in_disc(Vector2i(-3, 0), c, 2.0)], [false, false], "centres (1.5, 1.5) and (-2.5, 0.5) are past 2 m")


func test_a_block_centred_on_a_point_spans_its_size() -> void:
	var iron: Array[Vector2i] = Grid.block(Vector2(-40, -20), Vector2i(12, 12))
	eq([iron.size(), iron[0], iron[iron.size() - 1]], [144, Vector2i(-46, -26), Vector2i(-35, -15)], "12x12 round (-40, -20) runs from -46 to -35 and -26 to -15")
	var odd: Array[Vector2i] = Grid.block(Vector2(0, 0.5), Vector2i(3, 1))
	eq(odd, [Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(0, 0)], "3 wide round x 0 starts at floor(-1.5) = -2; 1 deep round z 0.5 is row 0")


func test_cell_from_reads_vectors_and_whole_number_pairs_only() -> void:
	eq([Grid.cell_from([3.0, -2.0]), Grid.cell_from(Vector2i(1, 1))], [Vector2i(3, -2), Vector2i(1, 1)], "a JSON pair and a vector both read")
	eq([Grid.cell_from([1.5, 2]), Grid.cell_from([1]), Grid.cell_from("1,2"), Grid.cell_from(null)], [null, null, null, null], "fractions, short lists, text and null do not")


func test_directions_turn_and_reverse_clockwise() -> void:
	eq([Grid.dir_vec(Grid.N), Grid.dir_vec(Grid.E), Grid.dir_vec(Grid.S), Grid.dir_vec(Grid.W)],
		[Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)], "north is -z and east is +x")
	eq([Grid.turn(Grid.W, 1), Grid.opposite(Grid.E), Grid.dir_between(Vector2i(4, 4), Vector2i(4, 3))], [Grid.N, Grid.W, Grid.N], "west turns to north, east reverses to west, a step to -z is north")
