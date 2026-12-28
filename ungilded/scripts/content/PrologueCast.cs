using System;
using System.Collections.Generic;
using PF2e.CharacterComponents;
using PF2e.Classes;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Import;
using PF2e.RuleEvents;
using Ungilded.Characters;
using Ungilded.Presets;
using Ungilded.Rules;

namespace Ungilded.Content;

/// <summary>
/// The two Prologue pregens (spec section 4), level 1 only. The Player is a Guard Fighter with a
/// longsword, scale mail and a steel shield, and a torch in the pack. The Friend is a Criminal Alchemist (Bomber) with a
/// dagger, leather armour, Sneak Attack 1d6, and the versatile vials and lesser acid flasks of her
/// daily preparations. Both are Skilled Humans. Requires GameDataLoader (equipment comes from
/// the packs).
/// </summary>
public static class PrologueCast
{
    public const string PlayerId = "player";
    public const string FriendId = "friend";
    public const string PlayerName = "The Player";
    public const string FriendName = "The Friend";
    public const int Level = 1;
    public const int FriendSneakAttackDie = 6;

    /// <summary>The formula the Friend makes with Advanced Alchemy each morning.</summary>
    public const string FriendDailyFormula = AlchemicalItems.AcidFlaskLesserId;

    /// <summary>General Training takes Intimidating Prowess when the Player qualifies and
    /// Intimidating Glare otherwise. At level 1 the Player does not qualify.</summary>
    public static PF2eCharacter BuildPlayer(int teamId = 1)
    {
        var generalPick = PrologueOrigins.IntimidatingProwess();
        var player = Assemble(new HeroSpec
        {
            Id = PlayerId,
            Name = PlayerName,
            TeamId = teamId,
            Class = PresetClasses.BuildFighter(),
            Background = PrologueOrigins.Guard(),
            Boosts = new[]
            {
                // ancestry, background, four free, class key
                AbilityScore.Strength, AbilityScore.Charisma,
                AbilityScore.Strength, AbilityScore.Charisma,
                AbilityScore.Strength, AbilityScore.Constitution, AbilityScore.Dexterity, AbilityScore.Charisma,
                AbilityScore.Strength,
            },
            MainHand = Weapon("longsword"),
            ArmorSlug = "scale-mail",
            ShieldSlug = "steel-shield",
            WeaponGroup = WeaponGroup.Sword,
            ChosenSkills = new[] { Skill.Medicine, Skill.Acrobatics, Skill.Survival },
            HeritageSkill = Skill.Society,
            Lores = new[] { PrologueOrigins.WarfareLore },
            Feats = new[] { PrologueOrigins.GeneralTraining(), PrologueOrigins.SuddenCharge() },
            // Prerequisites read skills, so the pick is checked once skills are trained.
            GeneralFeat = c => generalPick.MeetsPrerequisites(c) ? generalPick : PrologueOrigins.IntimidatingGlare(),
        });
        HealersToolkit.Give(player);
        // Sword and shield fill both hands, so the torch stays in the pack and no hand or roll changes.
        player.Equipment.CarryItem(LightItems.Create(LightItems.TorchId));
        return player;
    }

    /// <summary>The Friend after her daily preparations (<see cref="PrepareFriendDay"/>).</summary>
    public static PF2eCharacter BuildFriend(int teamId = 1)
    {
        var character = Assemble(new HeroSpec
        {
            Id = FriendId,
            Name = FriendName,
            TeamId = teamId,
            Class = AlchemistClass.BuildBomber(),
            Background = PrologueOrigins.Criminal(),
            Boosts = new[]
            {
                AbilityScore.Intelligence, AbilityScore.Dexterity,
                AbilityScore.Dexterity, AbilityScore.Intelligence,
                AbilityScore.Intelligence, AbilityScore.Dexterity, AbilityScore.Wisdom, AbilityScore.Constitution,
                AbilityScore.Intelligence,
            },
            MainHand = Weapon("dagger"),
            ArmorSlug = "leather-armor",
            WeaponGroup = WeaponGroup.Knife,
            // 3 + Int 4 class skill choices.
            ChosenSkills = new[]
            {
                Skill.Medicine, Skill.Nature, Skill.Acrobatics, Skill.Arcana,
                Skill.Deception, Skill.Intimidation, Skill.Society,
            },
            HeritageSkill = Skill.Survival,
            Lores = new[] { PrologueOrigins.AlchemyLore },
            Feats = new[] { PrologueOrigins.GeneralTraining(), PrologueOrigins.SneakAttack(FriendSneakAttackDie) },
            GeneralFeat = _ => PrologueOrigins.IncredibleInitiative(),
            FormulaBook = AlchemistClass.CreateFormulaBook(
                AlchemicalItems.AcidFlaskLesserId,
                AlchemicalItems.AlchemistsFireLesserId,
                AlchemicalItems.BottledLightningLesserId,
                AlchemicalItems.FrostVialLesserId,
                AlchemicalItems.ElixirOfLifeMinorId),
        });
        HealersToolkit.Give(character);
        PrepareFriendDay(character);
        return character;
    }

