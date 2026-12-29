using System;
using Ungilded.Terrain;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Translates mouse input into grid coordinates for the 2.5D board. Every physics tick it casts the
/// cursor into the world and reports hover; left-click resolves its own position, and both a
/// stationary right-click and Esc (ui_cancel) cancel targeting. Pure input translation — no rules.
/// Middle-drag / wheel are left untouched so the <see cref="OrbitCameraRig"/> can consume them.
/// Right-drag also orbits (handled by the rig), so cancel only fires when the right button is
/// RELEASED after traveling less than <see cref="DragThresholdPixels"/> — a click, not a drag.
///
/// Picking intersects the visible billboard pixels and the terrain as the wall cutaway draws it this
/// frame: a wall that is cut down lets the ray through to what shows behind it. Transparent sprite padding
/// does not steal a neighboring target. Mouse presses retain their own screen coordinates and are
/// resolved at the next physics step, even if no motion event preceded the press.
/// </summary>
public partial class GridInput3D : Node3D
{
    /// <summary>A tile was left-clicked.</summary>
    public event Action<PF2eVec>? TileClicked;

    /// <summary>The hovered tile changed, or its wall was cut or stood up under a still pointer. Null means the
    /// cursor left the board.</summary>
    public event Action<PF2eVec?>? TileHovered;

    /// <summary>The pointer moved onto another square or another creature's sprite; the creature is null over the ground.
    /// Raised before the tile hover and before a click.</summary>
    public event Action<PF2eVec?, PF2e.Core.ICharacter?>? CreaturePointed;

    /// <summary>The key that chooses the other creature of a shared square.</summary>
    public event Action? SwitchCreatureRequested;

    /// <summary>The grid intersection nearest the cursor's ground point changed (a burst's aim point). Raised
    /// before the tile hover and before a click. Null means the cursor left the board.</summary>
    public event Action<PF2eVec?>? CornerHovered;

    /// <summary>The cursor's ground point changed, in grid units (x along X, y along Z; square (x, y) spans x..x+1).
    /// A line or cone aims at it. Raised before the tile hover and before a click. Null off the board.</summary>
    public event Action<Vector2?>? PointHovered;

    /// <summary>Esc, or a stationary right-click, asked to cancel targeting.</summary>
    public event Action? Cancelled;

    /// <summary>Whether Esc has something to cancel. Null treats every Esc as a cancel.</summary>
    public Func<bool>? HasCancellable { get; set; }

    /// <summary>The focus hotkey asked to re-centre the camera on the active unit.</summary>
    public event Action? FocusRequested;

    /// <summary>Raised by the key that shows the whole board from above.</summary>
    public event Action? OverviewRequested;

    /// <summary>The layer hotkeys asked to raise (+1) or lower (-1) the move layer.</summary>
    public event Action<int>? LayerStepRequested;

    /// <summary>The rig owns the click-vs-drag gesture threshold; CombatScene pushes the rig's
    /// live value in at Setup so the two stay in agreement.</summary>
    [Export] public float DragThresholdPixels { get; set; } = OrbitCameraRig.DefaultDragThresholdPixels;

    /// <summary>Physics layer the terrain collider sits on. Must match the terrain view's
    /// <see cref="MapView3D.CollisionLayer"/> — both default to layer 1 ("Terrain").</summary>
    [Export] public uint TerrainCollisionMask { get; set; } = 1;

    /// <summary>Physics layer the unit click columns sit on. Must match the token scene's
    /// PickArea — both default to layer 2 ("Units").</summary>
    [Export] public uint UnitCollisionMask { get; set; } = 2;

    /// <summary>How far a picking ray travels. Well past the far side of any board at max zoom.</summary>
    private const float RayLength = 1000f;

    /// <summary>
    /// Distance to advance a terrain hit point ALONG the ray before flooring it to a tile. A ray that
    /// lands exactly on a cliff face sits on the boundary plane between two tile columns; nudging it
    /// forward by a hair resolves it into the column that was actually struck rather than the one in
    /// front of it.
    /// </summary>
    private const float HitNudge = 0.001f;

    /// <summary>Most blocks of cut masonry one ray looks past. More than any board's walls line up.</summary>
    private const int MaxMasonryPasses = 32;

    private Camera3D _camera = null!;
    private int _gridWidth;
    private int _gridHeight;

    private TerrainCutaway? _cutaway;

    private PF2eVec? _lastHover;
    private bool _lastCut;
    private PF2e.Core.ICharacter? _lastCreature;
    private PF2eVec? _lastCorner;
    private Vector2? _lastPoint;
    private Vector2 _rightPressPos;

    private bool _terrain;
    private Vector2 _pointer;
    private readonly System.Collections.Generic.Queue<Vector2> _clicks = new();

