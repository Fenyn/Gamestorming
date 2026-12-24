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

    public static Color For(CombatRoll roll) => For(roll.DegreeIndex, roll.EnemyRoll);

    /// <summary>The result on the roll panel: a missed attack is grey on either side, a critical success of the
    /// party's is gold, and every other result is green or red for the party.</summary>
    public static Color ForRow(CombatRoll roll)
    {
        if (roll.IsAttack && roll.DegreeIndex < DegreeZones.Success) return UiColors.TextDim;
        return DegreeZones.ForParty(roll.DegreeIndex, roll.EnemyRoll) switch
        {
            DegreeZones.CriticalSuccess => UiColors.LogSeverity[(int)PF2e.Core.CombatLogSeverity.CriticalHit],
            DegreeZones.Success => UiColors.HpHigh,
            _ => UiColors.HpLow,
        };
    }

    /// <summary>A natural 20 reads in the accent, a natural 1 in the low tone, other faces in the
    /// label's own colour.</summary>
    public static void PaintFace(Label face, int die)
    {
        if (die == 20) Paint(face, UiColors.Accent);
        else if (die == 1) Paint(face, UiColors.HpLow);
        else face.RemoveThemeColorOverride("font_color");
    }

    public static void Paint(Label label, Color color) => label.AddThemeColorOverride("font_color", color);
}
