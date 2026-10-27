using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private void CampAccess(Node parent, FreeplayAccess access, Action? acquire = null)
    {
        CampFields(parent, new("Library", access.Owned ? "Unlocked" : "Locked"));
        if (!access.Owned)
        {
            CampFields(parent, new("Unlock", access.Method));
            if (access.Alternative.Length > 0) CampFields(parent, new("Or", access.Alternative));
            if (access.Cost.HasValue)
            {
                CampFields(parent, new("Points", access.Balance!.Value.ToString()));
                if (access.Shortfall > 0) CampFields(parent, new("Shortfall", $"{access.Shortfall} points"));
            }
        }
        if (acquire != null) Button(parent, access.Action, () =>
        {
            if (access.CanAcquire) acquire();
        }, disabled: !access.CanAcquire);
    }

    private void CampRequirements(Node parent, IEnumerable<string> requirements, string label = "Requires")
    {
        var values = requirements.Distinct().ToArray();
        if (values.Length > 0) CampFields(parent, new(label, string.Join("\n", values)));
    }

    private static string OptionContext(FreeplayOption option, FreeplayAccess access)
        => $"Level {option.Level}" + (access.Owned ? "" : option.Boss != null
            ? $" / {FreeplayAccess.BossName(option.Boss)} boss" : $" / {access.Cost} points");

    private void CampFeatRequirements(Node parent, FreeplayOption option)
    {
        CampFields(parent, new("Feat slot", $"Level {option.Level}+"));
        if (option.Heroes.Length > 0)
            CampFields(parent, new("Classes", string.Join(", ", option.Heroes.Select(id => FreeplayRoster.Find(id).Class).Distinct())));
        CampRequirements(parent, FreeplayOptionRequirements.Describe(option)
            .Where(value => value != $"Level {option.Level}"));
    }
}
