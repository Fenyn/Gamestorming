using Ungilded.Terrain;
using Godot;

namespace Ungilded.Combat;

/// <summary>Capture and spike hooks: hovers that stand in for the mouse, the presenter's unit count
/// and the running session.</summary>
public partial class CombatScene
{
    /// <summary>Capture/dev use: how many tiles the movement bands currently cover.</summary>
    public int MoveBandTileCount => _targeting.LastBands.Count;

    /// <summary>
    /// Capture/dev use — the combat shot spike photographs the route preview with it. Hovers the
    /// farthest tile in the band that costs <paramref name="actions"/>, as if the mouse were there.
    /// False when no such tile is showing. Pass through <see cref="ClearHover"/> afterwards.
    /// </summary>
    public bool HoverBandTile(int actions) => HoverBandTile(actions, out _);

    /// <summary>Capture/dev use: <see cref="HoverBandTile(int)"/> that also returns the tile's world centre.</summary>
    public bool HoverBandTile(int actions, out Vector3 world)
    {
        world = Vector3.Zero;
        var from = _session?.CurrentActor?.GridPosition;
        if (from == null) return false;
        PF2e.Vector2Int? best = null;
        int bestDistance = -1;
        foreach (var (tile, option) in _targeting.LastBands)
        {
            if (option.Kind == MoveKind.Step || option.Actions != actions) continue;
            int distance = System.Math.Abs(tile.x - from.Value.x) + System.Math.Abs(tile.y - from.Value.y);
            if (distance > bestDistance) { bestDistance = distance; best = tile; }
        }
        if (best == null) return false;
        OnTileHovered(best);
        world = GridSpace.GridToWorld(best.Value, _board.Heights);
        return true;
    }

    /// <summary>
    /// Capture/dev use — photographs the markers on a slope. Hovers the band tile whose corners
    /// differ most in height and returns its world centre; false on a flat board or flat bands.
    /// </summary>
    public bool HoverSteepestBandTile(out Vector3 world)
    {
        world = Vector3.Zero;
        var heights = _board.Heights;
        if (!heights.HasTerrain) return false;
        PF2e.Vector2Int? best = null;
        int bestSpan = 0;
        foreach (var (tile, _) in _targeting.LastBands)
        {
            int span = heights.Corners(tile).HeightSpan;
            if (span > bestSpan) { bestSpan = span; best = tile; }
        }
        if (best == null) return false;
        OnTileHovered(best);
        world = GridSpace.GridToWorld(best.Value, heights);
        return true;
    }

    /// <summary>Capture/dev use: hover <paramref name="tile"/> as if the mouse were there, through the same
    /// path the pointer takes (targeting forecast, card slot, board badges).</summary>
    public void HoverTile(PF2e.Vector2Int tile) => OnTileHovered(tile);

    /// <summary>Capture/dev use: end a <see cref="HoverBandTile"/> hover.</summary>
    public void ClearHover() => OnTileHovered(null);

    /// <summary>
    /// How many unit visuals the presenter holds. Equals the encounter's unit count while an
    /// encounter runs, and 0 between encounters — the reset spike asserts on it.
    /// </summary>
    public int RegisteredUnitCount => _presenter?.UnitCount ?? 0;

    /// <summary>The running encounter's session, or null between encounters. Spikes drive player
    /// turns through its <see cref="CombatSession.PlayerActions"/>.</summary>
    public CombatSession? Session => _encounter.Session;

    /// <summary>Dev use: the running encounter's player-turn controller, as the menu drives it.</summary>
    public PlayerTurnController? Controller => _encounter.Controller;

    /// <summary>Dev use: the command menu.</summary>
    public Ungilded.UI.ActionBar CommandBar => _actionBar;

    /// <summary>Dev use: a board click on a tile, through the same gate as the mouse.</summary>
    public void ClickTile(PF2e.Vector2Int tile) => InEncounter(() => _targeting.Click(tile));

    /// <summary>Dev use: hover a tile as if the mouse were there; null ends the hover.</summary>
    public void HoverTile(PF2e.Vector2Int? tile) => OnTileHovered(tile);

