using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Audio;
using Ungilded.Props;

namespace Ungilded.Homestead;

/// <summary>The trees over the north path. Each stands on the map as a group of its own, and its place here works the key.</summary>
public partial class Hardwoods : Node3D
{
    /// <summary>The godot group of the parts of the map that can be cleared away.</summary>
    [Export] public StringName YardPart { get; set; } = "";

    /// <summary>One for each tree. The project of the place is the name of the tree's group.</summary>
    [Export] public FarmPlace[] Places { get; set; } = Array.Empty<FarmPlace>();

    /// <summary>What stays of each tree, in the order of <see cref="Places"/>.</summary>
    [Export] public Node3D[] Stumps { get; set; } = Array.Empty<Node3D>();

    /// <summary>The undergrowth that goes with the last tree.</summary>
    [Export] public string Growth { get; set; } = "";
    [Export] public string ChopSound { get; set; } = "";
    [Export] public string FallSound { get; set; } = "";
    [Export] public int Blows { get; set; } = 3;
    [Export] public float BlowSeconds { get; set; } = 0.35f;
    [Export] public float FallSeconds { get; set; } = 0.9f;

    /// <summary>Degrees the tree leans back as it falls, away from the camera.</summary>
    [Export] public float FallDegrees { get; set; } = -80f;

    /// <summary>Leave only the stumps of the trees that are down.</summary>
    public void Clear(IReadOnlySet<string> felled)
    {
        foreach (var (place, stump) in Places.Zip(Stumps))
        {
            place.Shut = stump.Visible = felled.Contains(place.Project);
            if (place.Shut) Hide(place.Project);
        }
        if (Places.All(place => place.Shut)) Hide(Growth);
    }

    public async Task Topple(FarmPlace place)
    {
        for (int i = 0; i < Blows; i++)
        {
            SoundBoard.Instance?.Play(ChopSound);
            await ToSignal(GetTree().CreateTimer(BlowSeconds, processAlways: false), SceneTreeTimer.SignalName.Timeout);
        }
        if (Part(place.Project)?.GetChildren().OfType<TreeProp>().FirstOrDefault() is not { } tree) return;
        SoundBoard.Instance?.Play(FallSound);
        var stood = tree.Basis;
        var tween = CreateTween();
        tween.TweenMethod(Callable.From<float>(turn => tree.Basis = new Basis(Vector3.Right, turn) * stood), 0f, Mathf.DegToRad(FallDegrees), FallSeconds)
            .SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.In);
        await ToSignal(tween, Tween.SignalName.Finished);
    }

    private Node3D? Part(string name) => GetTree().GetNodesInGroup(YardPart).OfType<Node3D>().FirstOrDefault(part => part.Name == name);

    /// <summary>The field still counts the trees among those it fades, so they stay in the scene unseen.</summary>
    private void Hide(string name)
    {
        if (Part(name) is not { } part) return;
        part.Visible = false;
        foreach (var body in part.GetChildren().OfType<StaticBody3D>()) body.CollisionLayer = 0;
    }
}
