"""Shared measurements and atlas layout for the chest and ladder props.

draw_prop_textures.py (system Python, PIL) paints the atlas from these regions and
build_props.py (Blender Python) maps the faces onto them, so both read one table.
Lengths are metres, Godot axes: +Y up, the chest front and the ladder's wall side face -Z.
Regions are (x, y, w, h) in atlas pixels, row 0 at the top of the image.
"""
import math

PPM = 64  # texels per metre
ATLAS_SIZE = (256, 256)

# --- chest -----------------------------------------------------------------------------
BODY_W, BODY_D, BODY_H = 0.78, 0.46, 0.36
LID_W, LID_D = 0.80, 0.48
LID_SIDE_TOP = 0.46        # lid front and back faces run from BODY_H up to here
LID_TOP = 0.54
LID_BEVEL_IN = 0.10        # the flat top starts this far in from the lid front and back
BAND_X = 0.22              # band centres at +-BAND_X
BAND_W = 0.06
BAND_OUT = 0.25            # outer face of the front and back straps (|z|)
BAND_TOP = 0.55            # outer face of the band over the lid top
BAND_T = 0.03              # band depth into the chest; 1-2 cm show, the rest sits inside
CLASP_W = 0.08
CLASP_Y = (0.27, 0.44)
CLASP_Z = (-0.25, -0.225)  # front face, back face (embedded in body and lid)

# Opened (chest_open): the lid stands up on the body's back rim, inside the closed chest's depth,
# so it never enters the wall behind it.
OPEN_WALL = 0.035          # thickness of the body and lid boards
OPEN_FLOOR_Y = 0.06        # inside floor of the empty chest
OPEN_BACK_Z = 0.25         # nothing stands further back than the closed chest's rear straps
OPEN_LEAN_DEG = 8.0        # the lid leans back this far from upright

# --- ladder ----------------------------------------------------------------------------
LADDER_W = 0.60
LADDER_H = 2.20
RAIL = 0.06
LEAN_DEG = 8.0
RUNG_H = 0.05              # rung section, along the rail
RUNG_T = 0.04              # rung section, across the rail
RUNG_EMBED = 0.005         # rung ends sit this far into the rails
RUNG_YS = [0.3 * (i + 1) for i in range(7)]
TOP_H = 1.10               # ladder_top: the top 1.1 m, standing vertical, over 0.5 m of flood
SHAFT_H = 0.60              # ladder_shaft: one upright length, stacked up a tall face
SHAFT_RUNG_YS = [0.15, 0.45]
TOP_RUNG_YS = [y - (LADDER_H - TOP_H) for y in RUNG_YS if y > LADDER_H - TOP_H]

# --- batch 2: wall props. The wall face is z = 0, the room is -Z, the wall's inside +Z. -------
BRACKET_PLATE = (0.12, 0.20, 0.015)   # width, height, thickness; centred on the origin
BRACKET_ARM = 0.025                   # arm section
BRACKET_RING_Z = -0.16                # ring centre, out from the wall
BRACKET_RING_R = (0.04, 0.03)         # outer, inner radius (6 sides)
BRACKET_RING_H = 0.03
BRACKET_SHAFT = 0.035                 # torch shaft section, standing in the ring
BRACKET_SHAFT_Y = (-0.10, 0.20)       # shaft foot and top, from the ring centre
BRACKET_HEAD = 0.055                  # pitch-wrapped head section
BRACKET_HEAD_Y = (0.13, 0.22)         # head bottom and top, from the ring centre

BRAZIER_RIM_Y = 0.55
BRAZIER_RIM_R = 0.25                  # outer rim, vertex radius (8 sides)
BRAZIER_BASE_R = 0.12                 # bowl underside radius
BRAZIER_BASE_Y = 0.35
BRAZIER_WALL = 0.025                  # bowl wall thickness
BRAZIER_COALS_Y = 0.42                # inner floor (coals) height
BRAZIER_LEG = 0.035                   # leg section
BRAZIER_LEG_R = (0.25, 0.235)         # leg centre radius at the foot, at the top
BRAZIER_TOP = 0.60                    # leg tips stand above the rim
BRAZIER_RING_Y = 0.14                 # brace ring between the legs

