using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.RuleEvents.Features.Spells.Auras;
using PF2e.Spellcasting.Forms;
using PF2e.Spellcasting.Illusions;
using PF2e.Spellcasting.Walls;
using PF2e.Spellcasting.Zones;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Board views of encounter rule state that has no token of its own: aura rings, spell walls and
/// illusory objects. It also tells each token what to show: invisibility (an ally see-through, a
/// foe by the player's side's detection), a polymorph form and a side change. A hidden foe's square
/// is marked here. Reads Core state inside the encounter's runtime; between encounters it draws
/// nothing. Built in code by <see cref="CombatScene"/> once and reused.
/// </summary>
public partial class BoardRuleViews : Node3D
{
    /// <summary>Seconds between token checks with no rule event, for detection that light or a move changed.</summary>
    [Export] public float TokenRefreshSeconds { get; set; } = 0.5f;
    [Export] public Color HiddenSquareColor { get; set; } = new(0.84f, 0.3f, 0.28f, 0.4f);
    [Export] public float HiddenEdgeWidth { get; set; } = 0.08f;
    /// <summary>Hovered marker colours. Kept under the bloom threshold so the tag over the square stays sharp.</summary>
    [Export] public Color HiddenHoverFillColor { get; set; } = new(0.78f, 0.27f, 0.24f, 0.65f);
    [Export] public Color HiddenHoverEdgeColor { get; set; } = new(0.9f, 0.82f, 0.74f, 1f);
    [Export] public float HiddenLift { get; set; } = 0.006f;

    /// <summary>The side whose detection decides what the board shows.</summary>
    [Export] public int PlayerTeam { get; set; } = 1;

    private static readonly (int dx, int dy)[] Cardinals = { (1, 0), (-1, 0), (0, 1), (0, -1) };

    public AuraFieldView? Auras { get; set; }
    public BoardLightView? Lights { get; set; }
    public SpellWallView Walls { get; private set; } = null!;
    public IllusoryObjectView Illusions { get; private set; } = null!;

    private CombatSession? _session;
    private UnitTokens? _units;
    private TerrainHeightMap _height = TerrainHeightMap.Flat;
    private HighlightMeshes _squares = null!;
    private readonly List<MeshInstance3D> _squarePool = new();
    private int _squaresUsed;
    private StandardMaterial3D? _squareFill;
    private StandardMaterial3D? _squareEdge;
    private StandardMaterial3D? _hoverFill;
    private StandardMaterial3D? _hoverEdge;
    private bool _tokensDirty = true;
    private bool _illusionsDirty = true;
    private double _sinceTokens;
    private bool _drawing;

    /// <summary>Hidden-foe squares on the board. Dev spikes read it.</summary>
    public int HiddenSquareCount { get; private set; }

    /// <summary>Hidden foes whose marked square is under the pointer. Dev spikes read it.</summary>
    public int HoveredHiddenSquares { get; private set; }

    public override void _Ready()
    {
        _squares = new HighlightMeshes(HiddenEdgeWidth);
        Walls = new SpellWallView { Name = "SpellWalls" };
        Illusions = new IllusoryObjectView { Name = "IllusoryObjects" };
        AddChild(Walls);
        AddChild(Illusions);
    }

    public override void _EnterTree()
    {
        InvisibilityRules.Changed += OnCreatureChanged;
        PolymorphForms.Changed += OnCreatureChanged;
        IllusoryObjects.Changed += OnIllusionsChanged;
    }

    public override void _ExitTree()
    {
        InvisibilityRules.Changed -= OnCreatureChanged;
        PolymorphForms.Changed -= OnCreatureChanged;
        IllusoryObjects.Changed -= OnIllusionsChanged;
    }

