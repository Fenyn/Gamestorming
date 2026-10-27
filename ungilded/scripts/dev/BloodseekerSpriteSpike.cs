using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.MapGen;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Freeplay;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Checks the Tiny Bloodseeker sprite beside a hero at combat world scale.</summary>
public partial class BloodseekerSpriteSpike : SpikeBase
{
    [Export] public PackedScene? CombatScene { get; set; }
    [Export] public string ShotDirectory { get; set; } = "res://dev_shots";
    [Export] public Vector2I ShotSize { get; set; } = new(960, 540);
    [Export] public int MapSeed { get; set; } = 16;
    [Export] public int CombatSeed { get; set; } = 1337;
    [Export] public float PairMetres { get; set; } = 4.4f;
    [Export] public float CloseMetres { get; set; } = 2.2f;
    [Export] public float PairHeight { get; set; } = 0.55f;
    [Export] public float CloseHeight { get; set; } = 0.25f;
    [Export] public float Yaw { get; set; } = 45f;
    [Export] public float Pitch { get; set; } = 18f;
    [Export] public float SettleSeconds { get; set; } = 1f;
    [Export] public float TurnWaitSeconds { get; set; } = 30f;
    [Export] public float PollSeconds { get; set; } = 0.1f;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (CombatScene == null) { AbortFail("[BloodseekerSprite] CombatScene not assigned."); return; }
        var definition = data.ResolveCreature(EncounterTables.Bloodseeker);
        Check("Bloodseeker resolves from Bestiary", definition != null);
        if (definition == null) return;
        Check("Bloodseeker is in the freeplay pool",
            FreeplayEncounters.EligibleCreatures(data).Any(entry => CreatureSlug.Normalize(entry.CreatureName) == "bloodseeker"));

        var setup = HarnessEncounter.Build(data, 2, true, RosterEncounter.ForestBiome, MapSeed, CombatSeed);
        Check("forest encounter builds", setup != null);
        if (setup == null) return;
        var comp = CreatureFactory.Create(definition, teamId: 2);
        var layout = setup.Layout!;
        var heroAnchor = setup.Party[0].Pos;
        var occupied = setup.Party.Select(entry => entry.Pos)
            .Concat(setup.Enemies.Skip(1).Select(entry => entry.Pos)).ToHashSet();
        var compAnchor = Enumerable.Range(2, layout.Width - 4)
            .SelectMany(x => Enumerable.Range(2, layout.Height - 4).Select(y => new PF2eVec(x, y)))
            .Where(pos => layout.GetTile(pos.x, pos.y) == TileRole.Ground && !occupied.Contains(pos))
            .OrderBy(pos => System.Math.Abs(pos.x - heroAnchor.x) + System.Math.Abs(pos.y - heroAnchor.y))
            .First();
        setup.Enemies[0] = (comp, compAnchor);
        setup = setup with { FixedInitiative = true };

        var combat = CombatScene.Instantiate<CombatScene>();
        AddChild(combat);
        combat.StartEncounter(setup);
        var compVisual = combat.UnitVisual(comp);
        var heroVisual = combat.UnitVisual(setup.Party[0].Unit);
        Check("Bloodseeker and hero tokens spawn", compVisual != null && heroVisual != null);
        if (compVisual == null || heroVisual == null) return;
        var body = compVisual.GetNode<BillboardSpriteAnimator>("%Sprite");
        Check("Bloodseeker draws its own frame",
            body.Texture?.ResourcePath.EndsWith("/bloodseeker/base.png") == true);
        var shadow = compVisual.GetNode<Decal>("%Shadow");
        Check("ground shadow stays at the token origin", Mathf.IsZeroApprox(shadow.Position.Y));
        using var bloodseekerImage = body.Texture?.GetImage();
        float unliftedHeight = body.Texture != null && bloodseekerImage != null
            ? (body.Texture.GetHeight() - 4f - bloodseekerImage.GetUsedRect().Position.Y) * body.PixelSize
            : -1f;
        Check("visual lift places the Bloodseeker above its shadow",
            Mathf.IsEqualApprox(body.Position.Y, (body.Texture!.GetHeight() * 0.5f - 4f) * body.PixelSize + 0.18f)
            && Mathf.IsEqualApprox(body.BodyHeight - unliftedHeight, 0.18f));
        var originalFacing = body.Facing;
        body.Facing = Vector2.Right;
        body.ApplyFacing();
        float rightOffset = body.Offset.X;
        body.Facing = Vector2.Left;
        body.ApplyFacing();
        float leftOffset = body.Offset.X;
        Check("Bloodseeker chest anchor mirrors with facing",
            Mathf.IsEqualApprox(rightOffset, -leftOffset) && Mathf.IsEqualApprox(Mathf.Abs(rightOffset), 5f));
        body.Facing = originalFacing;
        body.ApplyFacing();
        for (float waited = 0; !combat.IsPlayerTurn && waited < TurnWaitSeconds; waited += PollSeconds)
            await WaitSeconds(PollSeconds);
        Check("forest encounter reaches the first hero turn", combat.IsPlayerTurn);
        if (!combat.IsPlayerTurn) return;
        await WaitSeconds(SettleSeconds);

        if (!Headless)
        {
            GetWindow().SetFlag(Window.Flags.NoFocus, true);
            combat.SetHudVisible(false);
            foreach (var visual in new[] { compVisual, heroVisual })
            {
                visual.HpPlate.Visible = false;
                visual.Plate.Visible = false;
            }
            var rig = CameraRig();
            Check("combat camera is an orbit rig", rig != null);
            if (rig != null)
            {
                var pairPoint = (compVisual.GlobalPosition + heroVisual.GlobalPosition) * 0.5f
                    + Vector3.Up * PairHeight;
                await Focus(rig, pairPoint, PairMetres);
                Check("Tiny scale beside hero saved", Save("bloodseeker_with_hero.png"));
                foreach (var ally in setup.Party)
                    combat.UnitVisual(ally.Unit)?.Hide();
                await Focus(rig, compVisual.GlobalPosition + Vector3.Up * CloseHeight, CloseMetres);
                Check("Bloodseeker close-up saved", Save("bloodseeker_close.png"));
            }
        }

        body.ConfigureHero(HeroSpriteMap.DefaultFolder);
        Check("reused hero sprite clears enemy visual height", Mathf.IsZeroApprox(body.BodyHeight));
        combat.EndHostedEncounter();
        combat.QueueFree();
        await WaitSeconds(PollSeconds);
    }

    private async Task Focus(OrbitCameraRig rig, Vector3 target, float metres)
    {
        rig.FocusForInspection(target);
        rig.SetOrbit(Yaw, Pitch);
        rig.SetDolly(metres / rig.Distance);
        await WaitSeconds(rig.FocusSeconds + SettleSeconds);
        rig.GlobalPosition = target;
        await WaitSeconds(PollSeconds);
    }

    private OrbitCameraRig? CameraRig()
    {
        Node? node = GetViewport().GetCamera3D();
        while (node != null && node is not OrbitCameraRig) node = node.GetParent();
        return node as OrbitCameraRig;
    }

    private bool Save(string file) => SaveViewportCapture(ShotDirectory.PathJoin(file), ShotSize) == Error.Ok;
}
