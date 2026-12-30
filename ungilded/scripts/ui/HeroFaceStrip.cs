using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>The top of the corner: a face for each hero the player commands, the button that puts
/// them all on autobattle, and the Journal button.</summary>
public partial class HeroFaceStrip : HBoxContainer
{
    /// <summary>Raised with (hero id, on) when a face is clicked.</summary>
    public event Action<int, bool>? AutobattleToggled;
    /// <summary>Raised when the button for the whole party is clicked. It is lit while every listed hero is on autobattle.</summary>
    public event Action<bool>? AllToggled;

    [Export] public PackedScene FaceScene { get; set; } = null!;
    [Export] public Container Faces { get; set; } = null!;
    [Export] public Button AutobattleAll { get; set; } = null!;
    [Export] public Button Journal { get; set; } = null!;

    private readonly List<HeroFace> _faces = new();
    private IReadOnlyList<HeroFaceView> _heroes = Array.Empty<HeroFaceView>();
    private bool _locked;

    /// <summary>True while a tutorial keeps the heroes off autobattle.</summary>
    public bool Locked
    {
        get => _locked;
        set { if (_locked == value) return; _locked = value; Refresh(); }
    }

    public HeroFace? FaceFor(int heroId) => _faces.FirstOrDefault(face => face.HeroId == heroId);

    /// <summary>The faces and the buttons beside them, in reading order.</summary>
    public IEnumerable<Button> Buttons => _faces.Cast<Button>().Append(AutobattleAll).Append(Journal);

    public override void _Ready()
    {
        AutobattleAll.Toggled += on => AllToggled?.Invoke(on);
        Settings.KeyBindings.Watch(this, () => Journal.TooltipText = $"Journal ({InputNames.KeyLabelFor(InputNames.Journal)})");
        Refresh();
    }

    public void Render(IReadOnlyList<HeroFaceView> heroes)
    {
        if (_heroes.SequenceEqual(heroes)) return;
        _heroes = heroes;
        Refresh();
    }

    private void Refresh()
    {
        while (_faces.Count > _heroes.Count)
        {
            var face = _faces[^1];
            _faces.RemoveAt(_faces.Count - 1);
            Faces.RemoveChild(face);
            face.QueueFree();
        }
        while (_faces.Count < _heroes.Count)
        {
            var face = FaceScene.Instantiate<HeroFace>();
            face.AutobattleToggled += (id, on) => AutobattleToggled?.Invoke(id, on);
            Faces.AddChild(face);
            _faces.Add(face);
        }
        for (int i = 0; i < _heroes.Count; i++) _faces[i].Render(_heroes[i], _locked);
        var living = _heroes.Where(hero => !hero.Fallen).ToList();
        bool all = living.Count > 0 && living.All(hero => hero.Autobattle);
        AutobattleAll.SetPressedNoSignal(all);
        AutobattleAll.Disabled = _locked || living.Count == 0;
        AutobattleAll.TooltipText = all ? "Stop autobattle for all heroes" : "Autobattle for all heroes";
    }
}
