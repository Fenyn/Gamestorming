using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Data;

namespace Ungilded.Dev;

public partial class ForecastSpike
{
    private const string UnderhandedAssault = "underhanded-assault";
    private const string TripId = "trip";
    private const string Fear = "fear";
    private const string SpellAttackId = PresetSpells.TelekineticProjectileId;
    private const string AreaSpellId = PresetSpells.BreatheFireId;

    private async Task StrikeCase(CombatScene scene, ICharacter hero, ICharacter rat, string id, bool masked)
    {
        var exec = scene.Session!.PlayerActions;
        var shown = await Aim(scene, hero, rat, () => scene.Controller!.BeginStrike());
        var data = exec.GetAttackPreview(hero, rat);
        Check($"{id}: the card shows a Strike forecast", shown != null && data != null);
        if (shown != null && data != null)
        {
            var step = shown.Deciding!;
            CheckCard(scene, id, shown);
            Check($"{id}: the row names the effective AC for the tutorial tip ({step.DefenceText})",
                step.DefenceText == $"vs AC {(masked ? BestiaryGate.Hidden : data.TargetAC.ToString())}");
            if (masked)
                Check($"{id}: the masked row hides the chance and the strip, and the damage stays", step.Chance == null && step.Bands == null
                    && shown.Result?.DamageMin == data.DamageMin && shown.Result.DamageMax == data.DamageMax);
            else
            {
                Check($"{id}: the chance is Core's success or better ({ForecastProbe.Chance(step)} vs {data.Degrees.SuccessOrBetter})",
                    step.Chance is { } c && Mathf.Abs(c - data.Degrees.SuccessOrBetter) < 0.01f);
                Check($"{id}: a Strike's crit failure folds into the miss", step.Bands!.CritFailure == 0);
                Check($"{id}: the hover's d20 face is Core's ({step.Ledger.NeedFace} vs {data.SuccessFace})", step.Ledger.NeedFace == data.SuccessFace);
                Check($"{id}: the ghost spans the hit's damage after defences ({shown.Hp?.Min}-{shown.Hp?.Max} vs {data.DamageAfterDefences})",
                    shown.Hp is { } hp && hp.Min == data.DamageAfterDefences.Min && hp.Max == data.DamageAfterDefences.Max);
                Check($"{id}: the damage hover lists the crit range ({string.Join(", ", ForecastProbe.PartTexts(shown))})",
                    shown.Result?.Parts.Any(p => p.Label == "Crit") == true);
            }
            await CheckPopups(scene, hero, rat, id, shown);
        }
        await EndAim(scene);
    }

    /// <summary>A second Strike this turn against a rat in standard cover, lit so no flat check applies.</summary>
    private async Task MapCoverCase(CombatScene scene, ICharacter hero, ICharacter rat)
    {
        const string id = "6_strike_map_cover";
        var session = scene.Session!;
        var spatial = session.Runtime!.Spatial;
        var cover = spatial.GetTileCover;
        var positional = spatial.GetPositionalCover;
        int attacks = hero.Combat?.AttacksMadeThisTurn ?? 0;
        var torch = Light(session, rat);
        session.PlayerActions.Run(() => hero.Combat?.SetAttackCount(1));
        spatial.GetTileCover = (_, _, _) => CoverLevel.Standard;
        spatial.GetPositionalCover = (_, _) => CoverLevel.Standard;
        try
        {
            await WaitSeconds(SettleSeconds);
            var shown = await Aim(scene, hero, rat, () => scene.Controller!.BeginStrike());
            Check($"{id}: the card shows a Strike forecast", shown != null);
            if (shown != null)
            {
                CheckCard(scene, id, shown);
                var texts = shown.Warnings.Select(w => w.Text).ToList();
                Check($"{id}: the warnings read MAP -5 and Cover -2 from the typed fields ({string.Join(", ", texts)})",
                    texts.Contains("MAP -5") && texts.Contains("Cover -2") && shown.Warnings.All(w => w.Hover.Length > 0));
                await CheckPopups(scene, hero, rat, id, shown);
            }
            await EndAim(scene);
        }
        finally
        {
            spatial.GetTileCover = cover;
            spatial.GetPositionalCover = positional;
            session.PlayerActions.Run(() => hero.Combat?.SetAttackCount(attacks));
            if (torch != null) session.Lighting?.Remove(torch);
        }
    }

