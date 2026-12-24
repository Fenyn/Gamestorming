using System.Threading.Tasks;
using Godot;
using Ungilded.Data;
using Ungilded.Terrain;

namespace Ungilded.Combat;

/// <summary>Building a fight's board before the fight opens.</summary>
public partial class CombatScene
{
    /// <summary>The setup whose board stands or is being built ahead, and the steps left of it.</summary>
    private (CombatSetup Setup, StagedWork Board)? _ahead;

    /// <summary>
    /// Build the setup's board out of sight over the coming frames and start loading its sprites, for a
    /// host with something else on screen. <see cref="StartEncounter"/> with the same setup then opens on
    /// it, and finishes the board first if the host did not wait. Any other start drops it.
    /// </summary>
    /// <param name="setup">The fight to come.</param>
    /// <param name="frameMs">Milliseconds of a frame after which no further step starts.</param>
    /// <param name="stepped">Called each frame with the steps run so far.</param>
    public Task BuildBoardAhead(CombatSetup setup, double frameMs = StagedWork.FrameBudgetMs, System.Action<int>? stepped = null)
    {
        ResetEncounter();
        SetPresentationVisible(false);
        foreach (var (hero, _) in setup.Party) EnemySpriteMap.Request(HeroSpriteMap.FolderFor(hero.Id));
        foreach (var (foe, _) in setup.Enemies)
            if (foe.CreatureStats is { } stats) EnemySpriteMap.Request(EnemySpriteMap.FolderForCreature(foe.Name, stats.Size));
        ApplyBoardTorches(setup);
        var board = new StagedWork(_terrain.BuildSteps(setup.Layout, setup.BiomeId, setup.GridWidth, setup.GridHeight, setup.Halo));
        _ahead = (setup, board);
        return board.OverFrames(this, frameMs, stepped == null ? null : () => stepped(board.Ran));
    }

    /// <summary>Put the setup's board on the stage: what is left of the one built ahead, or all of it now.</summary>
    private void BuildBoard(CombatSetup setup)
    {
        ApplyBoardTorches(setup);
        if (_ahead is { } ahead) ahead.Board.Finish();
        else _terrain.Build(setup.Layout, setup.BiomeId, setup.GridWidth, setup.GridHeight, setup.Halo);
        _ahead = null;
    }

    private void DropBoardAhead()
    {
        _ahead?.Board.Drop();
        _ahead = null;
    }
}
