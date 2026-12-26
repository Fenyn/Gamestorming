using Godot;
using Ungilded.Terrain;

namespace Ungilded.Props;

/// <summary>
/// Floor sprites: flat decals laid on the floor and standing sprites turned to the camera. They draw
/// lit (the torches light them) under the same pixel rules as the tile decor.
/// <see cref="SewerDressing"/> decides where they go.
/// </summary>
public static class FloorClutter
{
    /// <summary>Flat decals hover this far over the floor, against z-fighting.</summary>
    private const float FlatLift = 0.015f;

    /// <summary>Standing sprites sink this far so their base pixels meet the floor.</summary>
    private const float BillboardSink = 0.03f;

    /// <summary>A flat decal on the floor, turned in quarter steps so its pixels stay on the
    /// board's grid. With a <paramref name="painter"/> it takes the halo from that instead of
    /// <paramref name="shade"/>.</summary>
    public static Sprite3D? AddDecal(Node3D parent, DecorSprite def, Vector3 centre, int quarterTurns, float shade,
        DecorPainter? painter = null)
    {
        if (def.Texture == null) return null;
        var sprite = NewSprite(def, def.Size / Mathf.Max(def.Texture.GetWidth(), def.Texture.GetHeight()));
        DecorPainter.Paint(painter, sprite, def, shade);
        sprite.Axis = Vector3.Axis.Y;
        sprite.RotateY(quarterTurns * Mathf.Pi * 0.5f);
        sprite.Position = centre + Vector3.Up * FlatLift;
        parent.AddChild(sprite);
        return sprite;
    }

    /// <summary>A sprite standing on the floor at <paramref name="foot"/>, turned about Y to the camera.</summary>
    public static void AddStanding(Node3D parent, DecorSprite def, Vector3 foot, bool flip, float shade,
        DecorPainter? painter = null)
    {
        if (def.Texture == null) return;
        var sprite = NewSprite(def, def.Size / def.Texture.GetHeight());
        DecorPainter.Paint(painter, sprite, def, shade, billboardY: true);
        sprite.Billboard = BaseMaterial3D.BillboardModeEnum.FixedY;
        sprite.FlipH = flip;
        sprite.Position = foot + Vector3.Up * (def.Size * 0.5f - BillboardSink);
        parent.AddChild(sprite);
    }

    /// <summary>How far a skull turns from straight out of its corner, both ways together, radians.</summary>
    private const float BoneYawSpread = 1f;

    /// <summary>The grey-green a bone keeps in the dark of the sewer, against the orange of the lantern.</summary>
    private const float SewerFill = 0.35f;

    /// <summary>The 3D model that stands in for <paramref name="def"/>, no wider than its picture. False when it has none, or
    /// while the models are off.
    /// Bones use <paramref name="facing"/>, the way out of their corner, so a skull looks into the room.</summary>
    public static bool AddModel(Node3D parent, DecorSprite def, Vector3 foot, float turn, Vector2 facing = default)
    {
        if (def.Texture == null || SceneryCatalog.For(def.Texture.ResourcePath, authoredRoom: false) is not { } model) return false;
        float across = def.Size * (def.Flat ? 1f : (float)def.Texture.GetWidth() / def.Texture.GetHeight());
        float height = across * def.Texture.GetHeight() / def.Texture.GetWidth();
        if (model.Material == "scenery_rooms") model = model with { Material = "scenery_rooms_sewer" };
        // A picture lying on the floor reads smaller than a model that stands on the same width.
        if (def.Flat) across *= 0.72f;
        if (model.Meshes[0] == "rooms_skull_pile") model = model with { Meshes = ["rooms_sewer_skulls"] };
        float yaw = facing == Vector2.Zero ? turn * Mathf.Tau : Mathf.Atan2(facing.X, facing.Y) + (turn - 0.5f) * BoneYawSpread;
        var mesh = GD.Load<Mesh>(model.MeshPath(turn));
        float scale = Mathf.Min(height / model.Height, across / mesh.GetAabb().GetLongestAxisSize());
        var stand = new MeshInstance3D
        {
            Mesh = mesh,
            MaterialOverride = GD.Load<Material>(model.MaterialPath),
            Transform = new Transform3D(new Basis(Vector3.Up, yaw).Scaled(Vector3.One * scale), foot),
            CastShadow = model.Shadow ? GeometryInstance3D.ShadowCastingSetting.On : GeometryInstance3D.ShadowCastingSetting.Off,
        };
        parent.AddChild(stand);
        if (model.Material == "scenery_rooms_sewer") stand.SetInstanceShaderParameter("fill", SewerFill);
        return true;
    }

    private static Sprite3D NewSprite(DecorSprite def, float pixelSize)
    {
        var sprite = new Sprite3D
        {
            Texture = def.Texture,
            PixelSize = pixelSize,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        };
        PixelSprite.Configure(sprite);
        sprite.Shaded = true;
        return sprite;
    }
}
