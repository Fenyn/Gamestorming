using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Look;

namespace Ungilded.Props;

/// <summary>Chests and bodies before and after the party empties them.</summary>
public partial class SewerDressing
{
    /// <summary>The chest with its lid up and nothing inside, on the same origin as
    /// <see cref="ChestModel"/>.</summary>
    [Export] public PackedScene? ChestOpenModel { get; set; }

    /// <summary>What an authored skeleton holds and lies beside.</summary>
    [Export] public Godot.Collections.Array<BodyItem> BodyItems { get; set; } = new();

    /// <summary>How far the first item drawn on the body stands off it, metres. Each later one stands
    /// that much further, so it covers those before it.</summary>
    [Export] public float HeldItemLift { get; set; } = 0.01f;

    /// <summary>Marks an item that can be picked up now.</summary>
    [Export] public PackedScene? GlintScene { get; set; }

    /// <summary>How far a glint stands off its item, metres.</summary>
    [Export] public float GlintLift { get; set; } = 0.08f;

    private readonly Dictionary<StringName, Sprite3D> _bodyItems = new();
    private readonly Dictionary<StringName, Node3D> _glints = new();

    private static readonly string ChestWhat = PropKind.Chest.ToString().ToLowerInvariant();

    public override IReadOnlyList<StringName> BodyItemIds => _bodyItems.Keys.ToList();

    public override IReadOnlyList<StringName> BodyItemsTakenBy(string beat) =>
        BodyItems.Where(i => i.TakenBy == beat && _bodyItems.ContainsKey(i.Id)).Select(i => i.Id).ToList();

    public override Vector3? BodyItemAt(string beat) =>
        BodyItems.FirstOrDefault(i => i.TakenBy == beat && _glints.ContainsKey(i.Id)) is { } item ? (item.Sprite!.Flat ? _bodyItems[item.Id] : _glints[item.Id]).GlobalPosition : null;

    public override Sprite3D? BodyItemBy(string beat) =>
        BodyItems.FirstOrDefault(i => i.TakenBy == beat && _bodyItems.ContainsKey(i.Id)) is { } item ? _bodyItems[item.Id] : null;

    public override void SetGlints(IReadOnlyCollection<string> beats)
    {
        foreach (var item in BodyItems)
            if (_glints.TryGetValue(item.Id, out var glint)) glint.Visible = beats.Contains(item.TakenBy);
    }

    private void AddGlint(BodyItem item, Sprite3D sprite)
    {
        if (GlintScene == null) return;
        var glint = GlintScene.Instantiate<Node3D>();
        glint.Visible = false;
        var at = item.GlintAt * sprite.PixelSize;
        glint.Position = item.Sprite!.Flat ? new Vector3(at.X, GlintLift, -at.Y) : new Vector3(at.X, at.Y, GlintLift);
        sprite.AddChild(glint);
        _glints[item.Id] = glint;
    }

    public override string PickUp(string beat) =>
        BodyItems.FirstOrDefault(i => i.TakenBy == beat && i.Label.Length > 0) is { } item && TakeBodyItem(item.Id) ? item.Label : "";

    public override Transform3D? BodyAt => Skeleton?.GlobalTransform;

    public override void OpenChest(Vector2I tile)
    {
        if (ChestOpenModel == null) return;
        foreach (var site in _interactables)
        {
            if (site.Tile != tile || site.What != ChestWhat || site.Node.GetChildCount() == 0) continue;
            if (site.Node.GetChild(0) is not Node3D closed) continue;
            var at = closed.Transform;
            site.Node.RemoveChild(closed);
            closed.QueueFree();
            AddModel(site.Node, ChestOpenModel, at);
        }
    }

    public override bool TakeBodyItem(StringName id)
    {
        if (!_bodyItems.Remove(id, out var item)) return false;
        _glints.Remove(id);
        item.QueueFree();
        return true;
    }

    private void LayBodyItems(Node3D holder, WallFace face, Pass pass, WallProps props)
    {
        float shade = pass.Shade(face.OpenRing);
        int onBody = 0;
        foreach (var item in BodyItems)
        {
            if (item.Sprite is not { } def) continue;
            Sprite3D? sprite;
            if (def.Flat)
            {
                var at = face.Foot(pass.Margin) + face.Facing.X * item.Offset.X + WallProps.Out(face) * item.Offset.Y;
                sprite = FloorClutter.AddDecal(holder, def, at, item.Turns, shade, _painter);
                // Read from the room, whichever wall the body leans on.
                if (sprite != null) sprite.Basis = face.Facing * sprite.Basis;
            }
            else
            {
                sprite = SewerMarks.Lean(holder, def, face, pass.Margin, SkeletonLean, props, shade);
                if (sprite != null) sprite.Position += sprite.Basis.Z * HeldItemLift * ++onBody + face.Facing.X * item.Offset.X;
            }
            if (sprite == null) continue;
            _bodyItems[item.Id] = sprite;
            AddGlint(item, sprite);
        }
    }
}
