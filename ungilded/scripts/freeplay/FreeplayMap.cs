using System;
using Godot;

namespace Ungilded.Freeplay;

public partial class FreeplayMap : Control
{
    [Export] public PackedScene NodeScene { get; set; } = null!;
    [Export] public float OriginX { get; set; } = 0.08f;
    [Export] public float BranchX { get; set; } = 0.24f;
    [Export] public float NodeWidth { get; set; } = 0.72f;
    [Export] public float RowHeight { get; set; } = 150;
    [Export] public float NodeHeight { get; set; } = 100;
    [Export] public Color PathColor { get; set; } = new(0.6f, 0.5f, 0.35f);
    [Export] public float PathWidth { get; set; } = 3;
    public event Action<int>? TravelRequested;
    private FreeplayRun? _run;
    public override void _Ready() => Resized += LayoutNodes;
    public void Show(FreeplayRun run)
        => Show(run, 1);
    public void Show(FreeplayRun run, int travelTimeMultiplier)
    {
        _run = run;
        foreach (var child in GetChildren()) { RemoveChild(child); child.QueueFree(); }
        foreach (var node in run.Frontier)
        {
            var button = NodeScene.Instantiate<Button>();
            string boss = node.Kind == FreeplayNodeKind.Boss ? $" · {(node.Boss == "iron" ? "Iron" : "Wild")}" : "";
            int hours = node.Hours * travelTimeMultiplier;
            button.Text = $"{FreeplayDirector.NodeName(node.Kind)}{boss}\n{node.Biome.Capitalize()} · {hours} h";
            button.TooltipText = $"Arrival: day {(run.Hours + hours) / 24 + 1}.";
            button.Pressed += () => TravelRequested?.Invoke(node.Id); AddChild(button);
        }
        LayoutNodes();
    }
    private void LayoutNodes()
    {
        for (int i = 0; i < GetChildCount(); i++)
        {
            var button = GetChild<Button>(i);
            button.Position = new(Size.X * BranchX, i * RowHeight);
            button.Size = new(Size.X * NodeWidth, NodeHeight);
        }
        QueueRedraw();
    }
    public override void _Draw()
    {
        if (_run == null) return;
        var origin = new Vector2(Size.X * OriginX, RowHeight + NodeHeight / 2);
        DrawCircle(origin, PathWidth * 3, PathColor);
        for (int i = 0; i < _run.Frontier.Count; i++)
            DrawLine(origin, new(Size.X * BranchX, i * RowHeight + NodeHeight / 2), PathColor, PathWidth, true);
    }
}
