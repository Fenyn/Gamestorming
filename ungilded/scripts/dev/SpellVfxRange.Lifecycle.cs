using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Fx;

namespace Ungilded.Dev;

public partial class SpellVfxRange
{
    private async Task VerifyVfxLifecycle()
    {
        var popup = _combat!.GetNode<Node3D>("%PopupLayer");
        var instances = new List<StockSpellFx>();
        string? group = CoverageGroup(OS.GetCmdlineUserArgs());
        string[] families = group == null ? new[] { "hd-frostbite", "hd-fireball", "hd-heal" }
            : CoverageCases(group).Select(c => SpellVfxCatalog.Find(c.Id)!.Family).Distinct().ToArray();
        foreach (string family in families)
            for (int repeat = 0; repeat < 3; repeat++)
            {
                var fx = _combat.SpellEffects!.For(family)!.Instantiate<StockSpellFx>();
                fx.Position = _lastImpact;
                fx.GroundPosition = _lastGround;
                fx.PlaybackDelay = repeat * 0.2f;
                popup.AddChild(fx);
                instances.Add(fx);
            }
        for (int familyIndex = 0; familyIndex < families.Length; familyIndex++)
        {
            var first = instances[familyIndex * 3];
            var second = instances[familyIndex * 3 + 1];
            var firstShaders = first.Draws.Select(path => first.GetNode<GeometryInstance3D>(path).MaterialOverride)
                .OfType<ShaderMaterial>().ToArray();
            var secondShaders = second.Draws.Select(path => second.GetNode<GeometryInstance3D>(path).MaterialOverride)
                .OfType<ShaderMaterial>().ToArray();
            Check($"{families[familyIndex]} casts have independent animated materials",
                firstShaders.Length == secondShaders.Length && firstShaders.Zip(secondShaders)
                    .All(pair => pair.First.GetInstanceId() != pair.Second.GetInstanceId()));
        }
        await ToSignal(GetTree().CreateTimer(0.1), SceneTreeTimer.SignalName.Timeout);
        var animation = instances[0].GetNode<AnimationPlayer>(instances[0].Animations[0]);
        double beforePause = animation.CurrentAnimationPosition;
        GetTree().Paused = true;
        await ToSignal(GetTree().CreateTimer(0.15, processAlways: true), SceneTreeTimer.SignalName.Timeout);
        Check("VFX animation and delayed start pause with the encounter",
            System.Math.Abs(animation.CurrentAnimationPosition - beforePause) < 0.001 && !instances[2].Visible);
        GetTree().Paused = false;
        instances[2].QueueFree();
        await ToSignal(GetTree().CreateTimer(0.3), SceneTreeTimer.SignalName.Timeout);
        Check("A queued effect can be removed before its delayed start", !GodotObject.IsInstanceValid(instances[2]));
        Check("Overlapping effects resume after pause", animation.CurrentAnimationPosition > beforePause);
        if (!DisplayServer.GetName().Equals("headless"))
        {
            await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
            var frame = GetViewport().GetTexture().GetImage();
            frame.Convert(Image.Format.Rgba8);
            if (ProjectSettings.GetSetting("rendering/viewport/hdr_2d", false).AsBool()) frame.LinearToSrgb();
            frame.SavePng(ShotPath.PathJoin("stacked-effects.png"));
        }
        _combat.EndHostedEncounter();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Check("Reset removes active and delayed effects", instances.All(fx => !GodotObject.IsInstanceValid(fx)));
        await ToSignal(GetTree().CreateTimer(0.5), SceneTreeTimer.SignalName.Timeout);
        Check("Cancelled delayed effects never respawn", !popup.GetChildren().OfType<OneShotFx>().Any());
    }
}