    /// <summary>Show <paramref name="session"/>'s board. Call once per encounter, after the tokens spawn.</summary>
    public void Begin(CombatSession session, UnitTokens units, TerrainHeightMap height)
    {
        _session = session;
        _units = units;
        _height = height;
        _squares.SetHeightMap(height);
        Auras?.SetHeightMap(height);
        Lights?.SetHeightMap(height);
        Walls.SetHeightMap(height);
        Illusions.SetHeightMap(height);
        session.EventPresented += _ => _tokensDirty = true;
        _tokensDirty = _illusionsDirty = true;
    }

    /// <summary>Check every token's rule state on the next frame.</summary>
    public void MarkTokensDirty() => _tokensDirty = true;

    private void OnCreatureChanged(ICharacter _) => _tokensDirty = true;
    private void OnIllusionsChanged() => _illusionsDirty = true;

    public override void _Process(double delta)
    {
        var runtime = _session?.Runtime;
        if (runtime == null || runtime.Cancellation.IsCancellationRequested || _units == null)
        {
            if (_drawing) Clear();
            return;
        }
        _drawing = true;
        _session!.Run(() => Draw(runtime, _units, delta));
    }

    private void Draw(EncounterRuntime runtime, UnitTokens tokens, double delta)
    {
        var units = tokens.Values.Where(GodotObject.IsInstanceValid).ToList();

        var zones = _session!.SpellZones?.Registry;
        Auras?.Draw(zones != null ? SpellAuras.In(zones) : System.Array.Empty<SpellAura>(), zones?.Zones ?? System.Array.Empty<SpellZone>(), _session.Grid, TokenOf);
        Lights?.Draw(_session.Lighting, zones, TokenOf, (float)delta);
        Walls.Tick(SpellWallRegistry.Find(runtime.Spatial), delta);
        if (_illusionsDirty)
        {
            _illusionsDirty = false;
            Illusions.Draw(IllusoryObjects.All, PlayerTeam, units.Select(u => u.Character));
        }

        _sinceTokens += delta;
        if (!_tokensDirty && _sinceTokens < TokenRefreshSeconds) return;
        _tokensDirty = false;
        _sinceTokens = 0;
        RefreshTokens(units);
    }

    private UnitVisual3D? TokenOf(ICharacter c)
        => _units?.For(c) is { } unit && GodotObject.IsInstanceValid(unit) ? unit : null;

    private void RefreshTokens(List<UnitVisual3D> units)
    {
        var observers = units.Select(u => u.Character).Where(c => c.TeamId == PlayerTeam && c.Health?.IsDead != true).ToList();
        _squaresUsed = 0;
        int hoveredHidden = 0;
        foreach (var unit in units)
        {
            var c = unit.Character;
            unit.FollowShape();
            unit.RefreshSize(_height);
            unit.RefreshTeam(_height);
            unit.ShowForm(PolymorphForms.IsPolymorphed(c) && !unit.DrawsItsForm);
            if (!PF2e.Utilities.DispersalRules.IsDispersed(c)) unit.SetSeenToDisperse(false);
            var presence = unit.Swallowed ? TokenPresence.Swallowed : unit.SeenToDisperse ? TokenPresence.Hidden : PresenceOf(c, observers);
            unit.SetPresence(presence);
            unit.SetInMeld(PF2e.Utilities.MeldRules.IsMelded(c));
            // The death sweep puts out a dead creature's glow.
            if (c.Health?.IsDead != true && c.Features?.ActiveFeatures.OfType<ShedLightFeature>().FirstOrDefault() is { } light)
                unit.FollowLight(light.IsLit(c), presence is TokenPresence.Shown or TokenPresence.Translucent);
            bool hovered = presence == TokenPresence.SquareOnly && _hoverTile is { } tile
                && PF2e.Utilities.CreatureSizeHelper.GetOccupiedTiles(c.GridPosition, c.TileWidth).Contains(tile);
            unit.SetHiddenHover(hovered);
            if (hovered) hoveredHidden++;
            if (presence == TokenPresence.SquareOnly) MarkSquares(c, hovered);
        }
        Auras?.Scan(units);
        HoveredHiddenSquares = hoveredHidden;
        HiddenSquareCount = _squaresUsed;
        for (int i = _squaresUsed; i < _squarePool.Count; i++) _squarePool[i].Visible = false;
    }

