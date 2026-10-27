using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private async Task CheckClericExclusionPrompt()
    {
        var hero = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "tharr" }, 6);
        var ally = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player" }, 6);
        var session = new CombatSession();
        try
        {
            session.Setup(new CombatSetup { GridWidth = 5, GridHeight = 5, Party = new() { (hero, new(1, 1)), (ally, new(2, 1)) } });
            using var entered = session.Runtime!.Enter();
            int prompt = 0;
            session.ReactionPromptHandler = view =>
            {
                Check("Selective Energy prompts label exclusion and offer Done", view.Title.StartsWith("Selective Energy · Exclude") && view.Options[0] == "Done");
                view.Choice.Index = prompt++ < 2 ? 1 : 0; return Task.FromResult(true);
            };
            var choice = new CreatureSubsetChoice { Actor = hero, Purpose = "Selective Energy", Limit = 5,
                Candidates = new ICharacter[] { hero, ally }, Suggested = System.Array.Empty<ICharacter>() };
            var selected = await session.Runtime.Choices.RequestCreatureSubset(choice);
            Check("The live session picker returns distinct chosen creatures", selected.SequenceEqual(new ICharacter[] { hero, ally }));
            session.ReactionPromptHandler = view => { view.Choice.Index = 0; return Task.FromResult(true); };
            Check("Done permits a cast without exclusions", (await session.Runtime.Choices.RequestCreatureSubset(choice)).Count == 0);
            session.ReactionPromptHandler = _ => Task.FromResult(false);
            Check("Cancelling the live picker reports cancellation", await session.Runtime.Choices.RequestCreatureSubset(choice) == null);
        }
        finally { session.Teardown(); }
    }
}
