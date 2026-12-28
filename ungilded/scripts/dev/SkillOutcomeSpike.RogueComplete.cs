using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckCompletedRogueRange()
    {
        Check("All thirteen rogue level-six source feats have Core implementations", RogueFeatCatalog.Definitions.Count(row => row.Level == 6) == 13);
        Check("All forty-six rogue source feats through level six are roster options", FreeplayOptions.All.Count(option => option.Slot == FreeplayOptions.Class
            && option.Level <= 6 && option.Heroes.Contains("elara")) == 46);
    }
}
