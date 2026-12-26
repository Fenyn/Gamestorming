using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>A small model in the hand of a <see cref="FieldFigure"/> while one of its clips shows that hand holding it.</summary>
public partial class HeldThing : MeshInstance3D
{
    [Export] public FieldFigure? Bearer { get; set; }
    [Export] public StringName Clip { get; set; } = "";

    /// <summary>The middle of the fist, picture pixels from the top left, for the last pictures of the clip.</summary>
    [Export] public Vector2[] Fist { get; set; } = System.Array.Empty<Vector2>();

    /// <summary>The same for all pictures of other clips, by clip.</summary>
    [Export] public Godot.Collections.Dictionary<StringName, Vector2[]> Fists { get; set; } = new();

    /// <summary>False until a <see cref="SceneAct.Show"/> puts it in the hand.</summary>
    [Export] public bool InHand { get; set; } = true;

    /// <summary>The model's scale, metres it is moved along its own axes, and degrees it is turned about its own up.</summary>
    [Export] public float Size { get; set; } = 1f;
    [Export] public Vector3 Shift { get; set; }
    [Export] public float Turn { get; set; }

    /// <summary>Degrees the thing's long side leans from level, for a bearer who faces right, and metres along it from the fist to its middle.</summary>
    [Export] public float Lean { get; set; } = 245f;
    [Export] public float Along { get; set; } = -0.1f;

    /// <summary>Degrees its flat side tips up to the light.</summary>
    [Export] public float Tip { get; set; } = 35f;

    /// <summary>Metres nearer to the camera than the picture. The picture itself is drawn <see cref="FieldCreatureLook.DepthPullMetres"/> nearer,
    /// so less than that is behind the body.</summary>
    [Export] public float Lead { get; set; } = 0.04f;

    public override void _Process(double delta)
    {
        Visible = false;
        if (!InHand || Bearer?.Actor is not { } actor || !actor.IsVisibleInTree() || GetViewport()?.GetCamera3D() is not { } camera) return;
        var sprite = actor.Sprite;
        var clip = sprite.DrawnClip;
        var fists = Fists.TryGetValue(clip, out var others) ? others : clip == Clip ? Fist : System.Array.Empty<Vector2>();
        if (sprite.Texture is not { } page || fists.Length == 0) return;
        int picture = sprite.DrawnFrame - (sprite.PicturesIn(clip) - fists.Length);
        if (picture < 0 || picture >= fists.Length) return;
        var view = camera.GlobalBasis.Orthonormalized();
        float flip = sprite.FlipH ? -1f : 1f;
        var hand = fists[picture] + new Vector2(0.5f, 0.5f) - new Vector2(page.GetWidth() / (float)sprite.Hframes, page.GetHeight() / (float)sprite.Vframes) * 0.5f;
        float angle = Mathf.DegToRad(Lean);
        var along = view.X * (Mathf.Cos(angle) * flip) + view.Y * Mathf.Sin(angle);
        var face = view.Z.Rotated(along, Mathf.DegToRad(Tip) * flip * (Mathf.Cos(angle) < 0f ? 1f : -1f));
        var point = sprite.GlobalPosition + (view.X * (hand.X * flip + sprite.Offset.X) + view.Y * (sprite.Offset.Y - hand.Y)) * sprite.PixelSize;
        var basis = new Basis(along, face, along.Cross(face)).Rotated(face, Mathf.DegToRad(Turn));
        GlobalTransform = new Transform3D(basis.Scaled(Vector3.One * Size), point + along * Along + point.DirectionTo(camera.GlobalPosition) * Lead + basis * Shift);
        Visible = true;
    }
}
