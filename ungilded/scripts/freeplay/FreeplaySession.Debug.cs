using System;
using Godot;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    /// <summary>Developer level grant: retain resources and use the ordinary draft queue.</summary>
    internal bool DebugAdvancePartyLevel()
    {
        if (!OS.IsDebugBuild() || Progress.Run == null || Run.Defeated || Run.Level >= Rules.MaxLevel
            || Run.Drafts.Count > 0) return false;
        Capture();
        Run.Level++;
        Rebuild();
        QueueDrafts(Run.Level);
        Capture();
        return true;
    }

    internal bool DebugRestoreParty()
    {
        if (!OS.IsDebugBuild() || Progress.Run == null || Run.Defeated) return false;
        RestorePartyResources(TimeSpan.FromHours(Rules.TravelRestHours));
        Capture();
        return true;
    }
}
