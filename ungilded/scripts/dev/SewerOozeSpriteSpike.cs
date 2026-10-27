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

/// <summary>Places the imported Sewer Ooze on its native sewer terrain and saves a close and
/// board-context view of the actual combat sprite.</summary>
public partial class SewerOozeSpriteSpike : SpikeBase
{
    [Export] public PackedScene? CombatScene { get; set; }
    [Export] public string ShotDirectory { get; set; } = "res://dev_shots";
    [Export] public Vector2I ShotSize { get; set; } = new(960, 540);
    [Export] public int MapSeed { get; set; } = 20260804;
    [Export] public int CombatSeed { get; set; } = 1337;
    [Export] public float CloseMetres { get; set; } = 2.4f;
    [Export] public float BoardMetres { get; set; } = 4.5f;
    [Export] public float CloseHeight { get; set; } = 0.28f;
    [Export] public float CloseYaw { get; set; } = 45f;
    [Export] public float ClosePitch { get; set; } = 18f;
    [Export] public float SettleSeconds { get; set; } = 0.5f;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (CombatScene == null) { AbortFail("[SewerOozeSprite] CombatScene not assigned."); return; }
        var definition = data.ResolveCreature(EncounterTables.SewerOoze);
        Check("Sewer Ooze resolves from Monster Core", definition != null);
        if (definition == null) return;
        Check("Sewer Ooze is in the freeplay pool",
            FreeplayEncounters.EligibleCreatures(data).Any(entry => CreatureSlug.Normalize(entry.CreatureName) == "sewer-ooze"));

        var setup = HarnessEncounter.Build(data, 2, true, HarnessEncounter.SewerBiome, MapSeed, CombatSeed);
        Check("sewer encounter builds", setup != null);
        if (setup == null) return;
        var ooze = CreatureFactory.Create(definition, teamId: 2);
        var layout = setup.Layout!;
        int cx = layout.Width / 2, cy = layout.Height / 2;
        var occupied = setup.Party.Select(entry => entry.Pos)
            .Concat(setup.Enemies.Skip(1).Select(entry => entry.Pos)).ToHashSet();
        var anchor = Enumerable.Range(2, layout.Width - 4)
            .SelectMany(x => Enumerable.Range(2, layout.Height - 4).Select(y => new PF2eVec(x, y)))
            .Where(pos => layout.GetTile(pos.x, pos.y) == TileRole.Ground && !occupied.Contains(pos))
            .OrderBy(pos => System.Math.Abs(pos.x - cx) + System.Math.Abs(pos.y - cy))
            .First();
        setup.Enemies[0] = (ooze, anchor);
        setup = setup with { FixedInitiative = true };

        var combat = CombatScene.Instantiate<CombatScene>();
        AddChild(combat);
        combat.StartEncounter(setup);
        var visual = combat.UnitVisual(ooze);
        Check("Sewer Ooze combat token spawns", visual != null);
        if (visual == null) return;
        var body = visual.GetNode<BillboardSpriteAnimator>("%Sprite");
        Check("Sewer Ooze draws its own frame", body.Texture?.ResourcePath.EndsWith("/sewer_ooze/base.png") == true);
        await WaitSeconds(SettleSeconds);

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
                Check("Sewer Ooze close-up saved", Save("sewer_ooze_close.png"));
                rig.SetDolly(BoardMetres / rig.Distance);
                await WaitSeconds(SettleSeconds);
                Check("Sewer Ooze board-context view saved", Save("sewer_ooze_board.png"));
            }
        }

        combat.EndHostedEncounter();
        combat.QueueFree();
        await WaitSeconds(0.1f);
    }

    private OrbitCameraRig? CameraRig()
    {
        Node? node = GetViewport().GetCamera3D();
        while (node != null && node is not OrbitCameraRig) node = node.GetParent();
        return node as OrbitCameraRig;
    }

    private bool Save(string file) => SaveViewportCapture(ShotDirectory.PathJoin(file), ShotSize) == Error.Ok;
}