    private async Task TripCase(CombatScene scene, ICharacter hero, ICharacter rat)
    {
        const string id = "5_trip";
        var session = scene.Session!;
        var exec = session.PlayerActions;
        exec.Run(() => hero.Skills.SetProficiency(Skill.Athletics, ProficiencyLevel.Trained));
        var torch = Light(session, rat);
        try
        {
            await WaitSeconds(SettleSeconds);
            var shown = await Aim(scene, hero, rat, () => scene.Controller!.BeginSkill(TripId));
            var skill = SkillActions.ResolveOwnedAction(hero, TripId) as SkillActionBase;
            var check = skill == null ? null : exec.Query(() => CombatPreviewCalculator.CalculateSkillCheckPreview(hero, rat, skill));
            Check($"{id}: the card shows the Trip forecast", shown != null && check != null);
            if (shown != null && check != null)
            {
                CheckCard(scene, id, shown);
                Check($"{id}: the chance is Core's success chance ({ForecastProbe.Chance(shown.Deciding)} vs {check.SuccessChance})",
                    shown.Deciding?.Chance is { } c && Mathf.Abs(c - check.SuccessChance) < 0.01f);
                var effects = shown.Result?.PerDegree;
                Check($"{id}: each degree reads Core's Trip effects ({string.Join(" / ", effects?.Select(e => e?.Full ?? "-") ?? new string[0])})",
                    effects?[0]?.Full == "You: Prone" && effects[1] == null && effects[2]?.Full == "Prone"
                    && effects[3]?.Full.StartsWith("Prone, ") == true && shown.Result!.Effect == "Prone");
                await CheckPopups(scene, hero, rat, id, shown);
            }
            await EndAim(scene);
        }
        finally { if (torch != null) session.Lighting?.Remove(torch); }
    }

    private async Task FearCase(CombatScene scene, PF2eCharacter hero, ICharacter rat)
    {
        const string id = "3_fear";
        var exec = scene.Session!.PlayerActions;
        var spell = PF2e.Spellcasting.Catalog.SpellCatalog.Create(Fear);
        var frightened = ConditionDatabase.Instance.GetCondition(Condition.Frightened);
        exec.Run(() => rat.Conditions.AddCondition(frightened, 1));
        try
        {
            await ForecastHarness.WithLentSpell(exec, hero, spell, async () =>
            {
                var shown = await Aim(scene, hero, rat, () => scene.Controller!.BeginSpell(Fear, -1));
                var save = exec.Query(() => CombatPreviewCalculator.CalculateSavePreview(hero, rat, spell));
                Check($"{id}: the card shows a save forecast", shown != null);
                if (shown != null)
                {
                    CheckCard(scene, id, shown);
                    Check($"{id}: the chance is Core's chance the rat fails ({ForecastProbe.Chance(shown.Deciding)} vs {save.TargetFailChance})",
                        shown.Deciding?.Chance is { } c && Mathf.Abs(c - save.TargetFailChance) < 0.01f);
                    var effects = shown.Result?.PerDegree;
                    Check($"{id}: each degree reads Core's Fear effects, less the Frightened 1 the rat has ({string.Join(" / ", effects?.Select(e => e?.Full ?? "-") ?? new string[0])})",
                        effects?[0]?.Full == "Frightened 3, Fleeing" && effects[1]?.Full == "Frightened 2" && effects[2] == null && effects[3] == null);
                    await CheckPopups(scene, hero, rat, id, shown);
                }
                await EndAim(scene);
            });
        }
        finally { exec.Run(() => rat.Conditions.RemoveCondition(frightened)); }
    }

