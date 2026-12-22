using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>A locked wayfarer's roster identity, authored idle, portraits and combat token.</summary>
public partial class WayfarerSpriteSpike : SpikeBase
{
    [Export] public PackedScene? CombatScene { get; set; }
    [Export] public string ShotPath { get; set; } = "";
    [Export] public string HeroId { get; set; } = "aldric";
    [Export] public string SpriteFolderName { get; set; } = "garran";
    [Export] public string ExpectedClass { get; set; } = "Champion";
    [Export] public bool ExpectBlink { get; set; } = true;
    [Export] public string CompanionSpriteFolderName { get; set; } = "";
    [Export] public string CompanionShotPath { get; set; } = "";
    [Export] public Vector2 CompanionShotOrbit { get; set; } = new(0, 35);

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        string id = HeroId;
        var spec = BulwarkWayfarers.Find(id);
        Check("wayfarer identity exists", spec != null);
        if (spec == null) return;
        string folder = HeroSpriteMap.FolderFor(id);
        Check($"{spec.Name} resolves dedicated authored art", folder.GetFile() == SpriteFolderName && HeroSpriteMap.IsAuthored(folder));
        Check("Aldric the starter keeps his own art", HeroSpriteMap.FolderFor("player").GetFile() == "player_v2");
        Check($"{spec.Name} remains an unlockable {ExpectedClass}", FreeplayRoster.Find(id).Name == spec.Name
            && spec.IntendedClass == ExpectedClass && !new FreeplayProgress().Heroes.Contains(id));
        var art = EnemySpriteMap.Definition(folder);
        Check("authored resource loads", art?.Frames != null);
        if (art?.Frames == null) return;
        var clip = art.IdleAnimation;
        Check("five idle frames loop", art.Frames.GetFrameCount(clip) == 5 && art.Frames.GetAnimationLoop(clip));
        double seconds = 0;
        for (int i = 0; i < art.Frames.GetFrameCount(clip); i++)
        {
            seconds += art.Frames.GetFrameDuration(clip, i) / art.Frames.GetAnimationSpeed(clip);
            var texture = art.Frames.GetFrameTexture(clip, i);
            Check($"idle frame {i + 1} has its normal page", texture.GetWidth() == 64 && texture.GetHeight() == 72
                && ResourceLoader.Exists(texture.ResourcePath.GetBaseName() + "_n.png"));
        }
        Check("idle lasts two seconds", Math.Abs(seconds - 2.0) < 0.001);
        Check("foot anchor matches the cast", art.FootMarginPixels == 6 && art.PixelSize == 0.02f);
        using var rest = art.Frames.GetFrameTexture(clip, 0).GetImage();
        using var inhale = art.Frames.GetFrameTexture(clip, 1).GetImage();
        using var blink = art.Frames.GetFrameTexture(clip, 2).GetImage();
        foreach (var image in new[] { rest, inhale, blink })
        {
            if (image.IsCompressed()) image.Decompress();
            image.Convert(Image.Format.Rgba8);
        }
        Check("breathing changes the resting frame", !rest.GetData().SequenceEqual(inhale.GetData()));
        bool holdsInhale = inhale.GetData().SequenceEqual(blink.GetData());
        if (ExpectBlink) Check("blink changes the inhaled frame", !holdsInhale);
        else Check("steady gaze holds the inhaled frame", holdsInhale);
        using var restFeet = rest.GetRegion(new Rect2I(0, 60, rest.GetWidth(), 12));
        using var inhaleFeet = inhale.GetRegion(new Rect2I(0, 60, inhale.GetWidth(), 12));
        Check("feet remain planted", restFeet.GetData().SequenceEqual(inhaleFeet.GetData()));
        using var expectedFace = rest.GetRegion(art.FaceRect);
        using var shownFace = HeroPortraits.Face(id)?.GetImage();
        Check("face portrait uses the authored frame", shownFace != null
            && shownFace.GetData().SequenceEqual(expectedFace.GetData()));
        Check("figure portrait loads", HeroPortraits.For(id) != null);

        var setup = HarnessEncounter.Build(data, 2, true, "forest", 20260804, 1337);
        if (setup == null || CombatScene == null) { Check("combat setup available", false); return; }
        var hero = PresetCharacters.BuildWayfarer(spec, 2);
        setup.Party[0] = (hero, setup.Party[0].Pos);
        setup = setup with { FixedInitiative = true };
        var scene = CombatScene.Instantiate<CombatScene>();
        AddChild(scene);
        scene.StartEncounter(setup);
        for (int i = 0; i < 300 && !scene.IsPlayerTurn; i++) await WaitSeconds(0.1f);
        Check($"{spec.Name} has a combat turn and token", scene.IsPlayerTurn && scene.UnitVisual(hero) != null);
        if (CompanionSpriteFolderName.Length > 0)
        {
            var companion = Ungilded.Rules.EidolonLink.For(hero)?.Eidolon;
            Check("eidolon manifests beside its summoner", companion != null && scene.UnitVisual(companion) != null);
            if (companion != null)
            {
                string companionFolder = HeroSpriteMap.FolderFor(companion.Id);
                Check("eidolon resolves its authored sprite", companionFolder.GetFile() == CompanionSpriteFolderName
                    && HeroSpriteMap.IsAuthored(companionFolder));
                var companionSprite = scene.UnitVisual(companion)?.GetNode<BillboardSpriteAnimator>("%Sprite");
                Check("combat token displays the eidolon texture", companionSprite?.Texture != null
                    && companionSprite.Texture.ResourcePath.GetBaseDir() == companionFolder
                    && companionSprite.Hframes == 1 && companionSprite.Vframes == 1);
                var companionArt = EnemySpriteMap.Definition(companionFolder);
                var companionFrames = companionArt?.Frames;
                Check("eidolon has five idle frames at the cast scale", companionFrames != null
                    && companionFrames.GetFrameCount(companionArt!.IdleAnimation) == 5
                    && companionArt.PixelSize == 0.02f && companionArt.FootMarginPixels == 6);
                if (companionFrames != null)
                {
                    double duration = 0;
                    for (int i = 0; i < companionFrames.GetFrameCount(companionArt!.IdleAnimation); i++)
                    {
                        var texture = companionFrames.GetFrameTexture(companionArt.IdleAnimation, i);
                        Check($"eidolon frame {i + 1} has its normal page", texture.GetWidth() == 80 && texture.GetHeight() == 80
                            && ResourceLoader.Exists(texture.ResourcePath.GetBaseName() + "_n.png"));
                        duration += companionFrames.GetFrameDuration(companionArt.IdleAnimation, i)
                            / companionFrames.GetAnimationSpeed(companionArt.IdleAnimation);
                    }
                    Check("eidolon idle loops over two seconds", Math.Abs(duration - 2.0) < 0.001
                        && companionFrames.GetAnimationLoop(companionArt!.IdleAnimation));
                }
            }
        }
        if (!Headless)
        {
            await WaitSeconds(2.1f);
            Check("wayfarer combat capture saved", SaveViewportCapture(ShotPath, new Vector2I(1600, 900)) == Error.Ok);
            if (CompanionShotPath.Length > 0)
            {
                scene.GetNode<OrbitCameraRig>("%CameraRig").SetOrbit(CompanionShotOrbit.X, CompanionShotOrbit.Y);
                await WaitSeconds(1.0f);
                Check("companion side capture saved", SaveViewportCapture(CompanionShotPath, new Vector2I(1600, 900)) == Error.Ok);
            }
        }
        scene.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
}
