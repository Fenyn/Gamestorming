using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>The page of what the heroes carry on a trip from home.</summary>
public partial class FreeplayDirector
{
    [Export] public PacksPage? Packs { get; set; }

    private const string PacksWord = "Packs";

    private void WirePacks()
    {
        if (Packs == null) return;
        Packs.Changed += () => Guard(Save);
        Packs.Closed += () => { if (_ui.Visible) Guard(ShowRun); };
    }

    /// <summary>Open the page by itself while there are finds that would encumber someone.</summary>
    private void OfferFinds()
    {
        if (Packs is not { Visible: false } page || !_loaded || _opening || Session.Progress.Run is not { Defeated: false } || Session.Finds.Count == 0) return;
        bool onScreen = _ui.Visible && _runScreen.Visible && LoadingScreen.Current == null && (Session.Run.Current == null || Session.Run.CurrentResolved);
        // All of a burst comes in before the page asks who carries it.
        if (FieldIsFree ? Pickup is not { Busy: true } : onScreen) page.Open(Session);
    }

    private void AddPacksButton()
    {
        if (Packs != null && Session.Run.Haul != null) Button(_footer, PacksWord, () => Packs.Open(Session));
    }
}
