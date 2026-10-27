using System.Collections.Generic;
using Godot;
using PF2e.Core;
using Ungilded.Terrain;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>
/// Items lying on the board: a released weapon, a dropped shield or another released item
/// (<see cref="EncounterWeapons"/>). Each shows its equipment icon on its square. A lodged weapon rides its
/// creature and is not drawn. It polls the watched encounter and redraws only when the items or their
/// squares change. Pooled sprites, no rules.
/// </summary>
public partial class GroundItems3D : Node3D
{
    [Export] public ItemIconCatalog? Icons { get; set; }
    [Export] public float PixelSize { get; set; } = 0.016f;
    /// <summary>Height of the icon's centre above the square's surface.</summary>
    [Export] public float Lift { get; set; } = 0.22f;

    private readonly List<Sprite3D> _pool = new();
    private readonly List<(object Item, PF2e.Vector2Int Square)> _drawn = new();
    private readonly List<(object Item, PF2e.Vector2Int Square)> _now = new();
    private EncounterRuntime? _runtime;
    private TerrainHeightMap? _heights;

    /// <summary>How many items show. Dev spikes read it.</summary>
    public int ItemCount => _drawn.Count;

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
        if (Same()) return;
        Redraw();
    }

    private void Collect()
    {
        _now.Clear();
        if (_runtime == null || _heights == null) return;
        foreach (var ground in _runtime.Weapons.Released)
            if (ground.LodgedIn == null && ground.Item != null) _now.Add((ground.Item, ground.Position));
    }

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
        var released = _runtime?.Weapons.Released;
        int used = 0;
        if (released != null && _heights != null)
            foreach (var ground in released)
            {
                if (ground.LodgedIn != null || ground.Item == null) continue;
                var sprite = Rent(used++);
                sprite.Texture = Icons?.For(ground.Item.ItemId ?? "");
                sprite.Position = GridSpace.GridToWorld(ground.Position, _heights) + new Vector3(0f, Lift, 0f);
                sprite.Visible = true;
            }
        for (int i = used; i < _pool.Count; i++) _pool[i].Visible = false;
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
