"""Bake Gemellion's UI textures and write assets/ui/theme.tres.

usage: python gemellion/tools/art/build_ui.py

Inputs: assets/ui/panel_border.png (Kenney plain rule 015, white line art), assets/ui/divider_fade.png,
assets/palette.json and the gem crops. Kenney's line art is tinted to a palette colour over a flat
palette fill, the way build_sheet.py's panel() did for the mock. Nothing else is recoloured.
Writes small 9-slice PNGs (margin 4) and fixed-size cell PNGs under assets/ui/, assets/ui/bar_tones.json
and assets/ui/theme.tres. Prints a palette check: every colour in every baked file is one of the ten.
Exits 1 if the check fails.
"""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets"
UI = ASSETS / "ui"
M = 4


def hx(h):
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


PAL = json.loads((ASSETS / "palette.json").read_text(encoding="utf-8"))
HEX = PAL["ui"]
P = {k: hx(v) for k, v in HEX.items()}
RULE_ART = Image.open(UI / "panel_border.png").convert("RGBA")
DIVIDER_ART = Image.open(UI / "divider_fade.png").convert("RGBA")


def tint(white_art, colour):
    solid = Image.new("RGBA", white_art.size, colour)
    solid.putalpha(white_art.split()[3])
    return solid


def tile_fill(piece, w, h):
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y in range(0, h, piece.height):
        for x in range(0, w, piece.width):
            out.alpha_composite(piece, (x, y))
    return out


def nine(src, w, h, m):
    sw, sh = src.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(tile_fill(src.crop((m, m, sw - m, sh - m)), w - 2 * m, h - 2 * m), (m, m))
    out.alpha_composite(tile_fill(src.crop((m, 0, sw - m, m)), w - 2 * m, m), (m, 0))
    out.alpha_composite(tile_fill(src.crop((m, sh - m, sw - m, sh)), w - 2 * m, m), (m, h - m))
    out.alpha_composite(tile_fill(src.crop((0, m, m, sh - m)), m, h - 2 * m), (0, m))
    out.alpha_composite(tile_fill(src.crop((sw - m, m, sw, sh - m)), m, h - 2 * m), (w - m, m))
    for (sx, sy), (dx, dy) in [((0, 0), (0, 0)), ((sw - m, 0), (w - m, 0)),
                               ((0, sh - m), (0, h - m)), ((sw - m, sh - m), (w - m, h - m))]:
        out.alpha_composite(src.crop((sx, sy, sx + m, sy + m)), (dx, dy))
    return out


def panel(w, h, fill, rule):
    """Flat fill (none for a transparent centre) with the plain rule tinted to `rule`."""
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if fill is not None:
        ImageDraw.Draw(out).rectangle([0, 0, w - 1, h - 1], fill=P[fill])
    out.alpha_composite(nine(tint(RULE_ART, P[rule]), w, h, M), (0, 0))
    return out


# name -> (width, height, fill, rule). 16x16 files are 9-slice sources (margin 4); the rest draw 1:1.
BAKED = {
    "panel_seat": (16, 16, "panel", "hover"),
    "board_frame": (16, 16, "ink", "hover"),
    "next_strip": (16, 16, "ink", "raised"),
    "hover_panel": (16, 16, "ink", "rule_lit"),
    "button_ready": (16, 16, "raised", "rule"),
    "button_hover": (16, 16, "hover", "text"),
    "button_closed": (16, 16, "panel", "raised"),
    "portrait_frame": (16, 16, "ink", "rule"),
    "field": (16, 16, "ink", "rule"),
    "field_focus": (16, 16, "ink", "rule_lit"),
    "mark_cell": (24, 24, "mark", "rule"),
    "cursor": (24, 24, None, "bright"),
    "cell_legal": (24, 24, None, "rule_lit"),
    "checkbox_off": (12, 12, "ink", "rule"),
}