OUTLET_W = 0.50                       # square stone surround
OUTLET_T = 0.02                       # proud of the wall
OUTLET_PIPE = (0.15, 0.12)            # outer, inner apothem (8 sides, flat bottom)
OUTLET_PIPE_Y = 0.25                  # pipe axis height
OUTLET_OUT = 0.25                     # pipe mouth, out from the wall
OUTLET_CAP_Z = -0.04                  # dark cap inside the pipe

LEVER_PLATE = (0.20, 0.30, 0.02)      # width, height, thickness; bottom centre on the origin
LEVER_LEN = 0.45
LEVER_BAR = 0.03
LEVER_TILT_DEG = 30.0                 # off vertical, leaning to -X in the wall plane
LEVER_OFF = 0.07                      # bar centre, out from the wall; the bar lies on the hub
LEVER_PIVOT_Y = 0.12
LEVER_KNOB = 0.06
LEVER_HUB = (0.07, 0.07, 0.035)

GATE_W = 1.0                          # one floor tile; segments stand side by side
GATE_Y = (-0.60, 1.50)                # bars run below the floor line into a sunk channel
GATE_BAR = 0.05
GATE_BAR_XS = [-0.4, -0.2, 0.0, 0.2, 0.4]
GATE_RAIL_YS = [0.30, 1.20]
GATE_RAIL = (0.07, 0.07)              # height, depth
GATE_LOCK = (0.24, 0.30, 0.12)        # iron case: width, height, depth; centred on the origin
GATE_LOCK_PLATE = (0.12, 0.12)        # brass plate on both faces
GATE_KEYHOLE = (0.03, 0.06)

# Barred gate (barred_gate.tscn): stone piers and lintel over a seam three tiles wide, a fixed grate
# over the channel tile and two leaves over the walk. x = 0 is the centre of the exit tile, z = 0 the
# seam's edge, -Z the side the party comes from, y = 0 the walk.
BGATE_PIERS = [(-2.50, -2.28), (-1.66, -1.44), (0.44, 0.80)]   # x of each; barred_gate.tscn holds the masonry
BGATE_BASE_Y = 0.375                  # CutawayMap.StubUnits: what stays while the walls are cut
BGATE_LINTEL_Y = 1.76                 # underside of the lintel
BGATE_IRON_Z = -0.12                  # plane of the grate and the shut leaves
BGATE_GRATE_XS = [-2.17, -2.035, -1.90, -1.77]
BGATE_GRATE_FOOT = -0.80
BGATE_GRATE_RAILS = [0.30, 1.05, 1.62]
BGATE_BAR = 0.05
BGATE_RAIL = (0.08, 0.07)             # height, depth
BGATE_HINGES = (-1.40, 0.40)          # x of the two hinge pins

LEAF_W = 0.89                         # from the pin to the meeting edge
LEAF_Y = (0.06, 1.73)
LEAF_STILE = 0.07
LEAF_RAILS = [0.16, 0.86, 1.63]       # rail centres
LEAF_BARS = 5
LEAF_STRAP = (0.42, 0.07, 0.09)       # strap hinge: length, height, depth over both faces
LEAF_KNUCKLE = (0.10, 0.16)           # width, height
LEAF_LOCK = (0.24, 0.30, 0.13)        # case: width, height, depth

# Sluice board and frame, one tile wide, y = 0 at the high water it holds back.
SLUICE_Y = (-0.75, 0.55)               # board foot and top, when down
SLUICE_PLANKS = 8
SLUICE_BOARD = (0.90, 0.06)           # width, depth
SLUICE_STRAP_YS = [-0.12, 0.42]
SLUICE_STRAP = (0.07, 0.09)           # height, depth
SLUICE_POST = 0.10
SLUICE_POST_Y = (-0.90, 1.50)

