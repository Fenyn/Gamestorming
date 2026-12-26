using System.Collections.Generic;
using System.Linq;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;

namespace Ungilded.Content;

/// <summary>The numbers a level can raise.</summary>
public static class LevelReading
{
    public static IReadOnlyList<(string Label, string Value)> Of(ICharacter hero)
    {
        var numbers = new List<(string, string)>
        {
            ("Max HP", $"{hero.Health.MaxHP}"), ("Attack", GearReading.Signed(GearReading.Of(hero).Attack)), ("AC", $"{StatsCalculator.CalculateAC(hero)}"),
            ("Fortitude", GearReading.Signed(StatsCalculator.CalculateSave(hero, SavingThrow.Fortitude))),
            ("Reflex", GearReading.Signed(StatsCalculator.CalculateSave(hero, SavingThrow.Reflex))),
            ("Will", GearReading.Signed(StatsCalculator.CalculateSave(hero, SavingThrow.Will))),
            ("Perception", GearReading.Signed(StatsCalculator.CalculatePerception(hero))),
        };
        return numbers;
    }

    public static IReadOnlyList<GearChange> Changes(IReadOnlyList<(string Label, string Value)> was, IReadOnlyList<(string Label, string Value)> now) =>
        was.Zip(now).Where(n => n.First.Value != n.Second.Value).Select(n => new GearChange(n.First.Label, n.First.Value, n.Second.Value, true)).ToList();
}
