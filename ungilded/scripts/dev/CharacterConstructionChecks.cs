using System;
using System.Linq;
using PF2e.CharacterComponents;
using PF2e.Classes;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Characters;
using Ungilded.Content;
using Ungilded.Presets;

namespace Ungilded.Dev;

/// <summary>Construction contracts recorded before the shared factory extraction.</summary>
internal static class CharacterConstructionChecks
{
    public static void Run(Action<string, bool> check)
    {
        var player = PrologueCast.BuildPlayer(teamId: 7);
        var friend = PrologueCast.BuildFriend(teamId: 7);
        CheckBody(player, 19, 17, check);
        CheckBody(friend, 17, 17, check);
        check("Prologue preserves authored identity and team",
            player.Name == PrologueCast.PlayerName && friend.Name == PrologueCast.FriendName
            && player.TeamId == 7 && friend.TeamId == 7);
        check("Prologue preserves ancestry, heritage and background",
            player.Stats.Ancestry?.AncestryName == "Human"
            && friend.Stats.Heritage?.HeritageName == "Skilled Human"
            && player.Stats.Background?.BackgroundName == "Guard"
            && friend.Stats.Background?.BackgroundName == "Criminal");
        check("Prologue skill choices and background training precede feat choice",
            player.Skills.GetProficiency(Skill.Intimidation) == ProficiencyLevel.Trained
            && player.Skills.GetProficiency(Skill.Medicine) == ProficiencyLevel.Trained
            && player.Skills.GetSpecificLoreProficiency(PrologueOrigins.WarfareLore) == ProficiencyLevel.Trained
            && player.Features.GetFeatureById(PrologueOrigins.IntimidatingGlareId) != null
            && player.Features.GetFeatureById(PrologueOrigins.IntimidatingProwessId) == null);
        check("Prologue heritage trains one more skill for both characters",
            player.Skills.GetProficiency(Skill.Society) == ProficiencyLevel.Trained
            && friend.Skills.GetProficiency(Skill.Survival) == ProficiencyLevel.Trained);
        check("Friend keeps daily alchemy after construction",
            friend.Equipment.Consumables.GetCount(AlchemicalItems.AcidFlaskLesserId) == 8
            && AlchemistDailyPreparation.GetVersatileVialCount(friend) == 6);
        PrologueCast.PrepareFriendDay(friend);
        check("Repeated daily preparation replaces the batch",
            friend.Equipment.Consumables.GetCount(AlchemicalItems.AcidFlaskLesserId) == 8);

        foreach (int level in new[] { 1, 5 })
        {
            var fighter = PresetCharacters.BuildPlayer(level);
            var recruit = PresetCharacters.BuildRecruit(level);
            var rogue = PresetCharacters.BuildElara(level);
            var cleric = PresetCharacters.BuildTharr(level);
            var wizard = PresetCharacters.BuildFenwick(level);
            CheckBody(fighter, level == 1 ? 20 : 73, level == 1 ? 18 : 22, check);
            CheckBody(recruit, level == 1 ? 20 : 73, level == 1 ? 18 : 22, check);
            CheckBody(rogue, level == 1 ? 17 : 58, level == 1 ? 18 : 22, check);
            CheckBody(cleric, level == 1 ? 18 : 63, level == 1 ? 18 : 22, check);
            CheckBody(wizard, level == 1 ? 15 : 48, level == 1 ? 15 : 19, check);
            check($"L{level} presets retain their origin-free content",
                fighter.Stats.Ancestry == null && fighter.Stats.Heritage == null && fighter.Stats.Background == null);
            check($"L{level} equipment supports shield, no shield, dual wield and no armor",
                fighter.Equipment.EquippedShield != null && recruit.Equipment.EquippedShield == null
                && rogue.Equipment.MainHandWeapon?.WeaponDef?.ItemName == "Rapier"
                && rogue.Equipment.OffHandWeapon?.WeaponDef?.ItemName == "Shortsword"
                && wizard.Equipment.WornArmorDef == null);
            check($"L{level} noncasters remain noncasters", fighter.Spellcasting == null && rogue.Spellcasting == null);
            check($"L{level} caster components exist before school and font grants",
                wizard.Spellcasting.GetSchoolBonusSlots(1) == 1
                && wizard.Spellcasting.CurrentFocusPoints == 1
                && cleric.Spellcasting.DivineFont.CurrentSlots == (level == 1 ? 4 : 5));
            check($"L{level} caster daily loadout follows final slot layout",
                wizard.Spellcasting.HighestSlotRank == (level == 1 ? 1 : 3)
                && cleric.Spellcasting.HighestSlotRank == (level == 1 ? 1 : 3)
                && wizard.Spellcasting.LeveledSpells.Count > 0 && cleric.Spellcasting.LeveledSpells.Count > 0
                && Enumerable.Range(1, 3).All(rank => wizard.Spellcasting.GetCurrentSlots(rank) == wizard.Spellcasting.GetMaxSlots(rank)));
            if (level == 5)
                check("Level-up replay grants archetype and class choices",
                    fighter.Features.GetFeatureById("bastion-dedication") != null
                    && rogue.Features.GetFeatureById("dual-weapon-warrior-dedication") != null
                    && cleric.Features.GetFeatureById("healing-hands") != null
                    && wizard.Features.GetFeatureById("medic-dedication") != null);
        }

        var growing = PresetCharacters.BuildPlayer(1);
        growing.Health.SetCurrentHP(growing.Health.MaxHP - 4);
        PresetCharacters.LevelUpInPlace(growing, 5);
        check("In-place level growth recalculates HP and preserves damage",
            growing.Stats.Level == 5 && growing.Health.MaxHP == 73 && growing.Health.CurrentHP == 69
            && growing.Features.GetFeatureById("bastion-dedication") != null);
        var duplicate = PrologueCast.BuildPlayer();
        player.Health.SetCurrentHP(1);
        check("Constructed characters own independent mutable components",
            duplicate.Health.CurrentHP == 19
            && !ReferenceEquals(duplicate.Modifiers, player.Modifiers)
            && !ReferenceEquals(duplicate.RuleEvents, player.RuleEvents)
            && !ReferenceEquals(duplicate.Features, player.Features));
        check("Preset levels below one remain clamped", PresetCharacters.BuildPlayer(0).Stats.Level == 1);
        bool rejectsMissingClass = false;
        try { CharacterFactory.Build(new CharacterBuildSpec()); }
        catch (ArgumentNullException) { rejectsMissingClass = true; }
        check("Factory rejects a missing class before assembly", rejectsMissingClass);
    }

    private static void CheckBody(PF2eCharacter character, int hp, int ac, Action<string, bool> check)
    {
        string label = $"{character.Id} L{character.Stats.Level}";
        check($"{label} preserves HP and armor class",
            character.Health.MaxHP == hp && character.Health.CurrentHP == hp && StatsCalculator.CalculateAC(character) == ac);
        check($"{label} has complete PC components",
            ReferenceEquals(character.StatProvider, character.Stats)
            && character.Actions != null && character.Combat != null && character.RuleEvents != null
            && character.DefenseProfile != null && character.CooldownTracker != null
            && character.Appendages != null && character.Conditions != null && character.Skills != null
            && character.Health.DyingSystem != null && character.Health.UsesDyingRules);
        check($"{label} has no duplicate feature grants",
            character.Features.ActiveFeatures.Select(f => f.FeatureId).Distinct().Count() == character.Features.ActiveFeatures.Count);
    }
}
