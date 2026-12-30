using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>A line of a list: the focused one is lit, and the one whose options are open has a border.</summary>
public partial class SetupRow : Button
{
    [Export] public float LeadWidth { get; set; }
    [Export] public float CellWidth { get; set; }
    /// <summary>The space over and under a text of more than one line, together.</summary>
    [Export] public float WrapPad { get; set; }
    /// <summary>The side of the middle of a face a row shows, in the face's own pixels.</summary>
    [Export] public int FaceCrop { get; set; } = 18;

    private Label _lead = null!, _text = null!, _note = null!;
    private TextureRect _icon = null!, _face = null!;
    private HBoxContainer _cells = null!;
    private ActionPips _cost = null!;
    private RankMarks _marks = null!;
    private Label _tick = null!;
    private bool _marked, _hovered;
    private float _height;

    public SetupItem Item { get; private set; } = new("", "");

    /// <summary>Its options are open in the next panel.</summary>
    public bool Marked { get => _marked; set { if (_marked == value) return; _marked = value; QueueRedraw(); } }

    public override void _Ready()
    {
        (_lead, _text, _note, _tick) = (GetNode<Label>("%Lead"), GetNode<Label>("%Text"), GetNode<Label>("%Note"), GetNode<Label>("%Tick"));
        (_icon, _face, _cells) = (GetNode<TextureRect>("%Icon"), GetNode<TextureRect>("%Face"), GetNode<HBoxContainer>("%Cells"));
        (_cost, _marks) = (GetNode<ActionPips>("%Cost"), GetNode<RankMarks>("%Marks"));
        _height = CustomMinimumSize.Y;
        _text.Resized += Grow;
        FocusEntered += Paint;
        FocusExited += Paint;
        MouseEntered += () => { _hovered = true; QueueRedraw(); };
        MouseExited += () => { _hovered = false; QueueRedraw(); };
        Paint();
    }

    /// <param name="narrow">The row shares its line with another.</param>
    public void Present(SetupItem item, bool leads, bool narrow = false)
    {
        Item = item;
        TooltipText = item.Hover;
        FocusMode = item.Idle ? FocusModeEnum.None : FocusModeEnum.All;
        MouseDefaultCursorShape = item.Idle ? CursorShape.Arrow : CursorShape.PointingHand;
        if (IsNodeReady()) Fill(leads, narrow); else Ready += () => Fill(leads, narrow);
    }

    private void Fill(bool leads, bool narrow)
    {
        if (narrow)
        {
            _text.ThemeTypeVariation = ThemeNames.SetupBody;
            var line = GetNode<HBoxContainer>("Line");
            int gap = GetThemeConstant("narrow_gap", SetupTones.Type);
            line.AddThemeConstantOverride("separation", gap);
            (line.OffsetLeft, line.OffsetRight) = (gap, -gap);
        }
        (_lead.Visible, _lead.Text, _lead.CustomMinimumSize) = (leads, Item.Lead, new(LeadWidth, 0));
        _text.Text = Item.Text;
        (_note.Text, _note.Visible) = (Item.Note, Item.Note.Length > 0);
        (_icon.Texture, _icon.Visible) = (Item.Icon, Item.Icon != null);
        (_face.Texture, _face.Visible) = (Small(Item.Face), Item.Face != null);
        _tick.Visible = Item.Ticked == true;
        _cost.Show(Item.Cost);
        _marks.Show(Item.Marks);
        foreach (string cell in Item.Cells) _cells.AddChild(Cell(cell));
        _cells.Visible = Item.Cells.Count > 0;
        Paint();
    }

    /// <summary>The row is as high as its text needs.</summary>
    private void Grow()
    {
        int lines = _text.GetLineCount();
        float height = lines < 2 ? _height : Mathf.Max(_height, lines * _text.GetLineHeight() + WrapPad);
        if (_text.Size.X > 1f && !Mathf.IsEqualApprox(height, CustomMinimumSize.Y)) SetDeferred(Control.PropertyName.CustomMinimumSize, new Vector2(CustomMinimumSize.X, height));
    }

    /// <summary>The middle of a face, so its pixels are a whole number of screen pixels wide.</summary>
    private Texture2D? Small(Texture2D? face)
    {
        if (face is not AtlasTexture whole) return face;
        var side = new Vector2(FaceCrop, FaceCrop);
        return new AtlasTexture { Atlas = whole.Atlas, Region = new Rect2(whole.Region.Position + ((whole.Region.Size - side) / 2f).Floor(), side) };
    }

    private Label Cell(string text) => new()
    {
        Text = text, CustomMinimumSize = new(CellWidth, 0), HorizontalAlignment = HorizontalAlignment.Center,
        ThemeTypeVariation = ThemeNames.SetupText, MouseFilter = MouseFilterEnum.Ignore,
    };

    private void Paint()
    {
        bool lit = HasFocus();
        var plain = SetupTones.Of(this, Item.Tone, lit);
        foreach (var label in _cells.GetChildren().OfType<Label>().Append(_text).Append(_tick)) label.AddThemeColorOverride("font_color", plain);
        _lead.AddThemeColorOverride("font_color", SetupTones.Of(this, Item.Tone == SetupTone.Dim ? SetupTone.Dim : SetupTone.Muted, lit));
        SetupTones.Paint(this, _note, Item.NoteTone, lit);
        _icon.Modulate = new Color(1, 1, 1, Item.Tone == SetupTone.Dim ? GetThemeConstant("dim_icon_percent", SetupTones.Type) / 100f : 1);
        _cost.Tint = _marks.Tint = lit ? plain : SetupTones.Of(this, Item.Tone == SetupTone.Dim ? SetupTone.Dim : SetupTone.Open, false);
        QueueRedraw();
    }

    public override void _Draw()
    {
        var area = new Rect2(Vector2.Zero, Size);
        if (HasFocus()) DrawStyleBox(GetThemeStylebox("panel", "PartyRowBar"), area);
        else if (_marked || _hovered && !Item.Idle) DrawStyleBox(GetThemeStylebox("panel", "PartyRowRest"), area);
    }
}

/// <summary>The text colors of the setup screens, from the theme type "SetupTone".</summary>
public static class SetupTones
{
    public const string Type = "SetupTone";

    public static Color Of(Control control, SetupTone tone, bool lit = false)
        => control.GetThemeColor(lit ? tone == SetupTone.Dim ? "lit_dim" : "lit" : tone.ToString().ToLowerInvariant(), Type);

    /// <summary>Color <paramref name="label"/>, and make it bold for a choice still to make.</summary>
    public static void Paint(Control control, Label label, SetupTone tone, bool lit = false)
    {
        label.AddThemeColorOverride("font_color", Of(control, tone, lit));
        if (tone == SetupTone.Open) label.AddThemeFontOverride("font", control.GetThemeFont("open", Type));
        else label.RemoveThemeFontOverride("font");
    }
}
