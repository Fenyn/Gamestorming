using System;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Conditions;
using PF2e.Equipment;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public sealed partial class FreeplayResources
{
    public int Hp { get; set; }
    public int MaxHp { get; set; }
    /// <summary>A dead hero stays dead through a Rebuild and a reload. False in older saves.</summary>
    public bool IsDead { get; set; }
    /// <summary>The familiar's wounds or death. Null without one and in older saves.</summary>
    public PF2e.Companions.CompanionSnapshot? Familiar { get; set; }
    public int ShieldHp { get; set; }
    /// <summary>The shield's maximum HP at the capture; null in older saves.</summary>
    public int? ShieldMaxHp { get; set; }
    public int Focus { get; set; }
    public int Font { get; set; }
    public DivineFontPreparationState? FontPreparation { get; set; }
    public int Potency { get; set; }
    public int Striking { get; set; }
    public int UnarmedPotency { get; set; }
    public StrikingRuneLevel UnarmedStriking { get; set; }
    public string[] UnarmedRunes { get; set; } = [];
    public int? ShieldWeaponPotency { get; set; }
    public int? ShieldWeaponStriking { get; set; }
    public SpellLevelSnapshot[]? Spells { get; set; }
    public ConditionSnapshot[]? Conditions { get; set; }
    public FreeplayWeaponInventory? Weapons { get; set; }
    public Guid CharacterIdentity { get; set; }
    public PoisonBatch? PoisonPreparation { get; set; }
    public PoisonAfflictionSnapshot[] Afflictions { get; set; } = [];
    public DisguiseSnapshot? Disguise { get; set; }
    public WatchYourBackSnapshot[] Watched { get; set; } = [];
    public double RageTemporaryHpRecoverySeconds { get; set; }
    public RageExhaustionSnapshot? RageExhaustion { get; set; }
    public System.Collections.Generic.Dictionary<string, int>? DailyAbilityUses { get; set; }
    public System.Collections.Generic.Dictionary<string, double>? TimedImmunities { get; set; }
    public SuperstitionSnapshot? Superstition { get; set; }
    public Guid[] WitnessedCasters { get; set; } = [];
    public System.Collections.Generic.List<PF2e.Spellcasting.Exploration.ExplorationRecordSnapshot>? ExplorationRecords { get; set; }
    /// <summary>Core live state for what the fields above do not hold: spell effects, lasting spells, compulsions,
    /// spell afflictions, daily repertoire changes and restricted font slots. HP, conditions, slots, focus, font
    /// and shield are left empty because the fields above restore them. Null in older saves.</summary>
    public CharacterLiveState? Lasting { get; set; }
    public bool SpellMaterialsInitialized { get; set; }

    /// <param name="unsavedLogged">Conditions a save already logged as not saved, so each logs once.</param>
    public static FreeplayResources Capture(PF2eCharacter hero, System.Collections.Generic.ISet<string>? unsavedLogged = null)
    {
        var snapshot = PartyMemberSnapshot.CaptureFrom(hero.UniqueId, hero);
        return new()
        {
            Hp = snapshot.CurrentHP, MaxHp = snapshot.MaxHP, IsDead = hero.Health.IsDead, Familiar = snapshot.Companions?.FirstOrDefault(), ShieldHp = snapshot.ShieldHP, ShieldMaxHp = hero.Equipment?.MaxShieldHP,
            SpellMaterialsInitialized = hero.Spellcasting != null,
            Weapons = FreeplayWeaponInventory.Capture(hero),
            CharacterIdentity = PF2e.Utilities.CharacterIdentity.Get(hero), Disguise = DisguiseRules.Capture(hero),
            PoisonPreparation = PoisonRules.CurrentBatch(hero) is { } batch ? new() { Id = batch.Id, Creator = batch.Creator, Expired = batch.Expired } : null,
            Afflictions = PoisonAfflictionRules.Capture(hero),
            Watched = WatchYourBackRules.Capture(hero),
            RageTemporaryHpRecoverySeconds = hero.Combat.Rage.IsActive ? 60 : Math.Max(0, 60 - hero.Combat.Rage.SecondsSinceEnded),
            RageExhaustion = RageExhaustionRules.Capture(hero),
            DailyAbilityUses = hero.CooldownTracker?.CaptureDailyUses(),
            TimedImmunities = TemporaryImmunityRules.Capture(hero),
            Superstition = SuperstitionRules.Capture(hero),
            WitnessedCasters = SpellWitnessRules.Capture(hero),
            ExplorationRecords = PF2e.Spellcasting.Exploration.ExplorationSpells.Capture(hero),
            Lasting = CaptureLasting(hero),
            Focus = snapshot.CurrentFocusPoints, Font = hero.Spellcasting?.DivineFont?.CurrentSlots ?? 0,
            FontPreparation = hero.Spellcasting?.DivineFont?.CapturePreparation(),
            // Every application on its own, kept ones included (frightened, persistent damage, prone, timers), since
            // freeplay passes condition time between fights.
            Spells = snapshot.SpellsByLevel, Conditions = ConditionSnapshots.Capture(hero, unsavedLogged),
            Potency = hero.Equipment.MainHandWeapon?.PotencyBonus ?? 0,
            Striking = (int)(hero.Equipment.MainHandWeapon?.Striking ?? StrikingRuneLevel.None),
            UnarmedPotency = hero.Equipment.UnarmedAttack?.PotencyBonus ?? 0,
            UnarmedStriking = hero.Equipment.UnarmedAttack?.Striking ?? StrikingRuneLevel.None,
            UnarmedRunes = hero.Equipment.UnarmedAttack?.PropertyRunes.Select(rune => rune.ItemId).ToArray() ?? [],
            ShieldWeaponPotency = hero.Equipment.EquippedShield?.WeaponAttachment?.PotencyBonus,
            ShieldWeaponStriking = hero.Equipment.EquippedShield?.WeaponAttachment is { } attachment ? (int)attachment.Striking : null,
        };
    }
    public void Restore(PF2eCharacter hero) => Restore(hero, null);
    /// <param name="sources">Finds a condition's source creature by its identity (the party members rebuilt so far). The
    /// hero itself is always found; a source not found restores as none.</param>
    public void Restore(PF2eCharacter hero, System.Collections.Generic.Dictionary<Guid, PoisonBatch>? batches, bool restoreAfflictions = true,
        Func<Guid, ICharacter?>? sources = null)
    {
        batches ??= new();
        hero.Combat.Rage.RestoreTemporaryHpRecovery(RageTemporaryHpRecoverySeconds);
        hero.CooldownTracker?.RestoreDailyUses(DailyAbilityUses);
        TemporaryImmunityRules.Restore(hero, TimedImmunities);
        SuperstitionRules.Restore(hero, Superstition);
        SpellWitnessRules.Restore(hero, WitnessedCasters);
        PF2e.Spellcasting.Exploration.ExplorationSpells.Restore(hero, ExplorationRecords);
        PF2e.Spellcasting.Catalog.Spells.Expl4.Expl4Upkeep.Rebind(hero);
        if (CharacterIdentity != Guid.Empty) PF2e.Utilities.CharacterIdentity.Restore(hero, CharacterIdentity);
        if (PoisonPreparation != null) PoisonRules.RestoreBatch(hero, new PoisonItemSnapshot { Batch = PoisonPreparation }.RestoreBatch(batches));
        DisguiseRules.Restore(hero, Disguise);
        Weapons?.Restore(hero, batches);
        if (!SpellMaterialsInitialized) Ungilded.Characters.SpellcastingMaterials.Give(hero);
        if (UnarmedPotency > 0 || UnarmedStriking != StrikingRuneLevel.None || UnarmedRunes.Length > 0)
        {
            var unarmed = hero.Equipment.EnsureUnarmedAttack(); unarmed.PotencyBonus = UnarmedPotency; unarmed.Striking = UnarmedStriking;
            unarmed.PropertyRunes.Clear();
            foreach (string id in UnarmedRunes) unarmed.PropertyRunes.Add(PropertyRuneRegistry.CreateDefinition(id)
                ?? throw new InvalidOperationException($"Unknown unarmed rune: {id}"));
        }
        // A shield that grew since the capture keeps the damage it had taken.
        Ungilded.Rules.ClassUpkeep.Refresh(hero);
        Ungilded.Rules.HeroFamiliars.RestoreHealth(hero, Familiar);
        if (hero.Equipment.Shield is { ShieldInstance: { } worn } shieldState)
            shieldState.SetCurrentShieldHP(ShieldHp <= 0 ? 0 : ShieldHp + Math.Max(0, worn.MaxHP - (ShieldMaxHp ?? worn.ShieldDef.MaxHP)));
        if (hero.Equipment.EquippedShield is { } shield)
        {
            if (shield.WeaponAttachment is { } attachment)
            {
                if (ShieldWeaponPotency.HasValue) attachment.PotencyBonus = ShieldWeaponPotency.Value;
                if (ShieldWeaponStriking.HasValue) attachment.Striking = (StrikingRuneLevel)ShieldWeaponStriking.Value;
            }
        }
        if (Spells != null && hero.Spellcasting is { } casting)
        {
            var fresh = PartyMemberSnapshot.CaptureFrom(hero.UniqueId, hero).SpellsByLevel;
            var restored = Spells.ToArray();
            for (int i = 0; i < restored.Length; i++)
            {
                int extra = Math.Max(0, casting.GetMaxSlots(i + 1) - restored[i].Max);
                restored[i].Remaining += extra;
                if (casting.IsPreparedCaster && extra > 0 && fresh != null && i < fresh.Length)
                    restored[i].SpellIds = (restored[i].SpellIds ?? Array.Empty<string>())
                        .Concat((fresh[i].SpellIds ?? Array.Empty<string>()).Take(extra)).ToArray();
            }
            casting.RestoreSlotState(restored, Focus);
        }
        if (hero.Spellcasting?.DivineFont is { } font)
        {
            if (FontPreparation != null) font.RestorePreparation(FontPreparation);
            else font.RestoreState(Font, font.FontRank);
        }
        if (Weapons == null && hero.Equipment.MainHandWeapon is { } weapon)
        { weapon.PotencyBonus = Potency; weapon.Striking = (StrikingRuneLevel)Striking; }
        ConditionSnapshots.Restore(hero, (Conditions ?? Array.Empty<ConditionSnapshot>())
                .Where(condition => condition.ConditionId != Condition.Fatigued || RageExhaustion is not { IndependentFatigue: false }),
            identity => identity == PF2e.Utilities.CharacterIdentity.Get(hero) ? hero : sources?.Invoke(identity)!);
        // A save taken as a fight ends can hold a downed hero at 0 HP with its dying, unconscious and wounded: the HP
        // comes back as saved, with no new drop to 0 HP that would add dying again.
        if (IsDead) hero.Health.ForceDeadState();
        else hero.Health.RestoreSavedHP(Hp <= 0 ? 0 : Math.Max(1, hero.Health.MaxHP - (MaxHp - Hp)));
        RageExhaustionRules.Restore(hero, RageExhaustion);
        WatchYourBackRules.Restore(hero, Watched);
        if (!restoreAfflictions) return;
        PoisonAfflictionRules.Restore(hero, Afflictions);
        RestoreLasting(hero, null);
    }

    private static CharacterLiveState CaptureLasting(PF2eCharacter hero)
    {
        var state = CharacterLiveState.Capture(hero);
        state.CurrentHP = 0; state.Conditions.Clear(); state.SpellSlots = null!;
        state.FocusPoints = 0; state.DivineFontSlotsRemaining = -1; state.ShieldCurrentHP = -1;
        state.FontPreparation = null!; state.FontOnlySlotsRemaining = -1;
        return state;
    }

    /// <summary>Restores <see cref="Lasting"/> after every party member exists, so <paramref name="characters"/> can
    /// give effects their casters and lasting spells their targets. The hero's HP stays as <see cref="Restore(PF2eCharacter)"/> set it.</summary>
    public void RestoreLasting(PF2eCharacter hero, Func<string, ICharacter>? characters)
    {
        if (Lasting == null) return;
        int hp = hero.Health.CurrentHP;
        Lasting.Restore(hero, null!, characters!);
        if (hero.Health.CurrentHP != hp) hero.Health.RestoreSavedHP(hp);
    }
}
