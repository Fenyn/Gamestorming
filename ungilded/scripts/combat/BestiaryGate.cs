using System;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Core;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>
/// The one rule for showing a creature's own numbers: a value read from an enemy's stat block (AC,
/// a save, Perception, HP, weaknesses, resistances) and any odds computed against it show only once
/// the journal has revealed that field for its species. Allies, characters without a stat block and
/// encounters with no journal wired show everything. The actor's own numbers never pass through here.
/// </summary>
public static class BestiaryGate
{
    /// <summary>The mark a masked value shows in a forecast.</summary>
    public const string Hidden = "?";

    /// <summary>The journal of the encounter <paramref name="observer"/> fights in (its runtime's
    /// World.Knowledge), for forecasts that hold only the acting creature. Null when it fights in none.</summary>
    public static ICreatureKnowledgeProvider? KnowledgeOf(ICharacter observer) => EncounterRuntime.Of(observer)?.World.Knowledge;

    /// <summary>Whether <paramref name="field"/> of the species <paramref name="creatureId"/> is
    /// known. True with no journal or no species id: a run without a journal must not read as
    /// "everything unknown".</summary>
    public static bool IsFieldKnown(ICreatureKnowledgeProvider? knowledge, string? creatureId, CreatureKnowledgeField field)
        => field == CreatureKnowledgeField.None || knowledge == null || string.IsNullOrEmpty(creatureId)
           || knowledge.IsFieldRevealed(creatureId!, field);

    /// <summary>Whether the player may see <paramref name="target"/>'s <paramref name="field"/>.
    /// Party members (team 1) and characters without a stat block always show. Knowledge is read
    /// under the creature's knowledge id, so a variant shares its base creature's page.</summary>
    public static bool Known(ICreatureKnowledgeProvider? knowledge, ICharacter target, CreatureKnowledgeField field)
        => target.TeamId == 1 || target.CreatureStats == null
           || IsFieldKnown(knowledge, target.CreatureStats.KnowledgeId, field);

    /// <summary>Every field of the species is revealed.</summary>
    public static bool Complete(ICreatureKnowledgeProvider? knowledge, ICharacter target)
        => target.TeamId == 1 || target.CreatureStats == null || knowledge == null
           || string.IsNullOrEmpty(target.CreatureStats.KnowledgeId) || knowledge.IsComplete(target.CreatureStats.KnowledgeId);

    public static CreatureKnowledgeField SaveField(SavingThrow save) => save switch
    {
        SavingThrow.Fortitude => CreatureKnowledgeField.FortSave,
        SavingThrow.Reflex => CreatureKnowledgeField.RefSave,
        _ => CreatureKnowledgeField.WillSave,
    };

    /// <summary>The field a skill action's DC comes from: the targeted save, Perception for Feint, None
    /// for a DC that does not come from the target (Recall Knowledge, first aid). Null when the DC
    /// comes from the target but no journal field holds it (Escape's grab DC), so it stays masked.</summary>
    public static CreatureKnowledgeField? DefenceField(SkillActionBase skill) => skill switch
    {
        { PreviewTargetSave: { } save } => SaveField(save),
        FeintAction => CreatureKnowledgeField.Perception,
        EscapeAction => null,
        _ => CreatureKnowledgeField.None,
    };

    public static bool DefenceKnown(ICreatureKnowledgeProvider? knowledge, ICharacter target, SkillActionBase skill)
        => target.TeamId == 1 || DefenceField(skill) is { } field && Known(knowledge, target, field);

    /// <summary>"65%", or "?%" while the value it is computed against is masked.</summary>
    public static string Percent(float value, bool known) => known ? $"{Math.Round(value)}%" : $"{Hidden}%";

    /// <summary>The value as text, or "?" while masked.</summary>
    public static string Value(int value, bool known) => known ? value.ToString() : Hidden;
}
