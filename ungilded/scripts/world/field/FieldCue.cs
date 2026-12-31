using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>The key cue of a <see cref="FieldSegment"/>: the light round what the interact key works on and the words by it,
/// and a short label after some uses ("Locked", an item's name).</summary>
public partial class FieldCue : Node3D
{
    private FieldInputs _inputs = null!;
    private PartyHold _hold = null!;
    private BuiltFloor _floor = null!;
    private GateRules _rules = null!;
    private FieldParty _party = null!;
    private FieldPeople _people = null!;
    private FieldCutaway _cutaway = null!;
    private FieldInteractions _interactions = null!;

    internal void Wire(FieldInputs inputs, PartyHold hold, BuiltFloor floor, GateRules rules, FieldParty party, FieldPeople people, FieldCutaway cutaway, FieldInteractions interactions)
    {
        _inputs = inputs;
        _hold = hold;
        _floor = floor;
        _rules = rules;
        _party = party;
        _people = people;
        _cutaway = cutaway;
        _interactions = interactions;
    }

    private TerrainStage Stage => _inputs.Stage;

    /// <summary>The key cue shown over an interact exit or an examined spot the leader stands on.</summary>
    [Export] public PackedScene? CueScene { get; set; }

    /// <summary>Metres above the floor the cue floats.</summary>
    [Export] public float CueHeight { get; set; } = 1.6f;

    /// <summary>The same over a save point, clear of its statue.</summary>
    [Export] public float SaveCueHeight { get; set; } = 2.15f;

    /// <summary>Metres above the floor the words stand where there is nothing to light.</summary>
    [Export] public float PlainCueHeight { get; set; } = 1.1f;

    /// <summary>Metres from the middle of a doorway's tile to the words, toward its door.</summary>
    [Export] public float DoorCueReach { get; set; } = 0.5f;

    /// <summary>The point the words belong to where there is nothing to light: the door of a doorway, or the middle of the area.</summary>
    private Vector3 PlainCueAt(Node3D area)
    {
        var rise = area is StorySpot { CueHeight: > 0f } or StorySpot { Kind: StorySpotKind.Save } ? CueRise(area) : Vector3.Up * PlainCueHeight;
        var toDoor = area is ScreenExit exit && exit.DoorSide >= 0 && exit.DoorSide < FieldParty.DoorWays.Length ? FieldParty.DoorWays[exit.DoorSide] : default;
        return CueFloor(area) + rise + new Vector3(toDoor.x, 0f, toDoor.y) * DoorCueReach;
    }

    private Vector3 CueRise(Node3D? area) => Vector3.Up * area switch
    {
        StorySpot { CueHeight: > 0f } spot => spot.CueHeight,
        StorySpot { Kind: StorySpotKind.Save } => SaveCueHeight,
        _ => CueHeight,
    };

    /// <summary>Seconds a label stays.</summary>
    [Export] public float CueFlashSeconds { get; set; } = 1f;

    private InteractCue? _cue;
    private Node3D? _cueOver;
    private IReadOnlyList<GeometryInstance3D> _cueThings = System.Array.Empty<GeometryInstance3D>();

    /// <summary>The point the words stand over where nothing is lit.</summary>
    private Vector3 _cueAt;

    /// <summary>The area the cue shows over, or null while it is hidden.</summary>
    public Node3D? CueOver => _cue?.Showing == true ? _cueOver : null;

    /// <summary>The text the cue shows, or "" while it is hidden.</summary>
    public string CueText => _cue?.Showing == true ? _cue.Text : "";

    /// <summary>True while the key is on screen. It is not while the party is held, as for a line.</summary>
    public bool KeyDrawn => _cue?.KeyDrawn == true;

    internal void AddCue()
    {
        if (CueScene == null) return;
        _cue = CueScene.Instantiate<InteractCue>();
        AddChild(_cue);
        _cue.Quiet = _hold.Held;
        _cue.Placing += PlaceWords;
    }

    /// <summary>Keep the key off the screen while the party is held.</summary>
    internal void SetQuiet(bool quiet)
    {
        if (_cue != null) _cue.Quiet = quiet;
    }

