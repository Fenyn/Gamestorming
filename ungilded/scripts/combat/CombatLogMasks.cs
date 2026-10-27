using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using Ungilded.UI;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>Masks engine log lines that state a fact the journal has not revealed. The subject is the
/// creature the current action names; with no subject, a creature fact shows only when every enemy
/// in the fight has that field revealed.</summary>
internal static class CombatLogMasks
{
    /// <summary>The engine's critical Recall Knowledge line. The journal's own learned line replaces it.</summary>
    internal const string CriticalRecall = "Identified creature weaknesses!";

    /// <summary>The engine's zone-created line ("Grease: zone of 4 squares"). The cast line and the board already show it.</summary>
    private static readonly Regex ZoneCreated = new(@"^.+: zone of \d+ squares$");

    private static readonly Regex Weakness = new(@"^Weakness increases damage by \d+$");
    private static readonly Regex Resistance = new(@"^Resistance reduces damage by \d+$");

    internal const string WeaknessMasked = "Weakness increases damage";
    internal const string ResistanceMasked = "Resistance reduces damage";

    private static readonly (SavingThrow Save, CreatureKnowledgeField Field)[] Saves =
    {
        (SavingThrow.Fortitude, CreatureKnowledgeField.FortSave),
        (SavingThrow.Reflex, CreatureKnowledgeField.RefSave),
        (SavingThrow.Will, CreatureKnowledgeField.WillSave),
    };

    /// <summary>The line as the log should print it, or null to drop it.</summary>
    /// <param name="knowledge">The encounter's journal; null shows every fact.</param>
    internal static string? Mask(string message, ICharacter? subject, IEnumerable<ICharacter> enemies,
        ICreatureKnowledgeProvider? knowledge)
    {
        if (message == CriticalRecall || ZoneCreated.IsMatch(message)) return null;
        if (Weakness.IsMatch(message))
            return Known(knowledge, subject, enemies, CreatureKnowledgeField.Weaknesses) ? message : WeaknessMasked;
        if (Resistance.IsMatch(message))
            return Known(knowledge, subject, enemies, CreatureKnowledgeField.Resistances) ? message : ResistanceMasked;
        if (subject == null) return message;
        if (!BestiaryGate.Known(knowledge, subject, CreatureKnowledgeField.AC)) message = CombatRoll.MaskArmorClass(message);
        if (CombatRoll.IsCheckLine(message) && CombatRoll.Parse(message) is { DcMasked: false } check
            && !CheckDcKnown(knowledge, subject, check.DC))
            message = CombatRoll.MaskCheckDc(message);
        return message;
    }

    private static bool Known(ICreatureKnowledgeProvider? knowledge, ICharacter? subject, IEnumerable<ICharacter> enemies,
        CreatureKnowledgeField field)
        => subject != null ? BestiaryGate.Known(knowledge, subject, field)
            : enemies.All(enemy => BestiaryGate.Known(knowledge, enemy, field));

    /// <summary>A check against a save or Perception DC shows its number once that field is revealed.
    /// The engine does not say which defence, so every one whose DC matches must be known. A DC that
    /// matches none is a flat DC (Recall Knowledge, Escape) and shows.</summary>
    internal static bool CheckDcKnown(ICreatureKnowledgeProvider? knowledge, ICharacter target, int dc)
        => Saves.Where(s => 10 + StatsCalculator.CalculateSave(target, s.Save) == dc).All(s => BestiaryGate.Known(knowledge, target, s.Field))
           && (10 + StatsCalculator.CalculatePerception(target) != dc || BestiaryGate.Known(knowledge, target, CreatureKnowledgeField.Perception));
}
