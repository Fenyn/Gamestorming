using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using Ungilded.Knowledge;
using Ungilded.Story;

namespace Ungilded.Tutorial.Encounters;

/// <summary>The heroes, the journal and the shown tips in a <see cref="StorySave"/>.</summary>
public partial class PrologueEncounterRunner : ISavesParty
{
    public PartySave CaptureParty() => new()
    {
        Heroes = Party.Select(hero => new HeroSave
        {
            Hp = hero.Health.CurrentHP,
            Wounded = hero.Conditions?.GetConditionValue(Condition.Wounded) ?? 0,
            Items = Kit(hero.Equipment.Consumables)
                .Select(i => new ItemSave { Id = i.Item1, Lifetime = i.Item2.ToString(), Count = i.Item3 }).ToList(),
        }).ToList(),
        Minute = Clock.Minute,
        Journal = Journal.Capture(),
        TipsShown = _tipsShown.Order().ToList(),
    };

    public void RestoreParty(PartySave saved)
    {
        foreach (var (hero, was) in Party.Zip(saved.Heroes))
        {
            RestoreKit(hero.Equipment.Consumables, was.Items
                .Select(i => (i.Id, Enum.Parse<ConsumableLifetime>(i.Lifetime), i.Count)).ToList());
            hero.Health.SetCurrentHP(Math.Clamp(was.Hp, 0, hero.Health.MaxHP));
            if (was.Wounded > 0 && ConditionDatabase.Instance?.Wounded is { } wounded) hero.Conditions?.AddCondition(wounded, was.Wounded);
        }
        Clock.Reset();
        Clock.Advance(saved.Minute);
        Journal = MonsterJournal.Restore(saved.Journal);
        _tipsShown.Clear();
        _tipsShown.UnionWith(saved.TipsShown);
    }
}
