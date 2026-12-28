using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.TurnManagement;

namespace Ungilded.Rules;

/// <summary>Native class features for the authored recruits. Runtime state belongs to each
/// character; the encounter explicitly binds and releases turn events.</summary>
public sealed class WayfarerFeature : CharacterFeature
{
    public string Class { get; }
    private static readonly ConditionalWeakTable<ICharacter, WayfarerState> States = new();
    public static WayfarerState State(ICharacter c) => States.GetValue(c, owner => new(owner));

    /// <summary>The finisher lockout: after a finisher resolves, no more attacks this turn.</summary>
    public static bool AttacksLocked(ICharacter c) { var s = State(c); return s.FinisherUsed && !s.ResolvingFinisher; }
    public static WayfarerFeature? Find(ICharacter c) => c.Features?.ActiveFeatures.OfType<WayfarerFeature>().FirstOrDefault();
    private readonly Dictionary<ICharacter, DamageHandler> _handlers = new();

    public WayfarerFeature(string name, string specialty)
    {
        Class = name; FeatureId = $"{name.ToLowerInvariant()}-identity"; DisplayName = specialty;
        Description = ClassActions.Description(name); Category = FeatureCategory.ClassFeature; LevelRequirement = 1;
        GrantedActions = ClassActions.For(name).Where(a=>!ClassActions.GrantedLater.Contains(a.Id)).Select(a => (BaseAction)new ClassAction(a)).ToList();
    }

    public override void OnGranted(ICharacter c, RuleEventBus bus)
    {
        if (_handlers.ContainsKey(c)) return;
        var handler = new DamageHandler(c, Class);
        _handlers[c] = handler;
        bus.Subscribe<DamageRollContext>(handler, RuleEventPriority.Bonus);
        bus.Subscribe<AttackRollContext>(handler, RuleEventPriority.Bonus);
        bus.Subscribe<SkillCheckContext>(handler, RuleEventPriority.Bonus);
        bus.Subscribe<SavingThrowContext>(handler, RuleEventPriority.Bonus);
        bus.Subscribe<DamageMitigationContext>(handler, RuleEventPriority.Bonus);
        if (c.Spellcasting != null && c.Spellcasting.MaxFocusPoints == 0)
            c.Spellcasting.IncrementMaxFocusPoints(Class is "Psychic" or "Bard" ? 2 : 1);
    }

    public override void OnRevoked(ICharacter c, RuleEventBus bus)
    {
        if (!_handlers.Remove(c, out var handler)) return;
        bus.Unsubscribe<DamageRollContext>(handler);
        bus.Unsubscribe<AttackRollContext>(handler);
        bus.Unsubscribe<SkillCheckContext>(handler);
        bus.Unsubscribe<SavingThrowContext>(handler);
        bus.Unsubscribe<DamageMitigationContext>(handler);
    }

