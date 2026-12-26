using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.MapGen;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Renders the Flash Beetle and its light on the sewer board, then checks the persistent
/// dark pose, the light's movement with its token, and cleanup.</summary>
public partial class FlashBeetleLightSpike : SpikeBase
{
    [Export] public PackedScene? CombatScene { get; set; }
    [Export] public string ShotDirectory { get; set; } = "res://dev_shots";
    [Export] public Vector2I ShotSize { get; set; } = new(960, 540);
    [Export] public int MapSeed { get; set; } = 20260804;
    [Export] public int CombatSeed { get; set; } = 1337;
    [Export] public float CloseMetres { get; set; } = 1.8f;
    [Export] public float CloseHeight { get; set; } = 0.45f;
    [Export] public float CloseYaw { get; set; } = 45f;
    [Export] public float ClosePitch { get; set; } = 18f;
    [Export] public float SettleSeconds { get; set; } = 1f;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (CombatScene == null) { AbortFail("[FlashBeetleLight] CombatScene not assigned."); return; }
        var definition = data.ResolveCreature(EncounterTables.FlashBeetle);
        Check("Flash Beetle resolves from the pack", definition != null);
        if (definition == null) return;

        var setup = HarnessEncounter.Build(data, 2, true, HarnessEncounter.SewerBiome, MapSeed, CombatSeed);
        Check("sewer encounter builds", setup != null);
        if (setup == null) return;
        var beetle = CreatureFactory.Create(definition, teamId: 2);
        var layout = setup.Layout!;
        int cx = layout.Width / 2, cy = layout.Height / 2;
        var occupied = setup.Party.Select(entry => entry.Pos)
            .Concat(setup.Enemies.Skip(1).Select(entry => entry.Pos)).ToHashSet();
        var anchor = Enumerable.Range(2, layout.Width - 4)
            .SelectMany(x => Enumerable.Range(2, layout.Height - 4).Select(y => new PF2eVec(x, y)))
            .Where(pos => layout.GetTile(pos.x, pos.y) == TileRole.Ground && !occupied.Contains(pos))
            .OrderBy(pos => System.Math.Abs(pos.x - cx) + System.Math.Abs(pos.y - cy))
            .First();
        setup.Enemies[0] = (beetle, anchor);
        setup = setup with { FixedInitiative = true };

        var combat = CombatScene.Instantiate<CombatScene>();
        AddChild(combat);
        combat.StartEncounter(setup);
        var visual = combat.UnitVisual(beetle);
        Check("Flash Beetle token spawns", visual != null);
        var glow = visual?.GlowComponent;
        Check("Flash Beetle light scene is attached", glow != null);
        if (visual == null || glow == null) return;
        await WaitSeconds(SettleSeconds);
        Check("aura starts lit", visual.CreatureGlowEnabled && glow.Light.LightEnergy > 0f && glow.Emission.Visible);

        var body = visual.GetNode<BillboardSpriteAnimator>("%Sprite");
        if (!Headless)
        {
            GetWindow().SetFlag(Window.Flags.NoFocus, true);
            combat.SetHudVisible(false);
            visual.HpPlate.Visible = false;
            visual.Plate.Visible = false;
            var rig = CameraRig();
            Check("combat camera is an orbit rig", rig != null);
            if (rig != null)
            {
                rig.FocusForInspection(visual.GlobalPosition + Vector3.Up * CloseHeight);
                rig.SetOrbit(CloseYaw, ClosePitch);
                rig.SetDolly(CloseMetres / rig.Distance);
                await WaitSeconds(rig.FocusSeconds + SettleSeconds);
                rig.GlobalPosition = visual.GlobalPosition + Vector3.Up * CloseHeight;
                await WaitSeconds(0.1f);
                GD.Print($"[FlashBeetleLight] beetle {visual.GlobalPosition}, rig {rig.GlobalPosition}, "
                    + $"screen {rig.Camera.UnprojectPosition(visual.GlobalPosition)}");
                Check("lit sewer capture saved", Capture("flash_beetle_sewer_on.png"));
            }
        }

        visual.SetCreatureGlowEnabled(false);
        await WaitSeconds(SettleSeconds);
        Check("unlit pose persists with light and emission off",
            !visual.CreatureGlowEnabled && glow.Light.LightEnergy == 0f && !glow.Emission.Visible
            && body.Texture?.ResourcePath.EndsWith("/glow_off.png") == true);
        if (!Headless) Check("dark sewer capture saved", Capture("flash_beetle_sewer_off.png"));
        body.PlayEnemyAnimation("walk");
        await WaitSeconds(SettleSeconds);
        Check("it walks in the dark walk", body.Texture?.ResourcePath.Contains("/dark_walk_") == true);
        if (!Headless) Check("dark walk capture saved", Capture("flash_beetle_sewer_dark_walk.png"));
        body.PlayEnemyAnimation("rest");

        visual.SetCreatureGlowEnabled(true);
        await WaitSeconds(SettleSeconds);
        Check("aura relights", visual.CreatureGlowEnabled && glow.Light.LightEnergy > 0f && glow.Emission.Visible
            && body.Texture?.ResourcePath.EndsWith("/glow_on.png") == true);
        var before = glow.Light.GlobalPosition;
        visual.GlobalPosition += Vector3.Right;
        await WaitSeconds(SettleSeconds);
        Check("light follows token movement", glow.Light.GlobalPosition.DistanceTo(before + Vector3.Right) < 0.05f);
        visual.GlobalPosition -= Vector3.Right;
        await WaitSeconds(SettleSeconds);

        float normalEnergy = glow.Light.LightEnergy;
        visual.PlayCreatureFlash();
        await WaitSeconds(glow.FlashRiseSeconds * 0.8f);
        Check("flash is brighter than the aura", glow.Light.LightEnergy > normalEnergy);
        if (!Headless) Check("flash sewer capture saved", Capture("flash_beetle_sewer_flash.png"));
        await WaitSeconds(glow.FlashFallSeconds + SettleSeconds);
        Check("flash leaves the body and light dark",
            !visual.CreatureGlowEnabled && glow.Light.LightEnergy == 0f && !glow.Emission.Visible
            && body.Texture?.ResourcePath.EndsWith("/glow_off.png") == true);

        combat.EndHostedEncounter();
        combat.QueueFree();
        await WaitSeconds(SettleSeconds);
        Check("light is freed with the token", !GodotObject.IsInstanceValid(glow));
    }

    private OrbitCameraRig? CameraRig()
    {
        Node? node = GetViewport().GetCamera3D();
        while (node != null && node is not OrbitCameraRig) node = node.GetParent();
        return node as OrbitCameraRig;
    }

    private bool Capture(string file) => SaveViewportCapture(ShotDirectory.PathJoin(file), ShotSize) == Error.Ok;
}