    /// <summary>Dev use: put the pointer on grid intersection <paramref name="corner"/> (the minimum corner of that
    /// square) and hover a square it touches, as the mouse does when it aims a burst.</summary>
    public void HoverCorner(PF2e.Vector2Int corner)
    {
        InEncounter(() => _targeting.HoverCorner(corner));
        OnTileHovered(corner);
    }

    /// <summary>Dev use: put the pointer's ground point at <paramref name="point"/> (grid units) and hover the square
    /// under it, as the mouse does when it aims a cone or line.</summary>
    public void HoverPoint(PF2e.Vector2 point)
    {
        InEncounter(() => _targeting.HoverPoint(new Vector2(point.x, point.y)));
        OnTileHovered(new PF2e.Vector2Int((int)System.Math.Floor(point.x), (int)System.Math.Floor(point.y)));
    }

    /// <summary>Dev use: draw <paramref name="tiles"/> as the area template preview; an empty set clears it.</summary>
    public void ShowAreaPreview(System.Collections.Generic.IReadOnlyCollection<PF2e.Vector2Int> tiles)
        => _targeting.Overlay.SetAreaPreview(tiles);

    /// <summary>Dev use: stand a unit's visual on its engine square after a spike moved it on the grid.</summary>
    public void SnapUnitVisual(PF2e.Core.ICharacter character)
    {
        if (_board.Units.For(character) is { } visual) visual.PlaceOnGround(character.GridPosition, _board.Heights);
    }

    /// <summary>Dev use: frame two tiles as an aimed order does; <see cref="RestoreCamera"/> undoes it.</summary>
    public void FrameTiles(PF2e.Vector2Int from, PF2e.Vector2Int to)
        => _cameraRig.FrameAction(GridSpace.GridToWorld(from, _board.Heights), GridSpace.GridToWorld(to, _board.Heights));

    /// <summary>Dev use: return the camera to the planning view.</summary>
    public void RestoreCamera() => _cameraRig.RestorePlanningView(immediate: true);

    /// <summary>Dev use: a tile's centre on screen, in HUD pixels, or null behind the camera.</summary>
    public Vector2? TileScreenPoint(PF2e.Vector2Int tile)
    {
        var world = GridSpace.GridToWorld(tile, _board.Heights);
        return _cameraRig.Camera.IsPositionBehind(world) ? null : _cameraRig.Camera.UnprojectPosition(world);
    }

    /// <summary>Dev use: the card that shows the hovered or targeted unit.</summary>
    public Ungilded.UI.UnitInspectPanel TargetCard => _cards.TargetCard;

    /// <summary>Dev use: the hero card, with the action squares and the reaction diamond.</summary>
    public Ungilded.UI.UnitInspectPanel InspectPanel => _inspectPanel;

    /// <summary>Dev use: show one battle event with no rules behind it, such as a Strike the AI does not choose.</summary>
    public System.Threading.Tasks.Task PresentProbe(PF2e.Core.BattleEvent evt) =>
        InEncounter(() => _presenter!.Present(evt));

    /// <summary>Dev use: the forecast card's presenter, with the HP ghosts.</summary>
    public ForecastPresenter Forecasts => _targeting.Forecasts;

    /// <summary>Dev use: a unit's padded screen rect from its feet to its HP bar, or null off screen.</summary>
    public Rect2? UnitScreenRect(PF2e.Core.ICharacter unit) => _geometry.UnitScreenRect(unit);

    /// <summary>Dev use: the button hints along the bottom edge, as drawn.</summary>
    public System.Collections.Generic.IReadOnlyList<string> CommandHints => _geometry.CommandPrompt.HintLabels;

    /// <summary>Dev use: the timeline.</summary>
    public Ungilded.UI.TurnOrderBar TurnBar => _turnBar;

    /// <summary>Dev use: how many gold tutorial tiles the board shows.</summary>
    public int GuideTileCount => _moveBands.GuideTileCount;

    /// <summary>Dev use: the combat log as plain text, one line per row.</summary>
    public string LogText => _log.HistoryText;

    /// <summary>Dev use: the roll the dice panel shows, or null.</summary>
    public Ungilded.UI.CombatRoll? RollShowing => _dice.Showing;
}