    /// <summary>Get ready to light up things that may show later in this room.</summary>
    internal void Prepare(IReadOnlyList<GeometryInstance3D> things) => _cue?.Prepare(things);

    /// <summary>The leader came into an area or left it.</summary>
    internal void Standing(Node3D area, bool inside)
    {
        if (_cue == null) return;
        if (!inside)
        {
            if (area == _cueOver && !_cue.Flashing) _cue.Dismiss();
            CueStanding();
            return;
        }
        if (_interactions.KeyTarget() == area) ShowCue(area);
        else CueStanding();
    }

    private void ShowCue(Node3D area)
    {
        if (_cue == null) return;
        _cueOver = area;
        _cueThings = CueThings(area);
        _cueAt = _cueThings.Count > 0 ? CueFloor(area) + CueRise(area) : PlainCueAt(area);
        PlaceAnew();
        _cue.ShowKey(area, _cueThings, CueVerb(area));
    }

    /// <summary>Show the key for what it works now, and move it as the leader comes nearer to another.</summary>
    internal void CueStanding()
    {
        if (_cue == null || _cue.Flashing) return;
        var target = _interactions.KeyTarget();
        if (target == null) _cue.Dismiss();
        else if (!_cue.Showing || target != _cueOver) ShowCue(target);
    }

    /// <summary>The floor point the cue floats over: the foot of the wall under the lever or sigil an
    /// examined spot is for, the steps a way out climbs, or else the area's own centre.</summary>
    private Vector3 CueFloor(Node3D area)
    {
        var at = area.GlobalPosition;
        var tile = _floor.Plan.Merged(Ungilded.Terrain.GridSpace.WorldToGrid(at));
        if (area is ScreenExit && (Stage.Look?.Dressing as Props.SewerDressing)?.Interactables
                .FirstOrDefault(p => p.Tile == new Vector2I(tile.x, tile.y)).Node?.FindChild(Props.SewerDressing.CueMarker, owned: false) is Node3D cue && cue.IsVisibleInTree())
            return cue.GlobalPosition;
        if (area is StorySpot { Kind: StorySpotKind.Save } && area.GetChildren().OfType<SavePoint>().FirstOrDefault() is { } statue)
            return statue.GlobalPosition;
        if (area is not StorySpot { Kind: StorySpotKind.Examine } spot) return at;
        if (_interactions.ItemAt(spot) is { } item) return item with { Y = at.Y };
        return Stage.Look?.Dressing?.WallPropBy(new Vector2I(tile.x, tile.y)) is { } prop
            ? prop.GlobalPosition with { Y = at.Y }
            : at;
    }

    /// <summary>Show a short state label ("Locked") over the area the cue stands on, for
    /// <see cref="CueFlashSeconds"/>.</summary>
    internal void ShowLabel(string text)
    {
        if (_cueOver != null) ShowLabel(text, CueFloor(_cueOver) + CueRise(_cueOver) - CueRise(null));
    }

    internal void ShowLabel(string text, Vector3 floor)
    {
        _cueAt = floor + CueRise(null);
        PlaceAnew();
        _cue?.Flash(text, CueFlashSeconds);
    }

    /// <summary>The key has worked <paramref name="area"/>: show what came of it, or put the cue away.</summary>
    internal void Answer(Node3D area, string label)
    {
        if (_cueOver != area) return;
        if (label.Length > 0) ShowLabel(label);
        else HideCue();
    }

    internal void HideCue() => _cue?.Dismiss();

    /// <summary>Forget the cue if it is over <paramref name="area"/>, which is about to go.</summary>
    internal void Drop(Node3D area)
    {
        if (_cueOver == area) ForgetCue();
    }

    /// <summary>Hide the cue and forget the area it stood over, before that area is freed.</summary>
    internal void ForgetCue()
    {
        HideCue();
        ForgetMarks();
        _cueOver = null;
        _cueThings = System.Array.Empty<GeometryInstance3D>();
    }
}