    public static IDisposable Bind(ICharacter c, TurnManager turns)
    {
        var feature = Find(c);
        if (feature == null) return new Binding(() => { });
        var s = State(c);
        s.ResetEncounter();
        Panache.Set(c, false);
        ClassUpkeep.Refresh(c);
        var bindingId=s.BindingId=Guid.NewGuid();
        void Start(ICharacter current)
        {
            if (s.BindingId!=bindingId) return;
            foreach (var heal in s.Regeneration.ToArray())
            {
                if (heal.Target != current) continue;
                if (!current.Health.IsDead) current.Health.Heal(heal.Amount);
                if (--heal.Turns == 0) s.Regeneration.Remove(heal);
            }
            if (current != c) return;
            s.CastLastTurn = s.SpellCastThisTurn; s.SpellCastThisTurn = false;
            if (s.BuffsExpireAt<=s.Turns+1) s.ClearBuffs();
            s.LingeringUsed=false; s.ActTogetherUsed=false; s.ChaliceUsed=false; s.ExploitUsed=false; s.IntensifyUsed=false; s.Intensified=null;
            s.PrecisionUsed = false; s.HexUsed = false; s.FinisherUsed = false;
            s.Turns++;
            EidolonLink.For(c)?.Tick();
            if (s.WeaponTrance && s.Turns >= s.TranceUntil)
            { s.WeaponTrance=false; c.Stats.CharacterClass.MartialWeaponProficiency=ProficiencyLevel.Untrained; }
            if (s.PsycheTurns == 1) PsychicActions.EndPsyche(c);
            else if (s.PsycheTurns > 0) s.PsycheTurns--;
            else if (s.PsycheRecovery > 0) s.PsycheRecovery--;
        }
        void End(ICharacter current)
        {
            if (current != c || s.BindingId != bindingId) return;
            // The finisher lockout lasts for the turn; a reaction Strike after it is free.
            s.FinisherUsed = false;
            Panache.TurnEnded(c);
        }
        void Fainted(ConditionInstance condition) { if (condition.Definition.Condition == Condition.Unconscious) PsychicActions.EndPsyche(c); }
        void Resolved(SpellCompletionEvent _) { s.ExposedToSpell=false; }
        var events = EncounterBinding.Events(turns);
        events.SpellResolved += Resolved;
        void Cast(ICharacter actor) { if (actor == c) { s.SpellCastThisTurn = true; s.SpellTypes = null; } }
        events.SpellCasted += Cast;
        turns.OnTurnStart += Start;
        turns.OnTurnEnd += End;
        if (c.Conditions != null) c.Conditions.OnConditionApplied += Fainted;
        return new Binding(() => { turns.OnTurnStart -= Start; turns.OnTurnEnd -= End; if (c.Conditions != null) c.Conditions.OnConditionApplied -= Fainted; events.SpellCasted -= Cast; events.SpellResolved -= Resolved; if (s.BindingId!=bindingId) return; s.ResetEncounter(); Panache.Set(c, false); if (feature.Class=="Oracle") c.Stats.CharacterClass.MartialWeaponProficiency=ProficiencyLevel.Untrained; c.Health?.ClearTempHP(s); });
    }

    /// <summary>Oracular Warning: before initiative, each oracle may warn the allies within 20 feet for 1 step of cursebound.</summary>
    internal static async System.Threading.Tasks.Task WarnAsync(EncounterRuntime runtime, IReadOnlyList<ICharacter> allies)
    {
        foreach (var oracle in allies.Where(c=>Find(c)?.Class=="Oracle"))
        {
            var s=State(oracle);
            if (s.Cursebound>=2) continue;
            if (!await runtime.Choices.RequestEffect(oracle, oracle, "Oracular Warning",
                $"Allies within 20 feet gain +2 status to initiative and {oracle.StatProvider.Level/2} temporary HP. You become cursebound {s.Cursebound+1}.")) continue;
            foreach (var ally in allies.Where(c=>c!=oracle && PF2e.Utilities.AreaCalculator.GetPF2eDistance(oracle.GridPosition,oracle.TileWidth,c.GridPosition,c.TileWidth)<=4))
            {
                s.Buff(ally,"Oracular Warning",StatType.Initiative,2);
                ally.Health.GrantTempHP(oracle.StatProvider.Level/2,s,10);
            }
            s.Cursebound++;
        }
    }

    private sealed class Binding(Action release) : IDisposable
    {
        private Action? _release = release;
        public void Dispose() { _release?.Invoke(); _release = null; }
    }