    private TokenPresence PresenceOf(ICharacter c, List<ICharacter> observers)
    {
        if (c.Health?.IsDead == true) return TokenPresence.Shown;
        if (c.TeamId == PlayerTeam)
            return InvisibilityRules.IsInvisible(c) ? TokenPresence.Translucent : TokenPresence.Shown;
        // With the whole side down (a wipe) no one is left to perceive, so every token shows.
        if (observers.Count == 0) return TokenPresence.Shown;
        return InvisibilityRules.TeamView(PlayerTeam, c, observers) switch
        {
            DetectionState.Hidden => TokenPresence.SquareOnly,
            DetectionState.Undetected or DetectionState.Unnoticed => TokenPresence.Hidden,
            _ => PF2e.Utilities.MeldRules.IsMelded(c) ? TokenPresence.Swallowed : TokenPresence.Shown,
        };
    }

    /// <summary>Fill and outline the squares a hidden foe occupies. Under the pointer the fill and the
    /// outline brighten, so the square reads as the hovered target.</summary>
    private void MarkSquares(ICharacter c, bool hovered)
    {
        _squareFill ??= OverHighlights(HiddenSquareColor);
        _squareEdge ??= OverHighlights(HiddenSquareColor with { A = 0.9f });
        _hoverFill ??= OverHighlights(HiddenHoverFillColor);
        _hoverEdge ??= OverHighlights(HiddenHoverEdgeColor);
        var tiles = PF2e.Utilities.CreatureSizeHelper.GetOccupiedTiles(c.GridPosition, c.TileWidth).ToHashSet();
        foreach (var tile in tiles)
        {
            Place(tile, MarkerShape.Fill, hovered ? _hoverFill : _squareFill, HiddenLift);
            foreach (var (dx, dy) in Cardinals)
                if (!tiles.Contains(new PF2eVec(tile.x + dx, tile.y + dy)))
                    Place(tile, HighlightMeshes.EdgeToward(dx, dy), hovered ? _hoverEdge : _squareEdge, HiddenLift + 0.003f);
        }
    }

    /// <summary>A marker material drawn after the targeting highlights on the same square, so a Strike
    /// target's fill cannot cover it.</summary>
    private static StandardMaterial3D OverHighlights(Color color)
    {
        var material = HighlightMeshes.FlatMaterial(color);
        material.RenderPriority = 1;
        return material;
    }

    private PF2eVec? _hoverTile;

    /// <summary>The tile under the pointer. A hidden foe's square under it brightens on the next frame.</summary>
    public void SetHoverTile(PF2eVec? tile)
    {
        if (_hoverTile == tile) return;
        _hoverTile = tile;
        _tokensDirty = true;
    }

    private void Place(PF2eVec tile, MarkerShape shape, Material material, float lift)
    {
        MeshInstance3D mi;
        if (_squaresUsed < _squarePool.Count) mi = _squarePool[_squaresUsed];
        else { mi = HighlightMeshes.NewMarker(); _squarePool.Add(mi); AddChild(mi); }
        _squaresUsed++;
        mi.MaterialOverride = material;
        _squares.Place(mi, tile, shape, lift);
        mi.Visible = true;
    }

    private void Clear()
    {
        _drawing = false;
        Auras?.Scan(System.Array.Empty<UnitVisual3D>());
        Auras?.Draw(System.Array.Empty<SpellAura>(), System.Array.Empty<SpellZone>(), null, _ => null);
        Lights?.Draw(null, null, _ => null, 1f);
        Walls.Tick(null);
        Illusions.Draw(System.Array.Empty<IllusoryObject>(), PlayerTeam, System.Array.Empty<ICharacter>());
        foreach (var mi in _squarePool) mi.Visible = false;
        HiddenSquareCount = 0;
        _session = null;
        _units = null;
    }
}