# Culvert mouth: a stone headwall across the end of a channel three tiles wide. y = 0 is the walkway
# beside the channel. The foot stands under the lowest water it meets.
CULVERT_W, CULVERT_OPEN_W = 3.0, 2.4
CULVERT_OUT = 0.60                    # headwall face, out from the wall
CULVERT_Y = (-1.50, 0.55)             # foot, top of the stone under the coping
CULVERT_SPRING, CULVERT_CROWN = 0.0, 0.35
CULVERT_SEGS = 12
CULVERT_RING = (0.14, 0.03)           # arch stones: height, how far they stand proud
CULVERT_COPING = (0.09, 0.05)         # height, overhang
CULVERT_BAR = 0.045
CULVERT_BAR_XS = [-0.72, -0.24, 0.24, 0.72]   # wide apart: the camera looks almost along the wall
CULVERT_BAR_Z = -0.48
CULVERT_RAIL_Y = -0.12

# Crossing grate: one tile of iron catwalk over a channel. y = 0 is the deck. The water lies at +-X,
# the walk runs along Z; tiles stand end to end.
CROSS_BEAM = (0.09, 0.16)             # edge beams over the water: width, height
CROSS_SLAT = (0.045, 0.035)           # lattice bars both ways: width, height
CROSS_SLAT_ZS = [i / 7 for i in range(-3, 4)]  # the floor drain's weave; even across tile joins
CROSS_RIB_XS = [i * 0.82 / 6 for i in range(-2, 3)]
CROSS_LEG = 0.07
CROSS_LEG_ZS = [-0.42, 0.42]
CROSS_LEG_Y = -1.10

ARCH_W, ARCH_H = 1.20, 1.90
ARCH_OPEN_W = 0.80
ARCH_SPRING = 1.30                    # jamb top, where the arch starts
ARCH_SEGS = 6
ARCH_FACE_Z = -0.02                   # facing proud of the wall
ARCH_DETAIL_Z = -0.05                 # plinths, imposts, keystone
ARCH_FRAME_Z = 0.20                   # frame reveal ends here inside the wall (0.25 deep)
TREADS = 3
TREAD_D = 0.25
STAIR_DROP = 0.50
TREAD_RISE = STAIR_DROP / TREADS
STAIR_BACK_Z = ARCH_FRAME_Z + TREADS * TREAD_D

TAN = math.tan(math.radians(LEAN_DEG))
COS = math.cos(math.radians(LEAN_DEG))
RAIL_LEN = LADDER_H / COS


def rail_s(y, height=LADDER_H, cos=COS):
    """Distance along a rail from its top end down to height y."""
    return (height - y) / cos


def lid_profile():
    """Lid section in (z, y), front bottom first, back bottom last."""
    d, i = LID_D / 2, LID_D / 2 - LID_BEVEL_IN
    return [(-d, BODY_H), (-d, LID_SIDE_TOP), (-i, LID_TOP), (i, LID_TOP), (d, LID_SIDE_TOP), (d, BODY_H)]


def band_profile():
    """Outer path of a band in (z, y): up the front strap, over the lid, down the back."""
    o, i = BAND_OUT, LID_D / 2 - LID_BEVEL_IN + 0.004
    return [(-o, 0.0), (-o, LID_SIDE_TOP), (-i, BAND_TOP), (i, BAND_TOP), (o, LID_SIDE_TOP), (o, 0.0)]


def unfold_rows(profile):
    """Cumulative path length of a profile in whole texels, one entry per point."""
    rows, run = [0], 0.0
    for (z0, y0), (z1, y1) in zip(profile, profile[1:]):
        run += math.hypot(z1 - z0, y1 - y0)
        rows.append(round(run * PPM))
    return rows


def px(m):
    return round(m * PPM)


LID_ROWS = unfold_rows(lid_profile())
BAND_ROWS = unfold_rows(band_profile())

