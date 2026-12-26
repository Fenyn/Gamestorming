using System.Linq;
using Godot;

namespace Ungilded.Story;

/// <summary>The heroes' hit points on the field: the director hands the field the heroes' HP as it
/// opens and after each fight, and shows the rows once the party is free after a fight.</summary>
public partial class PrologueDirector
{
    /// <summary>A node that implements <see cref="IPartyHealth"/>. Empty shows no party rows.</summary>
    [Export] public Node? PartyHealthNode { get; set; }

    /// <summary>True from a fight's end until the party is free on the field again.</summary>
    private bool _partyAfterFight;

    /// <summary>Hand <paramref name="stage"/> the heroes' HP; <paramref name="show"/> shows the rows.</summary>
    private void ShowParty(IFieldStage stage, bool show)
    {
        CountHeroes(stage);
        if (PartyHealthNode is IPartyHealth party) stage.ShowParty(stage.Together ? party.Heroes : party.Heroes.Take(1).ToList(), show);
    }

    /// <summary>The party menu shows who is there now. True when that has changed.</summary>
    private bool CountHeroes(IFieldStage stage)
    {
        if (EncounterRunnerNode is not IPartyOfOne party || party.Alone == !stage.Together) return false;
        party.Alone = !stage.Together;
        return true;
    }

    /// <summary>The party is free again: after a fight, show the rows with the HP the fight left.</summary>
    private void ShowPartyAfterFight(IFieldStage stage)
    {
        if (CountHeroes(stage)) ShowParty(stage, false);
        if (!_partyAfterFight) return;
        _partyAfterFight = false;
        ShowParty(stage, true);
    }
}
