"""The generator's locked colours, light to dark. A pixel outside these lists fails the sprite."""

SKIN = {
    "fair": "eab68c c98c68 9a5f47",
    "ruddy": "eab68c d98f73 b56a52",
    "tanned": "c98c68 9a5f47 744433",
    "brown": "b0744e 8f5a3c 6b3f2c",
    "dark": "855743 6b4332 54342a",
}
HAIR = {
    "brown": "7d5638 5b3b28 4a3228 3a2a20",
    "light_brown": "9c7148 7d5638 5b4632 3a2a20",
    "black": "4a4440 3a3835 2f2825 26241f",
    "fair": "c39450 a0703f 7d5638 5b3b28",
    "auburn": "9a5f47 744433 5b3b28 3a2a20",
    "grey": "a3957f 7f756b 655c55 4a4440",
    "white": "dccba6 c2b094 9e8b72 7d6b58",
}
CLOTH = {
    "linen": "dccba6 c2b094 9e8b72 7d6b58 655c55",
    "oat": "c2b094 a0906f 7d6b58 655c55 4a4440",
    "wool_grey": "a3957f 7f756b 655c55 4a4440 2e2926",
    "soot": "655c55 4a4440 3f332d 2e2926 26241f",
    "drab": "7d6b58 5e5046 4a3e37 3f332d 2e2926",
    "brown": "9c7148 7d5638 5b3b28 3a2a20 2a1d19",
    "dark_brown": "7d5638 5b3b28 4a3228 38261f 2a1d19",
    "leather": "b07e48 9c7148 8a5e36 5b3b28 3a2a20",
    "ochre": "a07a3c 7f5e2e 6f5632 54402a 3a2a20",
    "mustard": "ad8b50 8f7240 6f5632 54402a 3a2a20",
    "olive": "8e8b54 6b6e42 4f5433 383c27 33362a",
    "moss": "5f644a 43472f 383c27 33362a 26241f",
    "rust": "b56a52 9e4d3d 7e3a30 5b3b28 3a2a20",
    "blue": "5c6b84 475470 343d52 2a2b33 26241f",
    "slate": "5f6a70 454c52 3b3e48 2a2b33 26241f",
    "teal": "6b9189 5b7069 43544f 2f3d3b 26241f",
    "gold": "d9b866 c29b48 a07e38 7a5e2a 54402a",
}
FEATHER = "c39450 9c7148 7d5638 7e3a30"
EYE = "3a2a20"

# What each district wears. A name listed twice comes up twice as often.
GROUPS = {
    "lower_ward": {
        "T": "brown dark_brown ochre mustard olive moss drab slate rust wool_grey",
        "L": "linen linen oat oat wool_grey",
        "A": "linen oat oat brown leather dark_brown wool_grey",
        "K": "dark_brown brown drab blue slate moss rust",
        "P": "soot drab slate wool_grey dark_brown",
        "F": "slate moss brown rust oat olive blue",
        "W": "linen oat brown dark_brown slate olive rust wool_grey blue",
    },
    "market": {
        "T": "teal mustard rust olive blue gold ochre slate brown",
        "L": "linen linen linen oat mustard",
        "A": "linen linen oat leather brown",
        "K": "blue teal rust olive brown dark_brown ochre",
        "P": "slate drab blue dark_brown",
        "F": "teal rust mustard blue olive",
        "W": "linen teal rust mustard blue olive brown",
    },
}
SKIN_ODDS = {"fair": 9, "ruddy": 3, "tanned": 5, "brown": 3, "dark": 3}
HAIR_ODDS = {"brown": 5, "light_brown": 4, "black": 5, "fair": 2, "auburn": 1, "grey": 2, "white": 1}
