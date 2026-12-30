using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>A hero in the roster grid: a face, or a black shape until the hero joins.</summary>
public partial class RosterTile : Button
{
    /// <summary>Screen pixels to one pixel of a face. A tall hat is drawn at a smaller whole scale.</summary>
    [Export] public int FaceScale { get; set; } = 3;

    /// <summary>For a class line too long for the tile in the body font.</summary>
    [Export] public Font NarrowFont { get; set; } = null!;
    [Export] public int NarrowSize { get; set; } = 16;

    private Label _name = null!, _class = null!;
    private bool _member, _away;

    public string HeroId { get; private set; } = "";
    public bool Away => _away;

    public override void _Ready()
    {
        FocusEntered += Paint;
        FocusExited += Paint;
        MouseEntered += QueueRedraw;
        MouseExited += QueueRedraw;
    }

    /// <param name="place">The hero's number in the party, or null.</param>
    /// <param name="source">What brings a hero who has not joined, or null for one who has.</param>
    /// <param name="absence">Why a hero who has joined can't go out, or null.</param>
    public void Present(string heroId, int level, int? place, bool waiting, string? source, string? absence = null)
    {
        (_name, _class) = (GetNode<Label>("%Name"), GetNode<Label>("%Class"));
        (HeroId, _away, _member) = (heroId, source != null, place != null);
        var hero = FreeplayRoster.Find(heroId);
        var face = GetNode<TextureRect>("%Face");
        var middle = face.Position + face.Size / 2f;
        face.Texture = HeroPortraits.Face(heroId);
        if (face.Texture != null)
        {
            int scale = FaceScale;
            while (scale > 1 && face.Texture.GetHeight() * scale > face.Size.Y) scale--;
            face.Size = face.Texture.GetSize() * scale;
            face.Position = (middle - face.Size / 2f).Round();
        }
        if (_away) face.SelfModulate = Colors.Black;
        var rest = GetNode<FateMark>("%Fate");
        var fate = absence != null && !_away ? HeroFate.Resting : HeroFate.Well;
        rest.Present(fate);
        rest.Shade(face, fate);
        var number = GetNode<Label>("%Number");
        (number.Visible, number.Text) = (place != null, $"{place}");
        GetNode<Control>("%Waiting").Visible = waiting && !_away;
        _name.Text = hero.Name;
        _name.Visible = !_away;
        _class.Text = _away ? source! : $"{hero.Class} {level}";
        _class.Visible = fate == HeroFate.Well;
        if (!_away) FitClass();
        TooltipText = absence ?? "";
        if (_away) (_class.AutowrapMode, _class.MaxLinesVisible, _class.SizeFlagsVertical, TooltipText) = (TextServer.AutowrapMode.WordSmart, 2, SizeFlags.ExpandFill, source!);
        Paint();
    }

    private void FitClass()
    {
        float width = _class.GetThemeFont("font").GetStringSize(_class.Text, HorizontalAlignment.Left, -1, _class.GetThemeFontSize("font_size")).X;
        if (width <= GetNode<Control>("Words").Size.X) return;
        _class.AddThemeFontOverride("font", NarrowFont);
        _class.AddThemeFontSizeOverride("font_size", NarrowSize);
    }

    private void Paint()
    {
        bool lit = HasFocus();
        _name.AddThemeColorOverride("font_color", SetupTones.Of(this, SetupTone.Plain, lit));
        _class.AddThemeColorOverride("font_color", _away && !lit ? GetThemeColor("away", SetupTones.Type) : SetupTones.Of(this, _away ? SetupTone.Dim : SetupTone.Muted, lit));
        GetNode<Label>("%Number").AddThemeColorOverride("font_color", SetupTones.Of(this, SetupTone.Open, lit));
        GetNode<ActionPips>("%Waiting").Tint = SetupTones.Of(this, SetupTone.Open, lit);
        QueueRedraw();
    }

    public override void _Draw()
    {
        var area = new Rect2(Vector2.Zero, Size);
        DrawStyleBox(GetThemeStylebox("panel", HasFocus() ? "PartyRowBar" : _member || IsHovered() ? "PartyRowRest" : _away ? "SetupAway" : "PartySlot"), area);
    }
}
