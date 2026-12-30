using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Settings;
using Ungilded.UI;

namespace Ungilded.World;

/// <summary>What the interact key does here: a light round the target and a few small words by it, as "(E) Talk".
/// <see cref="Flash"/> shows other words for a moment, then hides, so a use with no system behind it yet still shows
/// something. The host puts the words in their place on <see cref="Placing"/>.</summary>
public partial class InteractCue : Node3D
{
    [Export] public float FadeSeconds { get; set; } = 0.12f;

    /// <summary>Pixels between the words and the edge of the screen.</summary>
    [Export] public float ScreenMargin { get; set; } = 12f;

    /// <summary>Raised each frame while the words show, once everyone and the camera have moved.</summary>
    public event Action? Placing;

    private Label _words = null!;
    private CanvasLayer _layer = null!;
    private TargetGlow _glow = null!;
    private FarPointers _pointers = null!;
    private Node3D? _over;
    private IReadOnlyList<GeometryInstance3D> _things = Array.Empty<GeometryInstance3D>();
    private string _verb = "";
    private SceneTreeTimer? _flash;
    private float _share;
    private bool _quiet;

    /// <summary>True from <see cref="ShowKey"/> or <see cref="Flash"/> until <see cref="Dismiss"/>, drawn or not.</summary>
    public bool Showing { get; private set; }

    public string Text => _words.Text;

    /// <summary>Pixels across and up the words take.</summary>
    public Vector2 TextSize => _words.GetMinimumSize();

    /// <summary>True while a <see cref="Flash"/> shows.</summary>
    public bool Flashing => _flash != null;

    /// <summary>True while the key is on screen.</summary>
    public bool KeyDrawn => Showing && !Flashing && !_quiet;

    /// <summary>True while the party can't press the key. The key is not drawn then; a <see cref="Flash"/> still is.</summary>
    public bool Quiet
    {
        get => _quiet;
        set
        {
            _quiet = value;
            Draw();
        }
    }

    public override void _Ready()
    {
        _words = GetNode<Label>("%Words");
        _layer = GetNode<CanvasLayer>("%Layer");
        _glow = GetNode<TargetGlow>("%Glow");
        _pointers = GetNode<FarPointers>("%Pointers");
        KeyBindings.Watch(this, ReadKey);
        Fade(0f);
    }

    private void ReadKey()
    {
        if (Showing && !Flashing) _words.Text = KeyText();
    }

    private string KeyText() => $"({InputNames.KeyLabelFor(InputNames.Interact)}) {_verb}";

    /// <summary>Light <paramref name="things"/>, which stand for <paramref name="over"/>, and name what the key does there.</summary>
    public void ShowKey(Node3D over, IReadOnlyList<GeometryInstance3D> things, string verb)
    {
        _flash = null;
        if (over != _over || !Showing) Fade(0f);
        (_over, _things, _verb) = (over, things, verb);
        _words.Text = KeyText();
        Showing = true;
        Draw();
    }

    /// <summary>Show these from afar: a faint line round each and a pointer over it. The one the key is on keeps its full line and its words.</summary>
    public void Mark(IReadOnlyList<CueMark> marks)
    {
        _glow.Rest(marks);
        _pointers.Point(marks);
    }

    /// <summary>Work out the lines of things that may be marked later.</summary>
    public void Prepare(IReadOnlyList<GeometryInstance3D> things) => _glow.Prepare(things);

    /// <summary>Show <paramref name="text"/> for <paramref name="seconds"/>, then hide.</summary>
    public void Flash(string text, float seconds)
    {
        _words.Text = text;
        Showing = true;
        var timer = GetTree().CreateTimer(seconds);
        _flash = timer;
        Draw();
        timer.Timeout += () =>
        {
            if (_flash == timer && IsInstanceValid(this)) Dismiss();
        };
    }

    public void Dismiss()
    {
        _flash = null;
        Showing = false;
        Draw();
    }

    /// <summary>Put the middle of the words at <paramref name="middle"/> on screen, or as near as the edge lets them.</summary>
    public void PlaceAt(Vector2 middle)
    {
        var view = GetViewport().GetVisibleRect().Grow(-ScreenMargin);
        _words.Size = TextSize;
        _words.Position = (middle - TextSize * 0.5f).Clamp(view.Position, view.End - TextSize).Round();
    }

    private void Draw()
    {
        if (KeyDrawn && _over != null) _glow.Light(_over, _things);
        else _glow.Dim();
        _pointers.Named = Showing && (Flashing || !_quiet) ? _over : null;
    }

    private void Fade(float share)
    {
        _share = share;
        _words.Modulate = _words.Modulate with { A = share };
        _layer.Visible = share > 0f && IsVisibleInTree();
    }

    public override void _Process(double delta)
    {
        bool drawn = Showing && (Flashing || !_quiet);
        if (drawn) Placing?.Invoke();
        Fade(Mathf.MoveToward(_share, drawn ? 1f : 0f, (float)delta / FadeSeconds));
    }

    /// <summary>A canvas layer does not hide with the field. The words go while a menu has the game paused, and fade in after it.</summary>
    public override void _Notification(int what)
    {
        if (what == NotificationPaused && IsNodeReady()) Fade(0f);
        if (what != NotificationVisibilityChanged || !IsNodeReady()) return;
        _layer.Visible = _share > 0f && IsVisibleInTree();
        _pointers.Visible = IsVisibleInTree();
    }
}
