using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>The key cue of a <see cref="FieldSegment"/>: the light round what the interact key works on and the words by it,
/// and a short label after some uses ("Locked", an item's name).</summary>
public partial class FieldSegment
{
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
        var toDoor = area is ScreenExit exit && exit.DoorSide >= 0 && exit.DoorSide < DoorWays.Length ? DoorWays[exit.DoorSide] : default;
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

    private void AddCue()
    {
        if (CueScene == null) return;
        _cue = CueScene.Instantiate<InteractCue>();
        AddChild(_cue);
        _cue.Quiet = _held;
        _cue.Placing += PlaceWords;
    }

    private void OnStanding(Node3D area, bool inside)
    {
        if (inside) StartStanding();
        if (_cue == null) return;
        if (!inside)
        {
            if (area == _cueOver && !_cue.Flashing) _cue.Dismiss();
            CueStanding();
            return;
        }
        if (KeyTarget() == area) ShowCue(area);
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

    private Vector3? ItemAt(StorySpot spot) => Stage.Look?.Dressing?.BodyItemAt(spot.BeatId);

    /// <summary>Of the examined spots the leader stands in that can play now, the one whose item is nearest.</summary>
    /// <remarks>The one the cue is over counts as nearer by <see cref="CueKeepMetres"/>.</remarks>
    private StorySpot? NearestExamined()
    {
        if (_leader == null) return null;
        var at = Flat(_leader.GlobalPosition);
        return _spots.Where(s => s.IsExamined && s.LeaderInside && CanPlay(s))
            .MinBy(s => CueDistance(s, at));
    }

    /// <summary>What the interact key works now, and so what the cue shows over: the nearest of the examined spots and the
    /// interact exits the leader stands in. A spot as near as an exit comes first. An exit that shows no cue does not count.</summary>
    private Node3D? KeyTarget()
    {
        if (_leader == null) return null;
        var at = Flat(_leader.GlobalPosition);
        var spot = NearestExamined();
        var exit = _exitScreen.Keys.Where(e => e.Trigger == ExitTrigger.Interact && e.LeaderInside && !Silent(e))
            .MinBy(e => CueDistance(e, at));
        if (spot == null || exit == null) return (Node3D?)spot ?? exit;
        return CueDistance(exit, at) < CueDistance(spot, at) ? exit : spot;
    }

    /// <summary>Metres by which another target has to be nearer before the cue leaves the one it is over, so that it does not
    /// jump to and fro between two people who walk by.</summary>
    [Export] public float CueKeepMetres { get; set; } = 0.3f;

    private float CueDistance(Node3D area, Vector2 from) =>
        Flat((area is StorySpot spot ? ItemAt(spot) : null) ?? area.GlobalPosition).DistanceTo(from) - (area == CueOver ? CueKeepMetres : 0f);

    private bool Silent(ScreenExit exit) => LeaveShut(exit) && !ShutExitsSpeak || LeadsNowhere(exit);

    /// <summary>Show the key for what it works now, and move it as the leader comes nearer to another.</summary>
    private void CueStanding()
    {
        if (_cue == null || _cue.Flashing) return;
        var target = KeyTarget();
        if (target == null) _cue.Dismiss();
        else if (!_cue.Showing || target != _cueOver) ShowCue(target);
    }

    /// <summary>The floor point the cue floats over: the foot of the wall under the lever or sigil an
    /// examined spot is for, the steps a way out climbs, or else the area's own centre.</summary>
    private Vector3 CueFloor(Node3D area)
    {
        var at = area.GlobalPosition;
        var tile = Plan.Merged(Ungilded.Terrain.GridSpace.WorldToGrid(at));
        if (area is ScreenExit && (Stage.Look?.Dressing as Props.SewerDressing)?.Interactables
                .FirstOrDefault(p => p.Tile == new Vector2I(tile.x, tile.y)).Node?.FindChild(Props.SewerDressing.CueMarker, owned: false) is Node3D cue && cue.IsVisibleInTree())
            return cue.GlobalPosition;
        if (area is StorySpot { Kind: StorySpotKind.Save } && area.GetChildren().OfType<SavePoint>().FirstOrDefault() is { } statue)
            return statue.GlobalPosition;
        if (area is not StorySpot { Kind: StorySpotKind.Examine } spot) return at;
        if (ItemAt(spot) is { } item) return item with { Y = at.Y };
        return Stage.Look?.Dressing?.WallPropBy(new Vector2I(tile.x, tile.y)) is { } prop
            ? prop.GlobalPosition with { Y = at.Y }
            : at;
    }

    /// <summary>Show a short state label ("Locked") over the area the cue stands on, for
    /// <see cref="CueFlashSeconds"/>.</summary>
    private void ShowLabel(string text)
    {
        if (_cueOver != null) ShowLabel(text, CueFloor(_cueOver) + CueRise(_cueOver) - CueRise(null));
    }

    private void ShowLabel(string text, Vector3 floor)
    {
        _cueAt = floor + CueRise(null);
        PlaceAnew();
        _cue?.Flash(text, CueFlashSeconds);
    }

    private void HideCue() => _cue?.Dismiss();

    /// <summary>Hide the cue and forget the area it stood over, before that area is freed.</summary>
    private void ForgetCue()
    {
        HideCue();
        ForgetMarks();
        _cueOver = null;
        _cueThings = System.Array.Empty<GeometryInstance3D>();
    }
}
