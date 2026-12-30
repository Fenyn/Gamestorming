using Godot;

namespace Ungilded.UI;

/// <summary>Roll colours from the party's point of view: a hero's success and an enemy's failure read
/// as good news, an enemy's success as danger. The outcome word and its track zone share one tone.</summary>
public static class RollTone
{
    public static Color For(int zone, bool enemyRoll)
    {
        if (enemyRoll && zone == DegreeZones.Success) return UiColors.Enemy;
        return DegreeZones.ForParty(zone, enemyRoll) switch
        {
            DegreeZones.CriticalSuccess => UiColors.Accent,
            DegreeZones.Success => UiColors.HpHigh,
            DegreeZones.Failure => UiColors.TextDim,
            _ => UiColors.HpLow,
        };
    }

    /// <summary>The result on the roll panel: a missed attack is grey on either side, a critical hit is bright red on
    /// either side, as is a critical success of the party's, and every other result is green or red for the party.</summary>
    public static Color ForRow(CombatRoll roll)
    {
        if (roll.IsAttack && roll.DegreeIndex < DegreeZones.Success) return UiColors.TextDim;
        if (roll.IsAttack && roll.DegreeIndex == DegreeZones.CriticalSuccess) return UiColors.RollCrit;
        return DegreeZones.ForParty(roll.DegreeIndex, roll.EnemyRoll) switch
        {
            DegreeZones.CriticalSuccess => UiColors.RollCrit,
            DegreeZones.Success => UiColors.HpHigh,
            _ => UiColors.HpLow,
        };
    }

    public static void Paint(Label label, Color color) => label.AddThemeColorOverride("font_color", color);
}
