using Ungilded.Terrain;
using Godot;

namespace Ungilded.Props;

/// <summary>
/// One tree, standing on its own origin, ready to drop into any scene. With <see cref="SceneryCatalog.On"/> it is one of
/// <see cref="Models"/>; otherwise, or when its kind has none, it is a Y-billboarded pixel sprite. Each tree KIND is a scene (scenes/props/tree_*.tscn) carrying this script plus that
/// kind's texture pool; which variant a given instance shows is hashed from its world position, so
/// a hand-placed tree keeps its look between runs and a procedural scatter needs no extra state.
/// Set <see cref="Variant"/> in the inspector to pin a specific texture instead.
///
/// The node's origin is the trunk's foot: place it on the ground and the tree stands on it. All
/// pixel-art draw rules come from <see cref="PixelSprite"/>, the same as unit tokens and tile decor.
/// </summary>
[Tool]
public partial class TreeProp : Node3D
{
    /// <summary>This kind's texture pool, wired in the scene file.</summary>
    [Export] public Texture2D[] Variants { get; set; } = System.Array.Empty<Texture2D>();

    /// <summary>This kind's 3D models, drawn with assets/shaders/scenery.gdshader. Any tall scenery the camera must see
    /// through belongs here, not only trees.</summary>
    [Export] public Godot.Collections.Array<Mesh> Models { get; set; } = new();
    [Export] public Material? ModelMaterial { get; set; }

    /// <summary>Models with fewer triangles for the trees well outside the board, one for each of <see cref="Models"/> in the
    /// same order. Empty: every tree uses <see cref="Models"/>.</summary>
    [Export] public Godot.Collections.Array<Mesh> FarModels { get; set; } = new();

    /// <summary>Index into <see cref="Variants"/>, or -1 to hash one from the world position.</summary>
    [Export] public int Variant { get; set; } = -1;

    /// <summary>Source-art pixels per world tile. The Winlu sheets draw 48 px to a tile, so the
    /// default keeps a tree the size its pixel art implies; a scene may lower it to grow a landmark
    /// (the giant uses 64 to stay imposing without towering absurdly).</summary>
    [Export] public float PixelsPerTile { get; set; } = 48f;

    /// <summary>How far the sprite sinks into the ground, so baked root pixels nestle into the
    /// surface instead of hovering (same idea as the decor scatter's sink).</summary>
    [Export] public float Sink { get; set; } = 0.05f;
    [Export] public bool ReceiveLighting { get; set; }
    [Export] public Color Tint { get; set; } = Colors.White;

    /// <summary>Mirror half of the instances (hashed from position) so a repeated variant reads as
    /// two different trees. Off for art with readable asymmetry a designer wants kept.</summary>
    [Export] public bool HashedFlip { get; set; } = true;

    /// <summary>The partial-fade shader (assets/shaders/tree_occluder.gdshader), wired in the
    /// scene. Applied as a material override only WHILE the tree occludes the battlefield, so the
    /// rest of the forest stays on the stock opaque billboard material and never enters the
    /// transparent pipeline. Null disables fading entirely.</summary>
    [Export] public Shader? OccluderShader { get; set; }

    /// <summary>Alpha of the ghosted canopy for this kind of tree; 0 leaves the shader's own. Pale trees need less, because
    /// their layers add up to white.</summary>
    [Export] public float KindGhostAlpha { get; set; }

    /// <summary>Brightness multiplier over <c>Tint</c>, set before the tree enters the tree. Halo
    /// trees darken with distance from the board so the fight reads as the lit stage.</summary>
    public float Shade { get; set; } = 1f;

    private Sprite3D _sprite = null!;
    private ShaderMaterial? _occluderMaterial;
    private Aabb _battlefield;
    private MeshInstance3D? _model;

    /// <summary>How much a model's size varies from tree to tree, each way.</summary>
    private const float ModelSizeSpread = 0.08f;

    /// <summary>A tree darker than this stands two squares or more outside the board and takes its far model.</summary>
    private const float FarShade = 0.75f;

