using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Stands in for the player's prompts during the casts: the first option, item, weapon,
/// creature and movement mode, and the middle square of a destination list.</summary>
public partial class SpellCoverageSpike
{
    private sealed class PlayerChoices : IDisposable
    {
        private readonly Func<ICharacter, string, IReadOnlyList<string>, Task<string>> _option = (_, _, o) => Task.FromResult(o[0]);
        private readonly Func<ICharacter, ICharacter, string, IReadOnlyList<ItemInstance>, Task<ItemInstance>> _item = (_, _, _, i) => Task.FromResult(i[0]);
        private readonly Func<ICharacter, ICharacter, IReadOnlyList<PF2eVec>, Task<PF2eVec?>> _destination =
            (_, _, tiles) => Task.FromResult<PF2eVec?>(tiles.Count > 0 ? tiles[tiles.Count / 2] : null);
        private readonly Func<ICharacter, IReadOnlyList<ICharacter>, Task<ICharacter>> _target = (_, t) => Task.FromResult(t[0]);
        private readonly Func<ICharacter, string, IReadOnlyList<WeaponInstance>, Task<WeaponInstance>> _weapon = (_, _, w) => Task.FromResult(w[0]);
        private readonly Func<ICharacter, IReadOnlyList<MovementMode>, Task<MovementMode?>> _mode = (_, m) => Task.FromResult<MovementMode?>(m[0]);
        private readonly EncounterChoices _choices;

        /// <param name="choices">The choice points of the encounter the cast runs in.</param>
        public PlayerChoices(EncounterChoices choices)
        {
            _choices = choices;
            choices.OptionRequested += _option;
            choices.ItemRequested += _item;
            choices.DestinationRequested += _destination;
            choices.TargetRequested += _target;
            choices.WeaponRequested += _weapon;
            choices.MovementModeRequested += _mode;
        }

        public void Dispose()
        {
            _choices.OptionRequested -= _option;
            _choices.ItemRequested -= _item;
            _choices.DestinationRequested -= _destination;
            _choices.TargetRequested -= _target;
            _choices.WeaponRequested -= _weapon;
            _choices.MovementModeRequested -= _mode;
        }
    }
}
