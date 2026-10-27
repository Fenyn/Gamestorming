using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Import;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRogueLevelTwoCommands()
    {
        foreach (string id in new[] { "brutal-beating", "distracting-feint", "unbalancing-blow", "mobility", "quick-draw", "strong-arm", "clever-gambit", "minor-magic", "underhanded-assault", "fanes-fourberie" })
        {
            var option = FreeplayOptions.Find(id);
            Check($"{id}: source-level native Rogue implementation", option.Level == 2 && option.Factory().GetType().Assembly == typeof(BaseAction).Assembly);
            Check($"{id}: granted commands are cataloged", option.Factory().GrantedActions.All(action => SkillActionCatalog.IdForGrantedAction(action) != null));
        }
        foreach (string racket in FreeplayRackets.Available)
        {
            var build = new FreeplayBuild { HeroId = "elara", Racket = racket };
            var rogue = PresetCharacters.BuildFreeplay(build, 2);
            var eligible = FreeplayOptions.Eligible(build, new(2, FreeplayOptions.Class), rogue).Select(option => option.Id).ToArray();
            Check($"{racket}: only its own racket feats qualify", eligible.Contains("brutal-beating") == (racket == "ruffian")
                && eligible.Contains("distracting-feint") == (racket == "scoundrel") && eligible.Contains("unbalancing-blow") == (racket == "thief")
                && eligible.Contains("clever-gambit") == (racket == "mastermind"));
            Check($"{racket}: skill choices exclude auto-trained skills", System.Enum.GetValues<Skill>().Count(skill => rogue.Skills.GetProficiency(skill) >= ProficiencyLevel.Trained)
                == rogue.Stats.CharacterClass.AutoTrainedSkills.Count + rogue.Stats.CharacterClass.AdditionalSkillChoices + rogue.Stats.GetAbilityModifier(AbilityScore.Intelligence));
            Check($"{racket}: medium armor proficiency follows the racket", rogue.Stats.CharacterClass.MediumArmorProficiency == (racket == "ruffian" ? ProficiencyLevel.Trained : ProficiencyLevel.Untrained));
            var saved = System.Text.Json.JsonSerializer.Deserialize<FreeplayBuild>(System.Text.Json.JsonSerializer.Serialize(build.Copy()))!;
            Check($"{racket}: selection survives build copy and save", saved.Racket == racket);
        }
        foreach (var skill in FreeplayRackets.KnowledgeSkills)
        {
            var build = new FreeplayBuild { HeroId = "elara", Racket = "mastermind", MastermindSkill = skill };
            var rogue = PresetCharacters.BuildFreeplay(build, 2);
            var saved = System.Text.Json.JsonSerializer.Deserialize<FreeplayBuild>(System.Text.Json.JsonSerializer.Serialize(build.Copy()))!;
            Check($"Mastermind: {skill} is trained alongside Society", rogue.Skills.GetProficiency(skill) >= ProficiencyLevel.Trained
                && rogue.Skills.GetProficiency(Skill.Society) >= ProficiencyLevel.Trained
                && rogue.Features.ActiveFeatures.OfType<MastermindRacketFeature>().Any());
            Check($"Mastermind: {skill} survives build copy and save", saved.MastermindSkill == skill);
        }
        var quick = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara", OffHand = "", Picks = [new(2, FreeplayOptions.Class, "quick-draw")] }, 2);
        var axe = new WeaponInstance(GameDataLoader.FindEquipment("battle-axe").ToWeaponDefinition()); quick.Equipment.CarryItem(axe);
        using (var arena = new Arena())
        {
            arena.Register(quick); arena.Grid.PlaceCreature(quick, new PF2e.Vector2Int(2, 1));
            Check("Quick Draw appears with an owned weapon and free hand", arena.Executor.GetSkillEntries(quick).Any(entry => entry.ActionId == "quick-draw" && entry.Castable));
            arena.Runtime.Random.EnqueueD20(20);
            Check("Quick Draw executes through the host with one action payment", await arena.Executor.ExecuteSkillAction(quick, "quick-draw", arena.Target.GridPosition) == ActionExecutionResult.Completed
                && quick.Actions.TotalActionsRemaining == 2 && quick.Combat.AttacksMadeThisTurn == 1 && quick.Equipment.OffHandWeapon == axe);
        }
    }
}