def bake():
    files = {}
    for name, (w, h, fill, rule) in BAKED.items():
        files[name] = panel(w, h, fill, rule)
    on = files["checkbox_off"].copy()
    ImageDraw.Draw(on).rectangle([4, 4, 7, 7], fill=P["bright"])
    files["checkbox_on"] = on
    left = tint(DIVIDER_ART, P["rule_lit"]).crop((DIVIDER_ART.width - 70, 0, DIVIDER_ART.width, DIVIDER_ART.height))
    files["divider_lit_left"] = left
    files["divider_lit_right"] = left.transpose(Image.FLIP_LEFT_RIGHT)
    arrow = Image.new("RGBA", (7, 4), (0, 0, 0, 0))
    ad = ImageDraw.Draw(arrow)
    for y in range(4):
        ad.line([(y, y), (6 - y, y)], fill=P["text"])
    files["option_arrow"] = arrow
    for name, img in files.items():
        img.save(UI / f"{name}.png")
    return files


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def bar_tones():
    """Bar rows light, mid, mid, dark. A gem has its outline (the track colour) and three own colours;
    the dark row is the darkest of those three, so it differs from the track."""
    out = {}
    track = P["panel"][:3]
    for k in ("red", "blue", "green", "yellow"):
        img = Image.open(ASSETS / f"gems/{k}.png").convert("RGBA")
        cols = sorted({c[:3] for c in img.get_flattened_data() if c[3] == 255} - {track, P["ink"][:3]}, key=lum)
        assert len(cols) == 3, (k, cols)
        dark, mid, light = cols
        out[k] = ["#%02x%02x%02x" % c for c in (light, mid, mid, dark)]
    out["hp"] = PAL["fill_tones"]["hp"]
    (UI / "bar_tones.json").write_text(json.dumps(out, indent="\t") + "\n", encoding="utf-8", newline="\n")
    return out


def palette_check(files):
    allowed = {v[:3] for v in P.values()}
    ok = True
    for name, img in sorted(files.items()):
        cols = set()
        partial = 0
        for c in img.get_flattened_data():
            if c[3] == 0:
                continue
            if c[3] != 255 and not name.startswith("divider"):
                partial += 1
            cols.add(c[:3])
        extra = cols - allowed
        status = "ok" if not extra and not partial else "FAIL"
        if status == "FAIL":
            ok = False
        names = sorted(k for k, v in P.items() if v[:3] in cols)
        print(f"  {name}.png {img.width}x{img.height}: {status} ({', '.join(names)})"
              + (f" extra {sorted('#%02x%02x%02x' % c for c in extra)}" if extra else "")
              + (f" partial alpha {partial}" if partial else ""))
    return ok


# ---------------------------------------------------------------- theme.tres
class ThemeWriter:
    def __init__(self):
        self.ext = {}
        self.subs = []
        self.items = []

    def tex(self, rel):
        key = "tex_" + Path(rel).stem
        self.ext.setdefault(key, ("Texture2D", f"res://assets/{rel}"))
        return f'ExtResource("{key}")'

    def font(self, rel):
        key = "font_" + Path(rel).stem
        self.ext.setdefault(key, ("FontFile", f"res://assets/{rel}"))
        return f'ExtResource("{key}")'

    def sub(self, kind, props):
        sid = f"sb_{len(self.subs)}"
        self.subs.append((sid, kind, props))
        return f'SubResource("{sid}")'

    def box_tex(self, name, margin=(4, 4, 4, 4), content=(4, 4, 4, 4)):
        props = [("texture", self.tex(f"ui/{name}.png"))]
        for side, m in zip(("left", "top", "right", "bottom"), margin):
            props.append((f"texture_margin_{side}", f"{float(m)}"))
        for side, m in zip(("left", "top", "right", "bottom"), content):
            props.append((f"content_margin_{side}", f"{float(m)}"))
        return self.sub("StyleBoxTexture", props)

    def box_flat(self, colour, content=(0, 0, 0, 0)):
        props = [("bg_color", col(colour))]
        for side, m in zip(("left", "top", "right", "bottom"), content):
            props.append((f"content_margin_{side}", f"{float(m)}"))
        return self.sub("StyleBoxFlat", props)

    def box_empty(self, content=(0, 0, 0, 0)):
        props = []
        for side, m in zip(("left", "top", "right", "bottom"), content):
            props.append((f"content_margin_{side}", f"{float(m)}"))
        return self.sub("StyleBoxEmpty", props)

    def box_line(self, colour):
        return self.sub("StyleBoxLine", [("color", col(colour)), ("thickness", "1")])

    def set(self, key, value):
        self.items.append((key, value))

    def text(self):
        steps = len(self.ext) + len(self.subs) + 1
        out = [f"[gd_resource type=\"Theme\" load_steps={steps} format=3]", ""]
        for key, (kind, path) in self.ext.items():
            out.append(f'[ext_resource type="{kind}" path="{path}" id="{key}"]')
        out.append("")
        for sid, kind, props in self.subs:
            out.append(f'[sub_resource type="{kind}" id="{sid}"]')
            for k, v in props:
                out.append(f"{k} = {v}")
            out.append("")
        out.append("[resource]")
        for k, v in self.items:
            out.append(f"{k} = {v}")
        return "\n".join(out) + "\n"


USED = set()


