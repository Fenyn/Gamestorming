using System.Collections.Generic;
using Godot;
using PF2e.Core;
using Ungilded.Terrain;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>
/// Items lying on the board: a released weapon, a dropped shield or another released item
/// (<see cref="EncounterWeapons"/>), and what a creature let go of as it fell unconscious, on the
/// square it fell on (<see cref="PF2e.Conditions.EncounterDroppedItems.Lying"/>). Each shows its
/// equipment icon on its square. A lodged weapon rides its creature and is not drawn. On a square a
/// creature stands on, the items are drawn at <see cref="OccupiedScale"/> and sit beside its feet, the
/// first <see cref="SideMetres"/> to the right and the next to the left, so neither hides the other. It polls the
/// watched encounter and redraws only when the items or their squares change. Pooled sprites, no rules.
/// </summary>
public partial class GroundItems3D : Node3D
{
    [Export] public ItemIconCatalog? Icons { get; set; }
    [Export] public float PixelSize { get; set; } = 0.024f;
    /// <summary>Height of the icon's centre above the square's surface.</summary>
    [Export] public float Lift { get; set; } = 0.22f;
    /// <summary>Metres toward the camera that items on an occupied square sit from its centre.</summary>
    [Export] public float FrontMetres { get; set; } = 0.15f;
    /// <summary>Metres from the creature's feet to the first item on each side, across the camera's view.</summary>
    [Export] public float SideMetres { get; set; } = 0.5f;
    /// <summary>Metres between two items on the same side of one occupied square.</summary>
    [Export] public float SpreadMetres { get; set; } = 0.25f;
    /// <summary>Share of its size that an icon keeps on an occupied square.</summary>
    [Export] public float OccupiedScale { get; set; } = 0.5f;

    /// <summary>True for a square a creature stands on. Null treats every square as clear.</summary>
    public System.Func<PF2e.Vector2Int, bool>? Occupied { get; set; }

    /// <summary>True when the owner lies on the square and its downed picture shows the item. The icon is
    /// hidden then, so it does not cover the hero.</summary>
    public System.Func<ICharacter, PF2e.Vector2Int, bool>? InPicture { get; set; }

    private readonly HashSet<object> _pictured = new();
    private readonly List<Sprite3D> _pool = new();
    private readonly List<(object Item, PF2e.Vector2Int Square)> _drawn = new();
    private readonly List<(object Item, PF2e.Vector2Int Square)> _now = new();
    private readonly List<Vector3> _offsets = new();
    private EncounterRuntime? _runtime;
    private TerrainHeightMap? _heights;

    /// <summary>How many items lie on the board. Dev spikes read it.</summary>
    public int ItemCount => _drawn.Count;

    /// <summary>Dev use: each drawn item's offset from its square's centre, in drawn order.</summary>
    public IReadOnlyList<Vector3> Offsets => _offsets;

    /// <summary>Draw the items of <paramref name="runtime"/> on <paramref name="heights"/>. Null stops drawing.</summary>
    public void Watch(EncounterRuntime? runtime, TerrainHeightMap? heights)
    {
        _runtime = runtime;
        _heights = heights;
        _drawn.Clear();
        Redraw();
    }

    public override void _Process(double delta)
    {
        Collect();
        if (!Same()) Redraw();
        Place();
    }

    /// <summary>Put each drawn item on its square; on an occupied square, in front of the creature
    /// as the camera sees it now, side by side.</summary>
    private void Place()
    {
        _offsets.Clear();
        if (_heights == null) return;
        var camera = GetViewport()?.GetCamera3D();
        for (int i = 0; i < _drawn.Count; i++)
        {
            var square = _drawn[i].Square;
            var centre = GridSpace.GridToWorld(square, _heights) + new Vector3(0f, Lift, 0f);
            var offset = Vector3.Zero;
            float size = 1f;
            if (camera != null && Occupied?.Invoke(square) == true)
            {
                var toward = camera.GlobalPosition - (GlobalTransform * centre);
                toward.Y = 0f;
                toward = toward.LengthSquared() > 0.0001f ? toward.Normalized() : Vector3.Back;
                var across = new Vector3(-toward.Z, 0f, toward.X);
                int index = 0;
                for (int j = 0; j < i; j++)
                    if (_drawn[j].Square == square) index++;
                float side = (index % 2 == 0 ? 1f : -1f) * (SideMetres + index / 2 * SpreadMetres);
                size = OccupiedScale;
                offset = toward * FrontMetres + across * side + Vector3.Down * (Lift * (1f - size));
            }
            _offsets.Add(offset);
            if (i >= _pool.Count) continue;
            _pool[i].Position = centre + offset;
            _pool[i].PixelSize = PixelSize * size;
            _pool[i].Visible = !_pictured.Contains(_drawn[i].Item);
        }
    }

    private void Collect()
    {
        _now.Clear();
        _pictured.Clear();
        if (_runtime == null || _heights == null) return;
        foreach (var ground in _runtime.Weapons.Released)
            if (ground.LodgedIn == null && ground.Item != null) _now.Add((ground.Item, ground.Position));
        foreach (var (owner, item, square) in _runtime.DroppedItems.Lying())
        {
            _now.Add((item, square));
            if (InPicture?.Invoke(owner, square) == true) _pictured.Add(item);
        }
    }

    /// <summary>Dev use: how many icons are on screen.</summary>
    public int IconCount { get { int n = 0; foreach (var sprite in _pool) if (sprite.Visible) n++; return n; } }

    /// <summary>Dev use: the squares items lie on now.</summary>
    public IReadOnlyList<(object Item, PF2e.Vector2Int Square)> Drawn => _drawn;

    private bool Same()
    {
        if (_now.Count != _drawn.Count) return false;
        for (int i = 0; i < _now.Count; i++)
            if (!ReferenceEquals(_now[i].Item, _drawn[i].Item) || _now[i].Square != _drawn[i].Square) return false;
        return true;
    }

    private void Redraw()
    {
        Collect();
        _drawn.Clear();
        _drawn.AddRange(_now);
        int used = 0;
        if (_heights != null)
            foreach (var (item, _) in _drawn)
            {
                var sprite = Rent(used++);
                sprite.Texture = Icons?.For((item as PF2e.Equipment.ItemInstance)?.ItemId ?? "");
                sprite.Visible = true;
            }
        for (int i = used; i < _pool.Count; i++) _pool[i].Visible = false;
        Place();
    }

    private Sprite3D Rent(int index)
    {
        if (index < _pool.Count) return _pool[index];
        var sprite = new Sprite3D { PixelSize = PixelSize, Billboard = BaseMaterial3D.BillboardModeEnum.Enabled };
        PixelSprite.Configure(sprite);
        AddChild(sprite);
        _pool.Add(sprite);
        return sprite;
    }
}
