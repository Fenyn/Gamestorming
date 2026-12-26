using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Utilities;
using Ungilded.Rules;

namespace Ungilded.Content;

/// <summary>One thing the party can do outside a fight.</summary>
/// <param name="Ready">It can help someone now.</param>
/// <param name="Uses">How often each hero can have it between fights.</param>
/// <param name="Numbers">Who does it, what they roll and what it gives.</param>
public sealed record FieldAction(string Id, string Name, bool Ready, int Uses, IReadOnlyList<(string Label, string Value)> Numbers, string Rule);

/// <summary>One action done: the check, what it rolled and the HP the patient gained or lost.</summary>
/// <param name="Die">The d20, or null for a check that needed none.</param>
public sealed record FieldActionResult(ICharacter Healer, string Skill, int? Die, int Total, int Dc, DegreeOfSuccess Degree, int HpChange)
{
    /// <summary>The healing with its dice, or null.</summary>
    public HealingEvent? Healing { get; init; }

    /// <summary>What a critical failure rolled on its one die, before the patient's last HP stopped it, or 0.</summary>
    public int Harm { get; init; }
    public int HarmSides { get; init; }
}

/// <summary>
/// What the party can do from the menu between fights. Treat Wounds is the engine's (<see cref="TreatWoundsResolver"/>):
/// 10 minutes, a Medicine check at the trained DC, and a healer with the training and a toolkit. Each patient
/// waits out their own cooldown (<see cref="Treatment"/>). Two house rules: a won fight ends the cooldowns, and a
/// critical failure leaves the patient at 1 HP or more.
/// </summary>
public sealed class FieldActions
{
    public const string TreatWoundsId = "treat-wounds";

    /// <summary>The die of a critical failure's damage.</summary>
    private const int HarmSides = 8;

    private readonly Func<IReadOnlyList<ICharacter>> _party;
    private readonly Action<int> _passMinutes;
    private readonly Func<long> _minute;

    /// <summary>The minute each patient's last treatment began. The engine's own list can't be read from a save.</summary>
    private readonly Dictionary<ICharacter, long> _treated = new();

    /// <summary>Sets the dice of each action before it rolls. For tests.</summary>
    public Action<EncounterRandom>? Rig { get; set; }

    /// <param name="minute">Reads the run's clock.</param>
    /// <param name="passMinutes">Moves it.</param>
    public FieldActions(Func<IReadOnlyList<ICharacter>> party, Func<long> minute, Action<int> passMinutes) => (_party, _minute, _passMinutes) = (party, minute, passMinutes);

    /// <summary>The minute this patient's last treatment began, or null when a won fight has ended the wait.</summary>
    public long? TreatedAt(ICharacter patient) => _treated.TryGetValue(patient, out long minute) ? minute : null;

    public void SetTreatedAt(ICharacter patient, long? minute)
    {
        if (minute is { } at) _treated[patient] = at;
        else _treated.Remove(patient);
    }

    /// <summary>A won fight ends every cooldown.</summary>
    public void Refresh() => _treated.Clear();

    /// <summary>This hero has had the action and has to wait.</summary>
    public bool Used(string id, ICharacter patient)
        => id == TreatWoundsId && TreatedAt(patient) is { } at && Healer() is { } healer && _minute() - at < Treatment.By(healer).CooldownMinutes;

    /// <summary>The actions the party has someone for.</summary>
    public IReadOnlyList<FieldAction> All()
    {
        if (Healer() is not { } healer) return Array.Empty<FieldAction>();
        var treatment = Treatment.By(healer);
        var numbers = new List<(string, string)>
        {
            ("Healer", healer.Name),
            ("Medicine", treatment.Fixed is { } result ? $"{result}" : $"{treatment.Bonus:+0;-0;+0}"),
            ("DC", $"{treatment.Dc}"),
            ("Heals", $"{treatment.Heals} HP"),
        };
        return new[] { new FieldAction(TreatWoundsId, "Treat Wounds", _party().Any(h => CanHelp(TreatWoundsId, h)), 1, numbers, "Once per hero between fights.") };
    }

    /// <summary>True when this hero is hurt and does not have to wait.</summary>
    public bool CanHelp(string id, ICharacter patient)
        => id == TreatWoundsId && !Used(id, patient) && Healer() is { } healer && patient.Health.CurrentHP < patient.Health.MaxHP
           && TreatWoundsActivity.CanTreat(healer, patient, HealersToolkit.Carries(healer));

    /// <summary>The most HP a success can restore to this hero.</summary>
    public int MostHealing(string id, ICharacter patient)
        => CanHelp(id, patient) && Healer() is { } healer
            ? Math.Min(Treatment.By(healer).Heals.GetMaximum(), patient.Health.MaxHP - patient.Health.CurrentHP)
            : 0;

    /// <summary>Do the action for <paramref name="patient"/>. Null, with nothing spent, when it can't be done.</summary>
    public FieldActionResult? Do(string id, ICharacter patient)
    {
        if (!CanHelp(id, patient) || Healer() is not { } healer) return null;
        // The engine's dice and healing events belong to a runtime; no fight provides one here.
        using var runtime = new EncounterRuntime();
        using var binding = runtime.Enter();
        Rig?.Invoke(runtime.Random);
        var treatment = Treatment.By(healer);
        var resting = IdleRest.Begin(_party(), healer);
        var roll = TreatWoundsResolver.Resolve(healer, patient, treatment.Dc, treatment.Options);
        HealingEvent? healing = null;
        void Note(HealingEvent healed) => healing = healed;
        patient.Health.OnHealed += Note;
        int change = Apply(healer, patient, roll);
        patient.Health.OnHealed -= Note;
        int minutes = (int)TreatWoundsActivity.Duration.TotalMinutes;
        IdleRest.End(resting, minutes);
        _treated[patient] = _minute();
        _passMinutes(minutes);
        return new FieldActionResult(healer, nameof(Skill.Medicine), roll.UsedAssurance ? null : roll.D20Roll, roll.Total, roll.DC, roll.Degree, change)
        {
            Healing = healing, Harm = Math.Max(0, -roll.HealingOrDamage), HarmSides = HarmSides,
        };
    }

    /// <summary>Land the result on the patient. A critical failure's damage stops at 1 HP. Returns the HP change.</summary>
    public static int Apply(ICharacter healer, ICharacter patient, TreatWoundsResult roll)
    {
        int before = patient.Health.CurrentHP;
        if (roll.HealingOrDamage < 0) roll.HealingOrDamage = -Math.Min(-roll.HealingOrDamage, Math.Max(0, before - 1));
        TreatWoundsResolver.ApplyToCharacter(healer, patient, roll);
        return patient.Health.CurrentHP - before;
    }

    /// <summary>The conscious hero with a toolkit and the best trained Medicine, or null.</summary>
    private ICharacter? Healer()
        => _party().Where(h => h.Health is { CurrentHP: > 0, IsDead: false } && h.Conditions?.HasCondition(Condition.Unconscious) != true
                && HealersToolkit.Carries(h) && SkillCalculator.GetProficiency(h, Skill.Medicine) >= ProficiencyLevel.Trained)
            .MaxBy(h => SkillCalculator.CalculateSkillBonus(h, Skill.Medicine));
}