def col(name):
    USED.add(name)
    r, g, b, _ = P[name]
    return f"Color({r / 255:.8f}, {g / 255:.8f}, {b / 255:.8f}, 1)"


def write_theme():
    t = ThemeWriter()
    sans = t.font("fonts/PixeloidSans.ttf")
    bold = t.font("fonts/PixeloidSans-Bold.ttf")
    alagard = t.font("fonts/alagard.ttf")
    t.set("default_font", sans)
    t.set("default_font_size", "9")

    # Labels
    t.set("Label/colors/font_color", col("text"))
    t.set("Label/colors/font_outline_color", col("ink"))
    t.set("Label/constants/outline_size", "0")
    t.set("Label/constants/line_spacing", "0")
    t.set("Label/styles/normal", t.box_empty())
    t.set("TitleLabel/base_type", '&"Label"')
    t.set("TitleLabel/fonts/font", alagard)
    t.set("TitleLabel/font_sizes/font_size", "16")
    t.set("TitleLabel/colors/font_color", col("bright"))
    t.set("BoldLabel/base_type", '&"Label"')
    t.set("BoldLabel/fonts/font", bold)
    t.set("BoldLabel/font_sizes/font_size", "9")
    t.set("BoldLabel/colors/font_color", col("text"))
    t.set("RichTextLabel/colors/default_color", col("text"))
    t.set("RichTextLabel/fonts/normal_font", sans)
    t.set("RichTextLabel/fonts/bold_font", bold)
    t.set("RichTextLabel/font_sizes/normal_font_size", "9")
    t.set("RichTextLabel/font_sizes/bold_font_size", "9")

    # Panels
    seat = t.box_tex("panel_seat")
    t.set("Panel/styles/panel", seat)
    t.set("PanelContainer/styles/panel", seat)
    for variation, name in (("SeatPanel", "panel_seat"), ("BoardFrame", "board_frame"), ("NextStrip", "next_strip"),
                            ("HoverPanel", "hover_panel"), ("PortraitFrame", "portrait_frame")):
        t.set(f"{variation}/base_type", '&"Panel"')
        t.set(f"{variation}/styles/panel", t.box_tex(name))
    t.set("PopupPanel/styles/panel", t.box_tex("hover_panel"))
    t.set("TooltipPanel/styles/panel", t.box_tex("hover_panel", content=(6, 4, 6, 4)))
    t.set("TooltipLabel/colors/font_color", col("text"))
    t.set("TooltipLabel/fonts/font", sans)
    t.set("TooltipLabel/font_sizes/font_size", "9")

    # Buttons: normal is ready, hover and pressed share the hover fill, disabled is closed.
    ready = t.box_tex("button_ready")
    hover = t.box_tex("button_hover")
    closed = t.box_tex("button_closed")
    for state, box in (("normal", ready), ("hover", hover), ("pressed", hover), ("hover_pressed", hover),
                       ("disabled", closed), ("focus", t.box_empty())):
        t.set(f"Button/styles/{state}", box)
    for key, colour in (("font_color", "text"), ("font_hover_color", "bright"), ("font_pressed_color", "bright"),
                        ("font_hover_pressed_color", "bright"), ("font_focus_color", "text"),
                        ("font_disabled_color", "rule"), ("icon_normal_color", "text"), ("icon_hover_color", "bright"),
                        ("icon_pressed_color", "bright"), ("icon_hover_pressed_color", "bright"),
                        ("icon_focus_color", "text"), ("icon_disabled_color", "rule"),
                        ("font_outline_color", "ink")):
        t.set(f"Button/colors/{key}", col(colour))
    t.set("Button/constants/h_separation", "4")
    t.set("Button/constants/outline_size", "0")
    t.set("Button/fonts/font", sans)
    t.set("Button/font_sizes/font_size", "9")

    # Option buttons and their popup
    t.set("OptionButton/icons/arrow", t.tex("ui/option_arrow.png"))
    t.set("OptionButton/constants/arrow_margin", "4")
    t.set("OptionButton/constants/h_separation", "4")
    t.set("OptionButton/styles/normal", ready)
    t.set("OptionButton/styles/hover", hover)
    t.set("OptionButton/styles/pressed", hover)
    t.set("OptionButton/styles/hover_pressed", hover)
    t.set("OptionButton/styles/disabled", closed)
    t.set("OptionButton/styles/focus", t.box_empty())
    t.set("PopupMenu/styles/panel", t.box_tex("hover_panel"))
    t.set("PopupMenu/styles/hover", t.box_flat("hover", (4, 1, 4, 1)))
    t.set("PopupMenu/styles/separator", t.box_line("rule_dim"))
    t.set("PopupMenu/styles/labeled_separator_left", t.box_line("rule_dim"))
    t.set("PopupMenu/styles/labeled_separator_right", t.box_line("rule_dim"))
    for key, colour in (("font_color", "text"), ("font_hover_color", "bright"), ("font_disabled_color", "rule"),
                        ("font_separator_color", "rule"), ("font_accelerator_color", "rule"),
                        ("font_outline_color", "ink")):
        t.set(f"PopupMenu/colors/{key}", col(colour))
    t.set("PopupMenu/constants/v_separation", "4")
    t.set("PopupMenu/constants/h_separation", "4")
    t.set("PopupMenu/constants/outline_size", "0")
    t.set("PopupMenu/constants/item_start_padding", "4")
    t.set("PopupMenu/constants/item_end_padding", "4")
    t.set("PopupMenu/fonts/font", sans)
    t.set("PopupMenu/font_sizes/font_size", "9")

    # Check boxes: no button fill, the baked box as the icon
    for state in ("normal", "pressed", "hover", "hover_pressed", "disabled", "focus"):
        t.set(f"CheckBox/styles/{state}", t.box_empty((2, 2, 2, 2)))
        t.set(f"CheckButton/styles/{state}", t.box_empty((2, 2, 2, 2)))
    for key in ("checked", "checked_disabled", "radio_checked", "radio_checked_disabled"):
        t.set(f"CheckBox/icons/{key}", t.tex("ui/checkbox_on.png"))
    for key in ("unchecked", "unchecked_disabled", "radio_unchecked", "radio_unchecked_disabled"):
        t.set(f"CheckBox/icons/{key}", t.tex("ui/checkbox_off.png"))
    for key in ("checked", "checked_disabled", "checked_mirrored", "checked_disabled_mirrored"):
        t.set(f"CheckButton/icons/{key}", t.tex("ui/checkbox_on.png"))
    for key in ("unchecked", "unchecked_disabled", "unchecked_mirrored", "unchecked_disabled_mirrored"):
        t.set(f"CheckButton/icons/{key}", t.tex("ui/checkbox_off.png"))
    t.set("CheckBox/constants/h_separation", "4")
    t.set("CheckButton/constants/h_separation", "4")

    # Line edits
    t.set("LineEdit/styles/normal", t.box_tex("field", content=(6, 3, 6, 3)))
    t.set("LineEdit/styles/focus", t.box_tex("field_focus", content=(6, 3, 6, 3)))
    t.set("LineEdit/styles/read_only", t.box_tex("field", content=(6, 3, 6, 3)))
    for key, colour in (("font_color", "text"), ("font_selected_color", "bright"), ("font_placeholder_color", "rule"),
                        ("font_uneditable_color", "rule"), ("caret_color", "bright"), ("selection_color", "hover"),
                        ("clear_button_color", "text"), ("clear_button_color_pressed", "bright"),
                        ("font_outline_color", "ink")):
        t.set(f"LineEdit/colors/{key}", col(colour))
    t.set("LineEdit/constants/caret_width", "1")
    t.set("LineEdit/constants/minimum_character_width", "4")
    t.set("LineEdit/constants/outline_size", "0")
    t.set("LineEdit/fonts/font", sans)
    t.set("LineEdit/font_sizes/font_size", "9")

    # Scroll bars
    for bar in ("HScrollBar", "VScrollBar"):
        t.set(f"{bar}/styles/scroll", t.box_flat("ink", (3, 3, 3, 3)))
        t.set(f"{bar}/styles/scroll_focus", t.box_flat("ink", (3, 3, 3, 3)))
        t.set(f"{bar}/styles/grabber", t.box_flat("rule_dim", (3, 3, 3, 3)))
        t.set(f"{bar}/styles/grabber_highlight", t.box_flat("rule", (3, 3, 3, 3)))
        t.set(f"{bar}/styles/grabber_pressed", t.box_flat("rule_lit", (3, 3, 3, 3)))

    (UI / "theme.tres").write_text(t.text(), encoding="utf-8", newline="\n")
    return sorted(USED)


def main():
    files = bake()
    tones = bar_tones()
    print("bar tones (light, mid, mid, dark); the dark row is the gem's darkest own colour that is not the #262b44 track:")
    for k, v in tones.items():
        print(f"  {k}: {v}")
    print("palette check, every colour in every baked file:")
    ok = palette_check(files)
    used = write_theme()
    print("theme.tres colours used:", ", ".join(used))
    print(len(files), "textures baked under", UI)
    if not ok:
        print("PALETTE CHECK FAILED")
        sys.exit(1)
    print("palette check passed")


main()
