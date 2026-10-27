using System.Collections.Generic;
using PF2e.Actions;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    /// <summary>Carried light chips. Each shows only while its action is possible.</summary>
    private static IEnumerable<SkillActionDefinition> LightDefinitions()
    {
        yield return ItemSelfAction(() => new IgniteLightAction());
        yield return ItemSelfAction(() => new DouseLightAction());
        yield return ItemSelfAction(() => new DropLightAction());
        yield return ItemSelfAction(() => new PickUpLightAction());
    }
}