REGIONS = {
    "lid": (0, 0, px(LID_W), LID_ROWS[-1]),
    "body_front": (0, 48, px(BODY_W), px(BODY_H)),
    "body_side": (0, 72, px(BODY_D), px(BODY_H)),
    "lid_cap": (30, 72, px(LID_D), px(LID_TOP - BODY_H)),
    "clasp": (30, 86, px(CLASP_W), px(CLASP_Y[1] - CLASP_Y[0])),
    "clasp_edge": (37, 86, 2, px(CLASP_Y[1] - CLASP_Y[0])),
    # inside of the opened chest: dark boards, own regions so the closed chest's texels stay as they are
    "in_wide": (101, 122, px(BODY_W), px(LID_D)),
    "in_side": (101, 154, px(BODY_W), px(LID_D)),
    "rim": (101, 186, px(LID_W), 3),
    "band": (96, 0, px(BAND_W), BAND_ROWS[-1]),
    "band_side": (102, 0, 2, BAND_ROWS[-1]),
    "rung_top": (0, 100, px(LADDER_W - 2 * RAIL + 2 * RUNG_EMBED), px(RUNG_T)),
    "rung_front": (0, 104, px(LADDER_W - 2 * RAIL + 2 * RUNG_EMBED), px(RUNG_H)),
    "rung_bottom": (0, 109, px(LADDER_W - 2 * RAIL + 2 * RUNG_EMBED), px(RUNG_T)),
    "rung_back": (0, 113, px(LADDER_W - 2 * RAIL + 2 * RUNG_EMBED), px(RUNG_H)),
    "rail_front": (64, 0, px(RAIL), px(RAIL_LEN)),
    "rail_back": (70, 0, px(RAIL), px(RAIL_LEN)),
    "rail_outer": (76, 0, px(RAIL), px(RAIL_LEN)),
    "rail_inner": (82, 0, px(RAIL), px(RAIL_LEN)),
    "rail_top": (88, 0, px(RAIL), px(RAIL)),
    # batch 2: swatches are sampled at 64 texels per metre from their top-left corner
    "arch_face": (128, 0, px(ARCH_W), px(ARCH_H)),
    "sw_iron": (208, 0, 32, 40),
    "bracket_plate": (242, 0, px(BRACKET_PLATE[0]), px(BRACKET_PLATE[1])),
    "sw_iron_dark": (208, 42, 16, 16),
    "sw_grate_iron": (104, 196, 32, 40),  # the floor drain's colours, for the crossing grate
    "sw_brass": (226, 42, 8, 8),
    "sw_coals": (208, 60, 32, 32),
    "lever_plate": (242, 16, px(LEVER_PLATE[0]), px(LEVER_PLATE[1])),
    "sw_wood": (242, 40, 8, 24),
    "sw_stone_dark": (0, 128, 48, 128),
    "sw_stone": (208, 96, 32, 128),
    "tread_top": (50, 146, px(ARCH_OPEN_W), px(TREAD_D)),
    "tread_riser": (50, 164, px(ARCH_OPEN_W), px(TREAD_RISE)),
    "outlet_face": (50, 178, px(OUTLET_W), px(OUTLET_W)),
}

# Rows down each rail region where a rung meets the rail (rope lashing centres).
RUNG_ROWS = [rail_s(y) * PPM for y in RUNG_YS]

PALETTE = {
    "W0": "#5a3a1e", "W1": "#7a4f29", "W2": "#9a6a3a", "W3": "#b88a52",
    "I0": "#2b2b33", "I1": "#3f4049", "I2": "#5b5d69", "I3": "#8a8d99",
    "H": "#d9c9a0", "D": "#1a1410",
    "S0": "#4a4a52", "S1": "#6a6a74", "S2": "#8c8c96",
    "B0": "#8a6a2a", "B1": "#c9a24a",
    "G0": "#2d3440", "G1": "#424b55", "G2": "#526265",
}
