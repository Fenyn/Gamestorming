using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Companions;
using PF2e.Core;
using PF2e.RuleEvents.Features;
using PF2e.RuleEvents.Features.Spells.Auras;
using PF2e.Spellcasting.Zones;
using Ungilded.Combat;

namespace Ungilded.Dev;

/// <summary>
/// UNGILDED_SMOKE_FAMILIAR: each hero takes the Familiar feat before the fight, each familiar joins
/// as a Tiny token beside its master, the run saves combat_smoke_familiar.png, and the first hero
/// commands its familiar and moves it.
/// UNGILDED_SMOKE_AURA: the hero gets a 10-foot helpful aura, the board draws its ring, and the run
/// saves combat_smoke_aura.png, then ends the aura.
/// </summary>
public partial class CombatSmokeSpike
{
    private static bool FamiliarRun => OS.GetEnvironment("UNGILDED_SMOKE_FAMILIAR").Length > 0;

    /// <summary>Give each hero a familiar before the encounter starts, so the hero with the first turn
    /// has one to command. Returns the familiars added.</summary>
    private static int PrepareFamiliar(CombatSetup setup)
    {
        if (!FamiliarRun) return 0;
        int added = 0;
        foreach (var (master, _) in setup.Party)
        {
            master.Features.GrantFeature(FamiliarFeature.Create());
            if (FamiliarBond.For(master)?.CanJoinEncounter == true) added++;
        }
        return added;
    }

    private async Task CaptureFamiliar(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var bond = session.Familiars.FirstOrDefault(b => ReferenceEquals(b.Master, session.CurrentActor)) ?? session.Familiars.FirstOrDefault();
        Check("the familiar joined the encounter", bond != null);
        if (bond == null) return;
        var token = scene.UnitVisual(bond.Creature);
        Check("the familiar has a token", token != null);
        Check("the familiar is Tiny", bond.Creature.StatProvider?.Size == PF2e.Data.CreatureSize.Tiny);
        Check("the familiar is commandable through Command a Minion",
            CompanionQuery.ForMaster(bond.Master).Any(v => v.Creature == bond.Creature && v.CommandAction?.ActionId == CommandCompanionAction.CommandMinionId));
        await WaitSeconds(SettleSeconds);
        Check("the familiar capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
        await CommandFamiliar(scene, bond, path.GetBaseDir().PathJoin("combat_smoke_familiar_command.png"));
    }

    /// <summary>Command a Minion through the menu, move the familiar with the normal Move command,
    /// then hand the menu back. The master's actions are refilled afterwards for the rest of the run.</summary>
    private async Task CommandFamiliar(CombatScene scene, FamiliarBond bond, string path)
    {
        var session = scene.Session!;
        var controller = scene.Controller!;
        var master = bond.Master;
        var familiar = bond.Creature;
        if (!ReferenceEquals(session.CurrentActor, master))
        {
            GD.Print($"[CombatSmoke] the familiar's master does not act first ({session.CurrentActor?.Name}); command flow skipped");
            return;
        }
        var exec = session.PlayerActions;
        var command = exec.GetSkillEntries(master).FirstOrDefault(e => e.ActionId.EndsWith("command:" + CommandCompanionAction.CommandMinionId));
        Check("the menu offers Command a Minion", command is { Castable: true });
        if (command == null) return;

        controller.BeginSkill(command.ActionId);
        controller.TileClicked(familiar.GridPosition);
        await WaitFor(() => !controller.Busy && controller.DirectingCompanion);
        Check("Command a Minion hands the menu to the familiar", ReferenceEquals(controller.ActingCreature, familiar));
        int actions = familiar.Actions?.TotalActionsRemaining ?? 0;
        Check($"the commanded familiar has actions ({actions})", actions > 0);
        if (!controller.DirectingCompanion) return;

        var start = familiar.GridPosition;
        // One action's move, so the familiar keeps an action and the way back is a menu pick.
        var dest = exec.GetMovePlan(familiar).Options.Where(o => o.Value.Actions == 1).Select(o => o.Key)
            .OrderByDescending(t => System.Math.Abs(t.x - start.x) + System.Math.Abs(t.y - start.y)).FirstOrDefault();
        controller.BeginMove();
        controller.TileClicked(dest);
        await WaitFor(() => !controller.Busy && familiar.GridPosition != start);
        Check($"the familiar moves with the Move command ({start.x},{start.y} -> {familiar.GridPosition.x},{familiar.GridPosition.y})",
            familiar.GridPosition != start && (familiar.Actions?.TotalActionsRemaining ?? 0) < actions);
        Check("the familiar keeps the menu while it has an action", controller.DirectingCompanion);
        await WaitSeconds(SettleSeconds);
        Check("the familiar command capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);

        if (controller.DirectingCompanion)
        {
            var back = exec.GetSkillEntries(familiar).FirstOrDefault(e => e.ActionId.Contains("release:"));
            Check($"the familiar's menu offers the way back ({back?.Name})", back != null);
            if (back != null) controller.BeginSkill(back.ActionId);
            await WaitFor(() => !controller.Busy && !controller.DirectingCompanion);
        }
        Check("the menu returns to the master", ReferenceEquals(controller.ActingCreature, master));
        master.Actions?.RefillActions();
        controller.RefreshState();
    }

    private async Task CaptureAura(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        var bridge = session.SpellZones;
        Check("the zone bridge is attached for the aura", bridge != null);
        if (bridge == null) return;
        var aura = SpellAuras.Create(new SpellAuraRequest
        {
            Definition = new SpellAuraDefinition { Key = "smoke-aura", Name = "Smoke Aura", SizeFeet = 10, Disposition = SpellZoneDisposition.Helpful },
            Caster = hero, Registry = bridge.Registry, Rank = 1, DC = 15, UseSpellDuration = false, SaveOnStart = false,
        });
        await WaitSeconds(SettleSeconds);
        int fields = scene.RuleViews?.Auras?.FieldCount ?? 0;
        Check($"the board draws the aura ({fields})", fields == 1);
        Check("a 10-foot aura covers no square further than that", scene.RuleViews!.Auras!.TilesOf("helpful").Count is > 1 and <= 21);
        Check("the aura capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
        aura.End();
        await WaitSeconds(SettleSeconds);
        Check("the aura goes when it ends", (scene.RuleViews?.Auras?.FieldCount ?? 0) == 0);
    }
}