    /// <summary>Idle until an encounter wires this node up: no camera means every per-tick cast
    /// would be a null check and nothing else.</summary>
    public override void _Ready()
    {
        SetPhysicsProcess(false);
        WatchDevice();
    }

    public void Setup(Camera3D camera, int gridWidth, int gridHeight, TerrainHeightMap heightMap, TerrainCutaway? cutaway)
    {
        _camera = camera;
        _gridWidth = gridWidth;
        _gridHeight = gridHeight;
        _terrain = heightMap.HasTerrain;
        _heights = heightMap;
        Looking = false;
        _cutaway = cutaway;
        _clicks.Clear();
        _lastHover = null;
        _lastCut = false;
        _lastCreature = null;
        _lastCorner = null;
        _lastPoint = null;
        _pointer = GetViewport().GetMousePosition();
        SetPhysicsProcess(true);
    }

    /// <summary>Cache the pointer. Runs ahead of the GUI, so motion over a HUD panel counts too.</summary>
    public override void _Input(InputEvent @event)
    {
        if (@event is InputEventMouseMotion motion) _pointer = motion.Position;
        else PadInput(@event);
    }

    public override void _PhysicsProcess(double delta)
    {
        if (Devices.InputDevice.PadActive)
        {
            _clicks.Clear();
            PadTick(delta);
            return;
        }
        _aiming = null;
        _fromMouse = true;
        PF2eVec? cell = PickTile(_pointer, out var ground, out var creature);
        ReportGround(ground);
        ReportHover(cell, creature);
        while (_clicks.TryDequeue(out var click))
        {
            var clicked = PickTile(click, out var clickGround, out var clickCreature);
            ReportGround(clickGround);
            CreaturePointed?.Invoke(clicked, clickCreature);
            if (clicked.HasValue) TileClicked?.Invoke(clicked.Value);
        }
    }

    private void ReportHover(PF2eVec? cell, PF2e.Core.ICharacter? creature)
    {
        bool cut = cell is { } at && _cutaway?.CutTopY(at.x, at.y) != null;
        if (Equals(cell, _lastHover) && cut == _lastCut && ReferenceEquals(creature, _lastCreature)) return;
        _lastHover = cell;
        _lastCut = cut;
        _lastCreature = creature;
        CreaturePointed?.Invoke(cell, creature);
        TileHovered?.Invoke(cell);
    }

    /// <summary>Raise <see cref="PointHovered"/> and <see cref="CornerHovered"/> for a new ground point.</summary>
    private void ReportGround(Vector2? ground)
    {
        if (!Equals(ground, _lastPoint))
        {
            _lastPoint = ground;
            PointHovered?.Invoke(ground);
        }
        PF2eVec? corner = ground is { } g ? OnCornerBoard(new PF2eVec(Mathf.RoundToInt(g.X), Mathf.RoundToInt(g.Y))) : null;
        if (!Equals(corner, _lastCorner))
        {
            _lastCorner = corner;
            CornerHovered?.Invoke(corner);
        }
    }

    public override void _UnhandledInput(InputEvent @event)
    {
        if (_camera == null) return;

        // Esc (ui_cancel) cancels targeting, mirroring the stationary right-click cancel below.
        if (@event.IsActionPressed(Ungilded.UI.InputNames.UiCancel))
        {
            // Esc with nothing to cancel falls through to the pause menu.
            if (HasCancellable?.Invoke() == false) return;
            Cancelled?.Invoke();
            GetViewport().SetInputAsHandled();
            return;
        }

        if (@event.IsActionPressed(Ungilded.UI.InputNames.Focus))
        {
            FocusRequested?.Invoke();
            GetViewport().SetInputAsHandled();
            return;
        }

        if (@event.IsActionPressed(Ungilded.UI.InputNames.Overview))
        {
            OverviewRequested?.Invoke();
            GetViewport().SetInputAsHandled();
            return;
        }

        // The cursor takes the controller's own buttons for these before this runs.
        if (@event is InputEventJoypadButton)
        {
            if (BeginLook(@event)) GetViewport().SetInputAsHandled();
            return;
        }

        if (@event.IsActionPressed(Ungilded.UI.InputNames.SwitchCreature))
        {
            SwitchCreatureRequested?.Invoke();
            GetViewport().SetInputAsHandled();
            return;
        }

        int layerStep = @event.IsActionPressed(Ungilded.UI.InputNames.LayerUp) ? 1
            : @event.IsActionPressed(Ungilded.UI.InputNames.LayerDown) ? -1 : 0;
        if (layerStep != 0)
        {
            LayerStepRequested?.Invoke(layerStep);
            GetViewport().SetInputAsHandled();
            return;
        }

        if (@event is not InputEventMouseButton mb) return;

        if (mb.Pressed && mb.ButtonIndex == MouseButton.Left)
        {
            // Resolve the actual button position at the next safe physics step.
            _pointer = mb.Position;
            _clicks.Enqueue(mb.Position);
        }
        else if (mb.ButtonIndex == MouseButton.Right)
        {
            // Right-drag orbits the camera (OrbitCameraRig); only a stationary right CLICK cancels.
            if (mb.Pressed)
                _rightPressPos = mb.Position;
            else if (mb.Position.DistanceTo(_rightPressPos) <= DragThresholdPixels)
                Cancelled?.Invoke();
        }
    }