    private sealed class DamageHandler(ICharacter owner, string name) : IRuleEventHandler<DamageRollContext>, IRuleEventHandler<AttackRollContext>, IRuleEventHandler<SavingThrowContext>, IRuleEventHandler<DamageMitigationContext>, IRuleEventHandler<SkillCheckContext>
    {
        public void HandleEvent(SkillCheckContext ctx)
        {
            if (name=="Swashbuckler" && ctx.Actor==owner &&
                (ctx.SourceAction is PF2e.Actions.SkillActions.DemoralizeAction || ActionIdentity.Is(ctx.SourceAction, ActionIds.TumbleThrough)))
                ctx.Modifiers.Add(ModifierType.Circumstance,1);
        }
        public void HandleEvent(AttackRollContext ctx)
        {
            if (name=="Oracle" && ctx.Defender==owner && ctx.SourceAction is SpellAction) State(owner).ExposedToSpell=true;
            if (ctx.Attacker != owner) return;
            if (name=="Ranger" && State(owner).Prey==ctx.Defender) RangerRules.IgnoreSecondIncrement(owner, ctx);
            // Backstop for attacks that skip ClassAction.Restriction (engine AI strikes).
            if (AttacksLocked(owner)) ctx.Cancelled = true;
        }
        public void HandleEvent(SavingThrowContext ctx)
        {
            if (name!="Oracle" || ctx.Saver!=owner || ctx.SourceAction is not SpellAction) return;
            var s=State(owner); s.ExposedToSpell=true;
            if (s.Cursebound>=2) ctx.Modifiers.Add(ModifierType.Status,-1);
        }
        public void HandleEvent(DamageMitigationContext ctx)
        {
            var s=State(owner);
            if (name=="Oracle" && ctx.Target==owner && s.Cursebound>0 && s.ExposedToSpell)
                ctx.DamageIncrease=Math.Max(ctx.DamageIncrease,2);
        }
        public void HandleEvent(DamageRollContext ctx)
        {
            if (ctx.Attacker != owner || ctx.Target == null) return;
            var s = State(owner);
            int level = owner.StatProvider.Level;
            void Bonus(string label, int flat, DamageType type = DamageType.Untyped, DiceFormula? dice = null, bool doubles = true)
                => ctx.BonusDamage.Add(new BonusDamage { Source = label, FlatBonus = flat, Dice = dice, Type = type, DoublesOnCrit = doubles });
            if (name == "Ranger" && s.Prey == ctx.Target && !s.PrecisionUsed)
            {
                Bonus("Precision edge", 0, DamageType.Precision, new DiceFormula(1,8,0));
                if (!ctx.IsPreview) s.PrecisionUsed = true;
            }
            if (name == "Thaumaturge")
            {
                Bonus("Implement's empowerment", 2 * (ctx.Weapon?.WeaponDef.DamageDice.NumberOfDice ?? 1));
                if (ThaumaturgeActions.Weakness(owner, ctx.Target, ThaumaturgeActions.StrikeTypes(ctx)) is > 0 and var weakness)
                    Bonus(s.Mortal != null ? "Mortal weakness" : "Personal antithesis", weakness, doubles:false);
            }
            // A preview runs before the action sets its flag, so the action itself also counts.
            bool finisher = s.ResolvingFinisher || ctx.IsPreview && SwashbucklerFeats.IsFinisher(ctx.SourceAction);
            bool precise = ctx.StrikeHasTrait("agile") || ctx.StrikeHasTrait("finesse");
            if (name == "Swashbuckler" && precise && ctx.GetAttackType()==AttackType.Melee)
                Bonus(finisher ? "Confident finisher" : "Precise strike", finisher ? 0 : level >= 9 ? 4 : level >= 5 ? 3 : 2,
                    DamageType.Precision, finisher ? new DiceFormula(2 + (level >= 5 ? 1 : 0) + (level >= 9 ? 1 : 0),6,0) : null);
            // Core adds the spell's damage when it resolves; the forecast shows it for a spell that uses the Strike's roll.
            if (ctx.IsPreview && ctx.SourceAction is ClassAction { Spec.Id: "spellstrike" } strike
                && MagusActions.ChosenSpell(owner, strike.Option) is { IsAttack: true } spell && spell.Damage(owner) is { } dice)
                Bonus(spell.Spell.ActionName, dice.Modifier, spell.DamageType, new DiceFormula(dice.NumberOfDice, dice.DieSize, 0));
            if (level >= 7 && name is "Barbarian" or "Champion" or "Monk" or "Ranger" or "Magus" or "Thaumaturge" or "Swashbuckler")
                Bonus("Weapon specialization", 2);
        }
    }
}