    /// <summary>The most dots left of a model that covers the fight. Its layers of leaves add up, so it needs fewer than a sprite.</summary>
    [Export] public float ModelGhostShare { get; set; } = 0.06f;

    /// <summary>A model that covers the fight thins out whole, trunk and all, not only where it covers it. For a thin tree,
    /// whose bare trunk would stay behind.</summary>
    [Export] public bool GhostWhole { get; set; }

    /// <summary>The end of a great bough, from the foot. The clean cut keeps the bough and the trunk under it whole. Zero for none.</summary>
    [Export] public Vector3 Bough { get; set; }

    /// <summary>How much of its own colour a model keeps on the side away from every light.</summary>
    [Export] public float ModelFill { get; set; } = 0.4f;

    /// <summary>World height of the chosen sprite, for occlusion tests. Set in <see cref="_Ready"/>.</summary>
    public float Height { get; private set; }

    public override void _Ready()
    {
        var sprite = _sprite = GetNode<Sprite3D>("%Sprite");
        // The editor would save the rolled sprite settings into the scene.
        if (EditorAuthoring.IsAuthored(this)) return;
        if (Variants.Length == 0)
        {
            GD.PushError($"[TreeProp] {Name} has no variant textures; nothing to show.");
            return;
        }

        // Position-derived rolls: stable for a placed tree, free for a scatter. World position is
        // quantised to centimetres so a float wobble cannot flip the hash.
        var p = GlobalPosition;
        int hx = Mathf.RoundToInt(p.X * 100f);
        int hz = Mathf.RoundToInt(p.Z * 100f);

        if (SceneryCatalog.On && Models.Count > 0)
        {
            StandModel(MapHash.Hash01(hx, hz, 0x7E3A), MapHash.Hash01(hx, hz, 0x51C7), MapHash.Hash01(hz, hx, 0x51C7));
            return;
        }

        int index = Variant >= 0 && Variant < Variants.Length
            ? Variant
            : (int)(MapHash.Hash01(hx, hz, 0x7E3A) * Variants.Length) % Variants.Length;
        var tex = Variants[index];

        sprite.Texture = tex;
        sprite.PixelSize = 1f / PixelsPerTile;
        sprite.Billboard = BaseMaterial3D.BillboardModeEnum.FixedY;
        sprite.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
        sprite.FlipH = HashedFlip && MapHash.Hash01(hx, hz, 0x51C7) < 0.5f;
        PixelSprite.Configure(sprite);
        sprite.Shaded = ReceiveLighting;
        sprite.Modulate = LitTint;

        float worldHeight = tex.GetHeight() / PixelsPerTile;
        sprite.Position = new Vector3(0f, worldHeight * 0.5f - Sink, 0f);
        Height = worldHeight;
    }

    private void StandModel(float pick, float turn, float size)
    {
        int index = (int)(pick * Models.Count) % Models.Count;
        var mesh = Shade < FarShade && FarModels.Count == Models.Count ? FarModels[index] : Models[index];
        float scale = 1f + (size * 2f - 1f) * ModelSizeSpread;
        _model = new MeshInstance3D
        {
            Mesh = mesh, MaterialOverride = _cutSkin ?? ModelMaterial,
            Basis = new Basis(Vector3.Up, turn * Mathf.Tau).Scaled(Vector3.One * scale),
        };
        _sprite.Visible = false;
        AddChild(_model);
        Height = mesh.GetAabb().End.Y * scale;
        // The scatter sets these before the tree enters the scene.
        SetBattlefield(_battlefield);
        SetLight(_light);
        _model.SetInstanceShaderParameter("fill", ModelFill);
        Dress();
    }

    // ─────────────────────────── occluder fading ───────────────────────────

    /// <summary>The battlefield box (world space) the partial-fade shader protects. Set once per
    /// build by the scatter; a hand-dropped tree that never gets one simply never fades.</summary>
    public void SetBattlefield(Aabb box)
    {
        _battlefield = box;
        _model?.SetInstanceShaderParameter("box_min", box.Position);
        _model?.SetInstanceShaderParameter("box_size", box.Size);
        if (_occluderMaterial == null) return;
        _occluderMaterial.SetShaderParameter("battlefield_min", box.Position);
        _occluderMaterial.SetShaderParameter("battlefield_size", box.Size);
    }