    private async Task BombCase(CombatScene scene, ICharacter hero, ICharacter rat)
    {
        const string id = "8_bomb";
        var exec = scene.Session!.PlayerActions;
        var flask = AlchemicalItems.AcidFlaskLesser();
        int had = hero.Equipment.Consumables.GetCount(AlchemicalItems.AcidFlaskLesserId);
        exec.Run(() => hero.Equipment.Consumables.Add(AlchemicalItems.AcidFlaskLesserId));
        try
        {
            var shown = await Aim(scene, hero, rat, () => scene.Controller!.BeginSkill(BombActions.IdFor(flask)));
            Check($"{id}: the card shows the bomb forecast ({ForecastProbe.Describe(shown)})",
                shown != null && shown.Deciding?.Ledger.Side == RollSide.Attack && shown.Result?.DamageMax > 0);
            if (shown != null)
            {
                CheckCard(scene, id, shown);
                Check($"{id}: the bomb previews the HP it takes", shown.Hp is { Healing: false, Max: > 0 });
                await CheckPopups(scene, hero, rat, id, shown);
            }
            await EndAim(scene);
        }
        finally { exec.Run(() => hero.Equipment.Consumables.SetCount(AlchemicalItems.AcidFlaskLesserId, had)); }
    }

    private async Task SpellAttackCase(CombatScene scene, PF2eCharacter hero, ICharacter rat)
    {
        const string id = "9_spell_attack";
        var exec = scene.Session!.PlayerActions;
        var spell = PresetSpells.Get(SpellAttackId)!;
        await ForecastHarness.WithLentSpell(exec, hero, spell, async () =>
        {
            var shown = await Aim(scene, hero, rat, () => scene.Controller!.BeginSpell(SpellAttackId, -1));
            var data = exec.Query(() => CombatPreviewCalculator.CalculateSpellAttackPreview(hero, rat, spell));
            Check($"{id}: the card shows the spell attack ({ForecastProbe.Describe(shown)})",
                shown != null && shown.Action == spell.ActionName && shown.Deciding?.Ledger.Side == RollSide.Attack);
            if (shown != null)
            {
                CheckCard(scene, id, shown);
                Check($"{id}: the chance is Core's ({ForecastProbe.Chance(shown.Deciding)} vs {data.Degrees.SuccessOrBetter})",
                    shown.Deciding?.Chance is { } c && Mathf.Abs(c - data.Degrees.SuccessOrBetter) < 0.01f);
                await CheckPopups(scene, hero, rat, id, shown);
            }
            await EndAim(scene);
        });
    }

    /// <summary>The hero heals the ally after the ally takes a wound, so the ghost shows HP to gain.</summary>
    private async Task HealCase(CombatScene scene, PF2eCharacter hero, ICharacter ally)
    {
        const string id = "10_heal";
        var exec = scene.Session!.PlayerActions;
        var spell = PresetSpells.Get(PresetSpells.HealId)!;
        int hp = ally.Health!.CurrentHP;
        exec.Run(() => ally.Health.SetCurrentHP(System.Math.Max(1, hp / 2)));
        scene.UnitVisual(ally)?.UpdateHealthBar(instant: true);
        try
        {
            await ForecastHarness.WithLentSpell(exec, hero, spell, async () =>
            {
                Forecast? shown = null;
                foreach (int variant in new[] { -1, 0, 1 })
                {
                    shown = await Aim(scene, hero, ally, () => scene.Controller!.BeginSpell(PresetSpells.HealId, variant));
                    if (shown != null) break;
                    await EndAim(scene);
                }
                Check($"{id}: the card shows the heal ({ForecastProbe.Describe(shown)})",
                    shown != null && shown.Rolls.Count == 0 && shown.Result?.RestCaption == ForecastBuilder.HealingCaption);
                if (shown != null)
                {
                    CheckCard(scene, id, shown);
                    Check($"{id}: the ghost previews the HP the ally gains ({shown.Hp?.Hp}/{shown.Hp?.MaxHp} +{shown.Hp?.Min}-{shown.Hp?.Max})",
                        shown.Hp is { Healing: true, Max: > 0 } gain && gain.Hp < gain.MaxHp);
                    await CheckPopups(scene, hero, ally, id, shown);
                }
                await EndAim(scene);
            });
        }
        finally
        {
            exec.Run(() => ally.Health.SetCurrentHP(hp));
            scene.UnitVisual(ally)?.UpdateHealthBar(instant: true);
        }
    }

