using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Content;
using Ungilded.Story;

namespace Ungilded.Tutorial.Encounters;

/// <summary>The heroes' hit points as <see cref="Runner"/> carries them from fight to fight. Before
/// its first fight builds the heroes, the two pregens at full HP.</summary>
public partial class RunnerPartyHealth : Node, IPartyHealth
{
    [Export] public PrologueEncounterRunner? Runner { get; set; }

    private ICharacter[]? _unbuilt;

    public IReadOnlyList<HeroHealth> Heroes
    {
        get
        {
            ICharacter[] heroes = Runner is { Player: { } player, Friend: { } friend }
                ? new ICharacter[] { player, friend }
                : _unbuilt ??= new ICharacter[] { PrologueCast.BuildPlayer(), PrologueCast.BuildFriend() };
            return heroes.Select(h => new HeroHealth(h.Name, Math.Max(0, h.Health.CurrentHP), h.Health.MaxHP)).ToList();
        }
    }
}