public sealed class WayfarerState
{
    private readonly ICharacter _owner;
    internal WayfarerState(ICharacter owner) => _owner = owner;
    public bool Raging
    {
        get => _owner.Combat?.Rage.IsActive == true;
        set
        {
            if (value) _owner.Combat?.Rage.Begin();
            else
            {
                _owner.Combat?.Rage.End();
                _owner.Health?.ClearTempHP(this);
            }
        }
    }
    public ICharacter? Prey;
    /// <summary>The weakness a thaumaturge exploits; null for a personal antithesis.</summary>
    public DamageAffinity? Mortal;
    public bool ChaliceUsed, ExploitUsed, IntensifyUsed;
    /// <summary>The implement that Intensify Vulnerability strengthens until the next turn, or null.</summary>
    public string? Intensified;
    /// <summary>The creatures the adept chalice gives more, with the last own turn on which it does.</summary>
    public readonly Dictionary<ICharacter,int> Wounded = new();
    /// <summary>Pieces of food left in a druid's cornucopia.</summary>
    public int Food;
    /// <summary>A bravado reaction is under way, so its rolls can grant panache.</summary>
    public bool Riposting;
    /// <summary>The own turn at whose end panache fades, or 0 when it stays.</summary>
    public int PanacheExpires;
    public bool Panache, ResolvingFinisher, FinisherKilled, FinisherUsed, PrecisionUsed, HexUsed;
    public bool CastLastTurn, SpellCastThisTurn;
    public bool ActTogetherUsed, SpellstrikeReady = true;
    /// <summary>The damage a magus's own action cast this turn could deal. Null reads the last spell cast.</summary>
    public DamageType[]? SpellTypes;
    public DamageType CascadeDamage = DamageType.Force;
    public readonly Guid PanacheModifier=Guid.NewGuid(), SpeedModifier=Guid.NewGuid();
    public Guid BindingId;
    public int Turns, PsycheTurns, PsycheRecovery, Cursebound;
    public Dictionary<Guid,string> ActiveBuffs = new();
    public bool ChaliceDrained, WeaponTrance, ExposedToSpell;
    public int TranceUntil, BuffsExpireAt;
    public bool LingeringUsed;
    public int NextAnthemRounds=1;
    public List<RegenerationEffect> Regeneration = new();
    private readonly List<(ICharacter Target, FearSave Handler)> _fearBuffs = new();
    private readonly List<(ICharacter Target, Guid Id)> _buffs = new();
    public void Buff(ICharacter target, string source, StatType stat, int value, ModifierType type = ModifierType.Status)
    {
        var id = Guid.NewGuid();
        target.Modifiers.AddModifier(new ConditionModifier { Source = source, SourceInstanceId = id, TargetStat = stat, Value = value, Type = type });
        _buffs.Add((target,id));
        WayfarerFeature.State(target).ActiveBuffs[id] = source;
    }
    public void FearSaves(ICharacter target)
    {
        var handler=new FearSave(); target.RuleEvents.Subscribe<SavingThrowContext>(handler,RuleEventPriority.Bonus);
        _fearBuffs.Add((target,handler));
    }
    private sealed class FearSave : IRuleEventHandler<SavingThrowContext>
    {
        public void HandleEvent(SavingThrowContext ctx)
        {
            if (ctx.SourceAction?.Traits?.HasTraitById("fear")==true || ctx.SourceAction is SpellAction { SpellId: var id } && PF2e.Spellcasting.Catalog.SpellCatalog.Resolve(id.Split("-rank-")[0])=="fear")
                ctx.Modifiers.Add(ModifierType.Status,1);
        }
    }
    public void ClearBuffs()
    {
        foreach (var (target,handler) in _fearBuffs) target.RuleEvents.Unsubscribe<SavingThrowContext>(handler);
        _fearBuffs.Clear();
        foreach (var (target,id) in _buffs) { target.Modifiers.RemoveModifier(id); WayfarerFeature.State(target).ActiveBuffs.Remove(id); }
        _buffs.Clear();
    }
    public void ResetEncounter()
    {
        ClearBuffs(); BuffsExpireAt=0; NextAnthemRounds=1; LingeringUsed=ActTogetherUsed=false; SpellstrikeReady=true; SpellTypes=null; CascadeDamage=DamageType.Force; Regeneration.Clear(); Prey = null; Raging = Panache = ResolvingFinisher = FinisherUsed = PrecisionUsed = HexUsed = false;
        ExposedToSpell=false; WeaponTrance=false; TranceUntil=0; Turns = PsycheTurns = PsycheRecovery = 0;
        CastLastTurn = SpellCastThisTurn = ChaliceUsed = ExploitUsed = Riposting = IntensifyUsed = false; Mortal = null; Intensified = null; Wounded.Clear(); Food = PanacheExpires = 0;
        // Cursebound and the drained chalice persist until Refocus / ten-minute recovery.
    }
}

public sealed class RegenerationEffect(ICharacter target, int amount, int turns)
{
    public ICharacter Target = target;
    public int Amount = amount;
    public int Turns = turns;
}