    private async Task AreaCase(CombatScene scene, PF2eCharacter hero, ICharacter rat)
    {
        const string id = "11_area";
        var exec = scene.Session!.PlayerActions;
        var spell = PresetSpells.Get(AreaSpellId)!;
        await ForecastHarness.WithLentSpell(exec, hero, spell, async () =>
        {
            var shown = await Aim(scene, hero, rat, () => scene.Controller!.BeginSpell(AreaSpellId, -1));
            Check($"{id}: the card shows the area spell on the hovered creature ({ForecastProbe.Describe(shown)}, +{shown?.OtherTargets})",
                shown != null && shown.Deciding?.Ledger.Side == RollSide.Save && shown.Target == rat.Name);
            if (shown != null)
            {
                CheckCard(scene, id, shown);
                await CheckPopups(scene, hero, rat, id, shown);
            }
            await EndAim(scene);
        });
    }

    private async Task UnderhandedCase(CombatScene scene, ICharacter hero, ICharacter ally, ICharacter rat)
    {
        const string id = "2_underhanded";
        var session = scene.Session!;
        var exec = session.PlayerActions;
        exec.Run(() =>
        {
            hero.Skills.SetProficiency(Skill.Stealth, ProficiencyLevel.Trained);
            if (SkillActions.ResolveOwnedAction(hero, UnderhandedAssault) == null)
                hero.Features.GrantFeature(RogueFeatCatalog.Create(UnderhandedAssault));
        });
        var spatial = session.Runtime!.Spatial;
        var cover = spatial.GetTileCover;
        spatial.GetTileCover = (_, _, _) => CoverLevel.Standard;
        try
        {
            Check($"{id}: the hero can stand where Underhanded Assault reaches the rat",
                exec.Query(() => ForecastHarness.PlaceForAssault(scene, hero, ally, rat, UnderhandedAssault)));
            var shown = await Aim(scene, hero, rat, () => scene.Controller!.BeginSkill(UnderhandedAssault));
            Check($"{id}: the forecast has a Sneak row and a Strike row ({ForecastProbe.Describe(shown)})", shown?.Rolls.Count == 2);
            if (shown is { Rolls.Count: 2 })
            {
                CheckCard(scene, id, shown);
                var (sneak, strike) = (shown.Rolls[0], shown.Rolls[1]);
                float? conditional = strike.Ledger.Gate?.ConditionalChance;
                Check($"{id}: the Strike row is Sneak x Strike-if-Sneak ({sneak.Chance} x {conditional} = {strike.Chance})",
                    strike.Chance is { } s && sneak.Chance is { } k && conditional is { } h && System.Math.Abs(s - k * h / 100f) < 0.01f);
                Check($"{id}: the Strike row reads 'then Strike' and waits on the Sneak", strike.Label == "then Strike" && strike.GatedBy == "Sneak");
                await CheckPopups(scene, hero, rat, id, shown);
            }
            await EndAim(scene);
        }
        finally
        {
            spatial.GetTileCover = cover;
            exec.Run(() => StealthRules.Reveal(hero));
        }
    }

    /// <summary>A torch on the rat's square, so the token and its HP bar show and no flat check applies.</summary>
    private static LightSource? Light(CombatSession session, ICharacter rat)
    {
        var torch = LightSource.Torch();
        torch.Tile = rat.GridPosition;
        return session.Lighting?.Add(torch);
    }
}