    /// <summary>
    /// The Friend's daily preparations (Player Core 2, house rule 2026-10-23): versatile vials up to
    /// 2 + Int, and Advanced Alchemy fills its whole batch (4 + Int) with lesser acid flasks. Every
    /// item is infused; the previous day's are destroyed first.
    /// </summary>
    public static AlchemistPreparationResult PrepareFriendDay(ICharacter friend)
    {
        int batch = AlchemistDailyPreparation.GetAdvancedAlchemyLimit(friend);
        var formulas = new string[batch];
        Array.Fill(formulas, FriendDailyFormula);
        return AlchemistDailyPreparation.Prepare(friend, formulas);
    }

    /// <summary>Base 10 plus 2 per boost, 1 per boost once a score is 18 or more (Player Core).</summary>
    public static int ScoreFor(AbilityScore ability, IReadOnlyList<AbilityScore> boosts)
    {
        int score = 10;
        foreach (var boost in boosts)
            if (boost == ability) score += score >= 18 ? 1 : 2;
        return score;
    }

    private sealed class HeroSpec
    {
        public string Id = "";
        public string Name = "";
        public int TeamId = 1;
        public ClassDefinition Class = null!;
        public BackgroundDefinition Background = null!;
        public AbilityScore[] Boosts = Array.Empty<AbilityScore>();
        public WeaponDefinition? MainHand;
        public string? ArmorSlug;
        public string? ShieldSlug;
        public WeaponGroup WeaponGroup;
        public Skill[] ChosenSkills = Array.Empty<Skill>();
        public Skill HeritageSkill;
        public string[] Lores = Array.Empty<string>();
        public CharacterFeature[] Feats = Array.Empty<CharacterFeature>();
        public Func<PF2eCharacter, CharacterFeature> GeneralFeat = null!;
        public FormulaBook? FormulaBook;
    }

    /// <summary>The PresetCharacters chassis order: stats, components, defenses and health,
    /// equipment, conditions, dying, skills, features, then health again for feature HP.</summary>
    private static PF2eCharacter Assemble(HeroSpec spec)
    {
        var ancestry = PrologueOrigins.Human();
        var character = CharacterFactory.Build(new CharacterBuildSpec
        {
            Id = spec.Id,
            Name = spec.Name,
            TeamId = spec.TeamId,
            Class = spec.Class,
            Ancestry = ancestry,
            Heritage = PrologueOrigins.SkilledHuman(),
            Background = spec.Background,
            Strength = ScoreFor(AbilityScore.Strength, spec.Boosts),
            Dexterity = ScoreFor(AbilityScore.Dexterity, spec.Boosts),
            Constitution = ScoreFor(AbilityScore.Constitution, spec.Boosts),
            Intelligence = ScoreFor(AbilityScore.Intelligence, spec.Boosts),
            Wisdom = ScoreFor(AbilityScore.Wisdom, spec.Boosts),
            Charisma = ScoreFor(AbilityScore.Charisma, spec.Boosts),
            BaseSpeedInFeet = ancestry.BaseSpeedInFeet,
            BuildChoices = new CharacterBuildChoices
            {
                ChosenWeaponGroup = spec.WeaponGroup,
                ChosenHeritageSkill = spec.HeritageSkill,
                FormulaBook = spec.FormulaBook,
            },
            MainHand = spec.MainHand,
            Armor = spec.ArmorSlug != null ? Equipment(spec.ArmorSlug).ToArmorDefinition() : null,
            Shield = spec.ShieldSlug != null ? Equipment(spec.ShieldSlug).ToShieldDefinition() : null,
            TrainedSkills = spec.ChosenSkills,
            TrainedLores = spec.Lores,
            ChooseFeats = c => ChooseFeats(spec, c),
        });

        character.Health.Initialize();
        character.Actions.RefillActions();
        return character;
    }

    private static IEnumerable<CharacterFeature> ChooseFeats(HeroSpec spec, PF2eCharacter character)
    {
        foreach (var feat in spec.Feats) yield return feat;
        yield return spec.GeneralFeat(character);
    }

    private static WeaponDefinition Weapon(string slug) => Equipment(slug).ToWeaponDefinition();

    private static ImportedEquipment Equipment(string slug) => GameDataLoader.FindEquipment(slug)
        ?? throw new InvalidOperationException($"[PrologueCast] Pack item '{slug}' not found. Load GameDataLoader first.");
}