    /// <summary>Tell the tree it stands between the camera and the battlefield (or no longer does).
    /// While occluding, the partial-fade shader takes over and ghosts ONLY the pixels whose
    /// sightline continues into the battlefield; the rest of the tree stays solid. Off the hook, the
    /// sprite returns to its stock opaque billboard material.</summary>
    public void SetOccluding(bool occluding)
    {
        _occluding = occluding;
        Dress();
    }

    private Material? _cutSkin;

    /// <summary>True for a model whose shader cuts it off the ground it covers, so it needs no ghost.</summary>
    public bool Cuts => _cutSkin != null && _model != null;

    /// <summary>Wear a copy of <see cref="ModelMaterial"/> with the clean cut (<see cref="TreeCut"/>), or the plain one again with null.</summary>
    public void CutWith(Material? skin)
    {
        _cutSkin = skin;
        if (_model == null) return;
        _model.MaterialOverride = skin ?? ModelMaterial;
        Dress();
    }

    private bool _occluding;
    private float _shown = 1f;

    /// <summary>The share last set by <see cref="SetShown"/>.</summary>
    public float Shown => _shown;

    /// <summary>Share of the tree that is drawn, for one that fades out of the camera's way whole: 0 hides it.</summary>
    public void SetShown(float share)
    {
        _shown = share;
        if (_model != null)
        {
            // Its shadow stays on the ground, or the light would change as the camera passes.
            _model.CastShadow = share > 0f ? GeometryInstance3D.ShadowCastingSetting.On : GeometryInstance3D.ShadowCastingSetting.ShadowsOnly;
            Dress();
            return;
        }
        Visible = share > 0f;
        Dress();
        _occluderMaterial?.SetShaderParameter("shown", share);
    }

    private void Dress()
    {
        if (_model != null)
        {
            float ghost = _occluding && !Cuts ? Mathf.Min(GhostAlpha ?? 1f, ModelGhostShare) : 1f;
            _model.SetInstanceShaderParameter("ghost", GhostWhole ? 1f : ghost);
            _model.SetInstanceShaderParameter("shown", GhostWhole ? ghost * _shown : _shown);
            return;
        }
        if (!_occluding && _shown >= 1f)
        {
            _sprite.MaterialOverride = null;
            return;
        }
        if (OccluderShader == null || _sprite.Texture == null) return;

        if (_occluderMaterial == null)
        {
            _occluderMaterial = new ShaderMaterial { Shader = OccluderShader };
            _occluderMaterial.SetShaderParameter("sprite_tex", _sprite.Texture);
            _occluderMaterial.SetShaderParameter("tint", _sprite.Modulate);
            if ((GhostAlpha ?? (KindGhostAlpha > 0f ? KindGhostAlpha : null)) is { } alpha) _occluderMaterial.SetShaderParameter("fade_alpha", alpha);
            SetBattlefield(_battlefield);
        }
        _sprite.MaterialOverride = _occluderMaterial;
    }

    /// <summary>Alpha of the ghosted canopy, where a scene wants other than the shader's own. The
    /// crawl's rooms are seen whole, so their foreground trees thin out further than a fight's.</summary>
    public float? GhostAlpha { get; set; }

    private float _light = 1f;

    /// <summary>Fog-of-war brightness on top of <see cref="Shade"/>, for the crawl's room tiers.</summary>
    public void SetLight(float light)
    {
        _light = light;
        _model?.SetInstanceShaderParameter("room_light", light * Shade);
        if (_sprite == null) return;
        _sprite.Modulate = LitTint;
        _occluderMaterial?.SetShaderParameter("tint", LitTint);
    }

    private Color LitTint => new(Tint.R * Shade * _light, Tint.G * Shade * _light, Tint.B * Shade * _light, Tint.A);
}
