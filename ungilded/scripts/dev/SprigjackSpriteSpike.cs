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

/// <summary>Checks the Tiny Sprigjack sprite beside a hero at combat world scale.</summary>
public partial class SprigjackSpriteSpike : SpikeBase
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
        if (CombatScene == null) { AbortFail("[SprigjackSprite] CombatScene not assigned."); return; }
        var definition = data.ResolveCreature(EncounterTables.Sprigjack);
        Check("Sprigjack resolves from Monster Core", definition != null);
        if (definition == null) return;
        Check("Sprigjack is in the freeplay pool",
            FreeplayEncounters.EligibleCreatures(data).Any(entry => CreatureSlug.Normalize(entry.CreatureName) == "sprigjack"));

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
        Check("Sprigjack and hero tokens spawn", compVisual != null && heroVisual != null);
        if (compVisual == null || heroVisual == null) return;
        var body = compVisual.GetNode<BillboardSpriteAnimator>("%Sprite");
        Check("Sprigjack draws its own frame",
            body.Texture?.ResourcePath.EndsWith("/sprigjack/base.png") == true);
        Check("Sprigjack rests at its ground anchor",
            Mathf.IsEqualApprox(body.Position.Y, 0.33f)
            && Mathf.IsEqualApprox(body.BodyHeight, 0.63f)
            && Mathf.IsZeroApprox(body.Offset.X));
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
                Check("Tiny scale beside hero saved", Save("sprigjack_with_hero.png"));
                foreach (var ally in setup.Party)
                    combat.UnitVisual(ally.Unit)?.Hide();
                await Focus(rig, compVisual.GlobalPosition + Vector3.Up * CloseHeight, CloseMetres);
                Check("Sprigjack close-up saved", Save("sprigjack_close.png"));
            }
        }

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
