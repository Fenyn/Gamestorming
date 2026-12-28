using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>A hero in the roster grid: a face, or a black shape until the hero joins.</summary>
public partial class RosterTile : Button
{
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
        face.Texture = HeroPortraits.Face(heroId);
        if (_away) face.SelfModulate = Colors.Black;
        var number = GetNode<Label>("%Number");
        (number.Visible, number.Text) = (place != null, $"{place}");
        GetNode<Control>("%Waiting").Visible = waiting && !_away;
        _name.Text = hero.Name;
        _name.Visible = !_away;
        _class.Text = _away ? source! : absence != null ? "Resting" : $"{hero.Class} {level}";
        TooltipText = absence ?? "";
        if (_away) (_class.AutowrapMode, _class.MaxLinesVisible, _class.SizeFlagsVertical, TooltipText) = (TextServer.AutowrapMode.WordSmart, 2, SizeFlags.ExpandFill, source!);
        Paint();
    }

    private void Paint()
    {
        bool lit = HasFocus();
        _name.AddThemeColorOverride("font_color", SetupTones.Of(this, SetupTone.Plain, lit));
        _class.AddThemeColorOverride("font_color", SetupTones.Of(this, _away ? SetupTone.Dim : SetupTone.Muted, lit));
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
