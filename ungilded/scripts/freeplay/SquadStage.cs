using System.Collections.Generic;
using Godot;
using Ungilded.Combat;
using Ungilded.Data;

namespace Ungilded.Freeplay;

/// <summary>Presentation-only lineup, isolated from the encounter viewport and camera.</summary>
public partial class SquadStage : Node3D
{
    [Export] public PackedScene FigureScene { get; set; } = null!;
    [Export] public float Spacing { get; set; } = 2.1f;
    [Export] public float BodyHeight { get; set; } = 2.65f;
    [Export] public float AuthoredReferenceHeight { get; set; } = 1.18f;
    [Export] public float FlickPresentationScale { get; set; } = 0.71f;
    [Export] public float TharrPresentationScale { get; set; } = 0.82f;
    [Export] public float ArkusPresentationScale { get; set; } = 1.06f;
    [Export] public Vector3 DetailPosition { get; set; } = new(0.5f, 0, 0.5f);
    [Export] public float DetailScale { get; set; } = 1.2f;
    [Export] public float PartyCameraOffset { get; set; }
    [Export] public float DetailCameraOffset { get; set; }
    private readonly List<Node3D> _figures = new();
    public void ShowParty(IReadOnlyList<string> party)
    {
        GetNode<Camera3D>("%StageCamera").VOffset = PartyCameraOffset;
        Clear();
        for (int i = 0; i < party.Count; i++) Spawn(party[i], new((i - 1.5f) * Spacing, 0, 0), 1);
    }
    public void Focus(string heroId)
    {
        GetNode<Camera3D>("%StageCamera").VOffset = DetailCameraOffset;
        Clear(); Spawn(heroId, DetailPosition, DetailScale);
    }
    private void Clear()
    {
        foreach (var figure in _figures) { RemoveChild(figure); figure.QueueFree(); }
        _figures.Clear();
    }
    private void Spawn(string id, Vector3 position, float scale)
    {
        var figure = new Node3D { Position = position };
        AddChild(figure); _figures.Add(figure);
        var sprite = FigureScene.Instantiate<BillboardSpriteAnimator>(); figure.AddChild(sprite);
        string folder = HeroSpriteMap.FolderFor(id);
        bool authored = HeroSpriteMap.IsAuthored(folder);
        if (authored) sprite.ConfigureEnemy(folder); else sprite.ConfigureHero(folder);
        sprite.Facing = new(0, 1);
        // Keep each sprite's proportions while giving the shorter heroes distinct stage heights.
        // Mana Seed sheets use a different pixel grid and need their own reference height.
        float presentationScale = id switch
        {
            "flick" => FlickPresentationScale,
            "tharr" => TharrPresentationScale,
            "arkus" => ArkusPresentationScale,
            _ => 1f,
        };
        figure.Scale = Vector3.One * (BodyHeight / (authored ? AuthoredReferenceHeight : 1.6f) * scale * presentationScale);
    }
}
