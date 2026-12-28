using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using Ungilded.Rules;

namespace Ungilded.Combat;

/// <summary>
/// The single place that knows each skill chip. Add an action here and the action bar, the
/// targeting, the gating text, the executor dispatch and the controller all follow.
/// </summary>
internal static partial class SkillActionCatalog
{
    /// <summary>A scan radius that covers the whole board, for a chip whose target filter decides.</summary>
    private const int AnyRange = int.MaxValue;

    /// <summary>
    /// Every chip, basic actions first in action-bar order. Trip/Demoralize/Battle Medicine/Recall
    /// Knowledge (skills) and Shove/Tumble Through/Seek (maneuvers) target another creature;
    /// Parry/Reload are self-actions. Lunge/Sudden Charge/Shielded Stride are feat-granted.
    /// </summary>
    internal static readonly IReadOnlyList<SkillActionDefinition> All = Definitions();

    private static readonly SkillActionIndex Index = new(All);

    internal static readonly IReadOnlyList<SkillActionDefinition> Basic = All.Where(d => !d.GrantedOnly).ToArray();

    internal static SkillActionDefinition? Get(string id) => Index.Get(ActionOptionIds.ActionId(id));

    internal static string? IdForGrantedAction(BaseAction action) => Index.IdFor(action);
}
