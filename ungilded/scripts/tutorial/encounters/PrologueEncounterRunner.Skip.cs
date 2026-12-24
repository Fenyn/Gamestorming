using PF2e.Data;
using PF2e.Equipment;
using Ungilded.Content;

namespace Ungilded.Tutorial.Encounters;

/// <summary>A start past an encounter: the journal and HP that encounter leaves when its script plays it.</summary>
public partial class PrologueEncounterRunner
{
    /// <summary>HP below max the Player ends Encounter 2 on: the scripted bite less the Treat Wounds heal.</summary>
    private const int Encounter2PlayerShortfall = 1;

    /// <summary>HP below max the Friend ends Encounter 3 on: the bite and the bleed less the Treat
    /// Wounds heal. The Player's 1 missing HP heals in full.</summary>
    private const int Encounter3FriendShortfall = 1;

    /// <summary>Lesser acid flasks the Friend throws in Encounter 3.</summary>
    private const int Encounter3Flasks = 2;

    /// <summary>Live fights end with both heroes at full HP. The Tutorial's scripts leave the shortfalls.</summary>
    private bool HealsToFull => !Scripted && Safety is { HealToFullAfterWin: true };

    public void Skip(int index)
    {
        EnsureHeroes();
        if (index == 3)
            for (int i = 0; i < Encounter3Flasks; i++) Friend!.Equipment.Consumables.TryConsume(AlchemicalItems.AcidFlaskLesserId);
        foreach (var spawn in PrologueMaps.Encounter(index, Scripted).Enemies)
            if (PrologueBestiary.Find(spawn.CreatureId) is { } creature)
                Journal.MarkEncountered(creature.KnowledgeKey, creature.CreatureName);
        if (index == 3)
        {
            Player.Health.RestoreToFull();
            if (!HealsToFull) Friend.Health.SetCurrentHP(Friend.Health.MaxHP - Encounter3FriendShortfall);
        }
        if (index != 2) return;
        // Encounter 2's two forced Recall Knowledge successes.
        Journal.Reveal(PrologueBestiary.SewerRatId, DegreeOfSuccess.Success, forced: new[] { CreatureKnowledgeField.Strikes });
        Journal.Reveal(PrologueBestiary.SewerRatId, DegreeOfSuccess.Success, forced: new[] { CreatureKnowledgeField.AC });
        if (!HealsToFull) Player.Health.SetCurrentHP(Player.Health.MaxHP - Encounter2PlayerShortfall);
    }
}