    /// <summary>
    /// The tile under a screen point: the nearest opaque unit pixel, else the
    /// terrain tile struck, else (flat board only) the floor-plane tile. Null when the ray misses the
    /// board or lands off it. <paramref name="ground"/> is the ground point the ray strikes, ignoring units, in grid
    /// units (x along X, y along Z), or null off the board. Must only be called from the physics step.
    /// </summary>
    private PF2eVec? PickTile(Vector2 screen, out Vector2? ground, out PF2e.Core.ICharacter? creature)
    {
        ground = null;
        creature = null;
        var world = GetWorld3D();
        if (world == null) return null;

        Vector3 origin = _camera.ProjectRayOrigin(screen);
        Vector3 dir = _camera.ProjectRayNormal(screen);

        var hit = CastTerrain(world.DirectSpaceState, origin, dir);
        float terrainDistance = hit is { } struck ? origin.DistanceTo(struck.Point) : RayLength;
        if (hit is { Unit: null } surface)
            ground = OnGroundBoard(surface.Point + dir * HitNudge);
        else if (!_terrain && GridSpace.TryRayToFloor(_camera, screen, out var floor))
            ground = OnGroundBoard(floor);
        float distance = RayLength;
        UnitPickArea? picked = null;
        foreach (var node in GetTree().GetNodesInGroup(UnitPickArea.PickGroup))
        {
            if (node is not UnitPickArea candidate || candidate.GetWorld3D() != world
                || (candidate.CollisionLayer & UnitCollisionMask) == 0) continue;
            if (!candidate.HitSprite(_camera, origin, dir, out float depth)) continue;
            if (!candidate.PickThroughTerrain && depth >= terrainDistance) continue;
            depth = candidate.PickDepth(origin, dir, depth);
            if (depth >= distance) continue;
            distance = depth;
            picked = candidate;
        }
        creature = picked?.Creature;
        if (picked != null) return OnBoard(picked.Tile);
        if (hit is { } found)
            return OnBoard(found.Unit?.Tile ?? GridSpace.WorldToGrid(found.Point + dir * HitNudge));

        if (!_terrain && GridSpace.TryRayToTile(_camera, screen, _gridWidth, _gridHeight, out var tile))
            return tile;
        return null;
    }

    /// <summary>The nearest terrain drawn along a ray, or null on a miss. The cutaway answers for the masonry it can
    /// lower, and the collider for everything else.</summary>
    private (Vector3 Point, UnitPickArea? Unit)? CastTerrain(PhysicsDirectSpaceState3D space, Vector3 origin, Vector3 dir)
    {
        float? masonry = _cutaway?.MasonryDistance(origin, dir);
        float reach = masonry ?? RayLength, start = 0f;
        for (int pass = 0; pass < MaxMasonryPasses && start < reach; pass++)
        {
            var query = PhysicsRayQueryParameters3D.Create(origin + dir * start, origin + dir * reach);
            query.CollisionMask = TerrainCollisionMask;
            query.CollideWithAreas = true;
            var hit = space.IntersectRay(query);
            // An empty dictionary is the miss result; indexing it would throw.
            if (hit.Count == 0) break;
            var point = (Vector3)hit["position"];
            if (hit["collider"].AsGodotObject() is UnitPickArea unit) return (point, unit);
            if (_cutaway?.MasonryExit(point + dir * HitNudge, dir) is not { } exit) return (point, null);
            start = origin.DistanceTo(point) + HitNudge + exit;
        }
        return masonry is { } distance ? (origin + dir * distance, null) : null;
    }

    private PF2eVec? OnBoard(PF2eVec cell)
        => cell.x < 0 || cell.y < 0 || cell.x >= _gridWidth || cell.y >= _gridHeight ? null : cell;

    private Vector2? OnGroundBoard(Vector3 world)
        => world.X < 0 || world.Z < 0 || world.X > _gridWidth || world.Z > _gridHeight ? null : new Vector2(world.X, world.Z);

    private PF2eVec? OnCornerBoard(PF2eVec corner)
        => corner.x < 0 || corner.y < 0 || corner.x > _gridWidth || corner.y > _gridHeight ? null : corner;
}
