using Godot;
using Ungilded.Story;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// House rules that keep the heroes alive while the fights teach the rules (plan:
/// design/onboarding/sewer_polish.md, A): the rescue at 0 HP, the dying cap, the Defeat banner
/// before a restart, and what a won fight gives back. A new resource has every rule off, which is
/// the rule as written.
/// </summary>
[GlobalClass]
public partial class SafetyNet : Resource
{
    [ExportGroup("Rescue")]
    /// <summary>The first time a hero drops to 0 HP in a fight, the other hero, if conscious, heals
    /// them at once. It costs no action and no item. The rescued hero wakes prone and empty-handed,
    /// as the rules have it.</summary>
    [Export] public bool Rescue { get; set; }

    /// <summary>The HP the rescue restores, as dice ("1d6", a minor Elixir of Life).</summary>
    [Export] public string RescueHealing { get; set; } = "";

    /// <summary>Seconds the drop holds on the board before the rescue starts, so the Dying badge
    /// shows before the draught flies.</summary>
    [Export] public float RescueLeadSeconds { get; set; }

    /// <summary>Seconds the camera stays on the two heroes after the heal, so the bandage reads.</summary>
    [Export] public float RescueHoldSeconds { get; set; }

    /// <summary>What the Player says as he rescues the Friend. Empty says nothing.</summary>
    [Export] public DialogueSequence? PlayerRescueBark { get; set; }

    /// <summary>What the Friend says as she rescues the Player. Empty says nothing.</summary>
    [Export] public DialogueSequence? FriendRescueBark { get; set; }

    /// <summary>The tip beside the rescued hero's card after the run's first rescue. Empty shows none.</summary>
    [Export(PropertyHint.MultilineText)] public string RescueTip { get; set; } = "";

    /// <summary>The run's first tip when a rescued hero starts a turn prone. Empty shows none.</summary>
    [Export(PropertyHint.MultilineText)] public string ProneTip { get; set; } = "";

    /// <summary>The run's first tip when a hero starts a turn with a dropped item on the floor. Empty
    /// shows none.</summary>
    [Export(PropertyHint.MultilineText)] public string DroppedItemTip { get; set; } = "";

    [ExportGroup("Dying")]
    /// <summary>The highest dying value a hero reaches in these fights. 0 keeps the rule as written.</summary>
    [Export] public int MaxDying { get; set; }

    /// <summary>The hover on a capped hero's Dying badge. Empty shows none.</summary>
    [Export(PropertyHint.MultilineText)] public string DyingCapHover { get; set; } = "";

    [ExportGroup("Defeat")]
    /// <summary>A lost fight shows the Defeat banner and waits for its button before the restart.</summary>
    [Export] public bool DefeatBanner { get; set; }

    /// <summary>The Defeat banner's button text. Empty keeps the banner's own text.</summary>
    [Export] public string DefeatButtonText { get; set; } = "";

    [ExportGroup("After a win")]
    /// <summary>After a won fight both heroes return to full HP, a hero at 0 HP included, with no
    /// check. The Treat Wounds rules below then have no use. With both off, HP carries over and a hero at 0 HP
    /// gets up with 1.</summary>
    [Export] public bool HealToFullAfterWin { get; set; }

    [ExportGroup("Treat Wounds")]
    /// <summary>After a won fight a hero at 0 HP returns to 1 HP (the unconscious rule), then the
    /// hero who was conscious at the win with the best Medicine treats each hero below full HP.</summary>
    [Export] public bool TreatWoundsAfterWin { get; set; }

    /// <summary>Most Treat Wounds attempts on one patient after a win, 10 minutes each; they stop at
    /// full HP. Repeats need the waived immunity.</summary>
    [Export(PropertyHint.Range, "1,10,1")] public int TreatWoundsTries { get; set; } = 1;

    /// <summary>Treat Wounds goes ahead within the patient's hour of immunity.</summary>
    [Export] public bool WaiveTreatWoundsImmunity { get; set; }

    /// <summary>A Treat Wounds critical failure heals nothing and deals no damage.</summary>
    [Export] public bool HarmlessTreatWoundsCriticalFailure { get; set; }
}
