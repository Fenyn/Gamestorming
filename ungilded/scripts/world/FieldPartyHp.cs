using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Story;
using Ungilded.UI;

namespace Ungilded.World;

/// <summary>
/// The party's hit points on the field, one row per hero, bottom left (field_party_hp.tscn). The
/// rows show when a roamer under <see cref="Roamers"/> alerts, when the host shows them after a
/// fight, and while a hero is below max HP and the host reports a roamer of the lit room within
/// <see cref="PreviewMetres"/> of the leader (<see cref="SetNearRoamer"/>). They hide
/// <see cref="HoldSeconds"/> after the last of these, or after the last chase ends. While lines play
/// (<see cref="Quiet"/>) the layer is off and the time stands still.
/// </summary>
public partial class FieldPartyHp : CanvasLayer
{
    [Export] public PackedScene? RowScene { get; set; }

    /// <summary>The field's roamer layer. Every roamer added to it shows the rows when it alerts.</summary>
    [Export] public Node3D? Roamers { get; set; }

    [Export] public float HoldSeconds { get; set; } = 3f;

    /// <summary>Metres from the leader within which a lit-room roamer shows the rows of a hurt party.</summary>
    [Export] public float PreviewMetres { get; set; } = 8f;

    private Control _root = null!;
    private Container _rows = null!;
    private float _left;
    private bool _near, _hurt;
    private readonly HashSet<FieldRoamer> _roamers = new();
    private readonly List<(Label Name, Label Hp)> _rowLabels = new();

    /// <summary>True while the rows show.</summary>
    public bool Showing => Visible && _root.Visible;

    /// <summary>True while a dialogue plays over the field.</summary>
    public bool Quiet
    {
        get => !Visible;
        set => Visible = !value;
    }

    /// <summary>Seconds until the rows hide.</summary>
    public float SecondsLeft => _left;

    /// <summary>True while a hero is below max HP.</summary>
    public bool Hurt => _hurt;

    /// <summary>Each row as drawn: the name, then the HP text.</summary>
    public IReadOnlyList<string> Shown => _rowLabels.Select(r => $"{r.Name.Text} {r.Hp.Text}").ToList();

    public override void _Ready()
    {
        _root = GetNode<Control>("%Root");
        _rows = GetNode<Container>("%Rows");
        if (Roamers != null)
        {
            Roamers.ChildEnteredTree += WatchRoamer;
            Roamers.ChildExitingTree += ForgetRoamer;
        }
        HideNow();
    }

    public override void _Process(double delta)
    {
        if (Quiet || _rowLabels.Count == 0) return;
        if (Chasing() || _near && _hurt) ShowFor();
        if (!_root.Visible) return;
        _left -= (float)delta;
        if (_left <= 0f) HideNow();
    }

    /// <summary>Write one row per hero.</summary>
    public void SetHeroes(IReadOnlyList<HeroHealth> heroes)
    {
        foreach (var (name, _) in _rowLabels)
        {
            var row = (Node)name.Owner;
            _rows.RemoveChild(row);
            row.QueueFree();
        }
        _rowLabels.Clear();
        _hurt = heroes.Any(h => !h.Dead && h.Hp < h.MaxHp);
        if (RowScene == null) return;
        foreach (var hero in heroes)
        {
            var row = RowScene.Instantiate<Control>();
            _rows.AddChild(row);
            var labels = (Name: row.GetNode<Label>("%Name"), Hp: row.GetNode<Label>("%Hp"));
            labels.Name.Text = hero.Name;
            labels.Hp.Text = $"HP {hero.Hp}/{hero.MaxHp}";
            labels.Hp.Visible = !hero.Dead;
            row.GetNode<FateMark>("%Fate").Present(hero.Dead ? HeroFate.Dead : HeroFate.Well);
            _rowLabels.Add(labels);
        }
    }

    /// <summary>The host's report, each frame the party is free: a roamer of the lit room stands
    /// within <see cref="PreviewMetres"/> of the leader.</summary>
    public void SetNearRoamer(bool near) => _near = near;

    /// <summary>Show the rows for <see cref="HoldSeconds"/>. Nothing shows before any hero is set.</summary>
    public void ShowFor()
    {
        if (_rowLabels.Count == 0) return;
        _root.Visible = true;
        _left = HoldSeconds;
    }

    /// <summary>Hide the rows and forget the near roamer, as the field parks for a fight.</summary>
    public void HideNow()
    {
        _root.Visible = false;
        _left = 0f;
        _near = false;
    }

    private void WatchRoamer(Node node)
    {
        if (node is not FieldRoamer roamer || !_roamers.Add(roamer)) return;
        roamer.Alerted += OnAlerted;
    }

    private void ForgetRoamer(Node node)
    {
        if (node is not FieldRoamer roamer || !_roamers.Remove(roamer)) return;
        roamer.Alerted -= OnAlerted;
    }

    private void OnAlerted(FieldRoamer roamer) => ShowFor();

    private bool Chasing() => _roamers.Any(r => IsInstanceValid(r) && (r.Alerting || r.Chasing));
}
