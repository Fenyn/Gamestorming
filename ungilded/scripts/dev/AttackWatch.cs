using System.Collections.Generic;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;

namespace Ungilded.Dev;

/// <summary>UNGILDED_ATTACK_WATCH names a folder: while a spike plays, every unit's attack, hurt and downed clip is slowed and each of its pictures
/// is saved with the board around the unit, <see cref="Takes"/> times for each sprite and clip.</summary>
public partial class AttackWatch : Node
{
    private const int Takes = 2, TailFrames = 3;
    private const double Slow = 0.25;
    private static readonly Regex Wanted = new("^(.+_3m|attack|strike|throw|hurt|go_down|down\\w*|fall\\w*|death|die)_(\\d+)$");
    private static readonly Vector2I Cut = new(760, 620);

    private readonly HashSet<ulong> _known = new();
    private readonly Dictionary<string, int> _taken = new();
    private string _folder = "";
    private BillboardSpriteAnimator? _filmed;
    private string _clip = "";
    private int _shot, _tail;
    private double _speed = 1;

    public static void Join(Node host)
    {
        if (OS.GetEnvironment("UNGILDED_ATTACK_WATCH") is { Length: > 0 } folder && DisplayServer.GetName() != "headless")
            host.AddChild(new AttackWatch { _folder = folder, ProcessPriority = 1000 });
    }

    public override void _Ready()
    {
        DirAccess.MakeDirRecursiveAbsolute(_folder);
        RenderingServer.FramePostDraw += Shoot;
        GetTree().NodeAdded += Know;
        foreach (var node in GetTree().Root.FindChildren("*", nameof(Sprite3D), true, false)) Know(node);
    }

    public override void _ExitTree()
    {
        RenderingServer.FramePostDraw -= Shoot;
        GetTree().NodeAdded -= Know;
    }

    private void Know(Node node)
    {
        if (node is BillboardSpriteAnimator sprite && _known.Add(sprite.GetInstanceId())) sprite.TextureChanged += () => Turned(sprite);
    }

    private void Turned(BillboardSpriteAnimator sprite)
    {
        if (!sprite.IsVisibleInTree() || sprite.Texture?.ResourcePath is not { Length: > 0 } path) return;
        var page = Wanted.Match(path.GetFile().GetBaseName());
        string who = path.GetBaseDir().GetFile();
        // A fall is rare, so it takes the camera from whatever runs.
        if (_filmed != null && page is { Success: true } && page.Groups[1].Value == "go_down" && _clip != $"{who}-go_down") Finish();
        if (_filmed == sprite) { if (page.Success && $"{who}-{page.Groups[1].Value}" == _clip) _tail = TailFrames; else _tail = System.Math.Min(_tail, 1); return; }
        if (_filmed != null || !page.Success) return;
        string clip = $"{who}-{page.Groups[1].Value}";
        int taken = _taken.GetValueOrDefault(clip);
        if (taken >= Takes) return;
        _taken[clip] = taken + 1;
        (_filmed, _clip, _shot, _tail, _speed) = (sprite, clip, 0, TailFrames, Engine.TimeScale);
        Engine.TimeScale = Slow;
    }

    private string _last = "";

    private void Shoot()
    {
        if (_filmed is not { } sprite) return;
        if (!IsInstanceValid(sprite) || !sprite.IsInsideTree() || GetViewport().GetCamera3D() is not { } camera) { Finish(); return; }
        string page = sprite.Texture?.ResourcePath.GetFile().GetBaseName() ?? "none";
        if (page == _last) return;
        _last = page;
        using var image = ScreenPicture.Take(GetViewport());
        var at = (Vector2I)camera.UnprojectPosition(sprite.GlobalPosition);
        var from = (at - Cut / 2).Clamp(Vector2I.Zero, image.GetSize() - Cut);
        var cut = image.GetRegion(new Rect2I(from, Cut));
        string file = $"{_folder}/{_clip}-{_taken[_clip]}-{_shot++:00}-{page}.png";
        _ = Task.Run(() => { cut.SavePng(file); cut.Dispose(); });
        if (_tail <= 1) Finish();
    }

    private void Finish()
    {
        (_filmed, _last) = (null, "");
        Engine.TimeScale = _speed;
    }
}
