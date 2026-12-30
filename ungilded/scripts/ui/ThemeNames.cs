namespace Ungilded.UI;

/// <summary>
/// String consts for the theme type variations that scripts assign at runtime. Typos in variation
/// names fail silently to the base style, so no literal variation strings in scripts — always
/// reference through this class. Variations only ever set in .tscn files are not listed here; the
/// scene is their single reference.
/// </summary>
public static class ThemeNames
{
    public const string AccentButton = "AccentButton";
    public const string MapNode = "MapNode";
    public const string Keycap = "Keycap";
    public const string ChipLabel = "ChipLabel";
    public const string HintLabel = "HintLabel";
    public const string EmphasisLabel = "EmphasisLabel";
    public const string PipFilled = "PipFilled";
    public const string PipSpent = "PipSpent";
    public const string PipPreview = "PipPreview";
    public const string PipDisabled = "PipDisabled";
    public const string TurnChipAlly = "TurnChipAlly";
    public const string HintKeycap = "HintKeycap";
    public const string HintKeycapLabel = "HintKeycapLabel";
    public const string HintRowLabel = "HintRowLabel";
    public const string CommandButton = "CommandButton";
    public const string CommandLabel = "CommandLabel";
    public const string CommandLabelDisabled = "CommandLabelDisabled";
    /// <summary>The label of the row whose sub-menu is open, on the light pressed row.</summary>
    public const string CommandLabelOpen = "CommandLabelOpen";
    public const string CommandKey = "CommandKey";
    public const string TimelineNumberAlly = "TimelineNumberAlly";
    public const string TimelineNumberEnemy = "TimelineNumberEnemy";
    public const string TurnChipEnemy = "TurnChipEnemy";
    public const string TurnChipActive = "TurnChipActive";
    public const string TurnChipDelayed = "TurnChipDelayed";
    public const string TurnChipPick = "TurnChipPick";
    public const string HpBarAlly = "HpBarAlly";
    public const string HpBarEnemy = "HpBarEnemy";
    public const string HpBarHigh = "HpBarHigh";
    public const string HpBarMid = "HpBarMid";
    public const string HpBarLow = "HpBarLow";
    public const string RosterCard = "RosterCard";
    public const string RosterCardSelected = "RosterCardSelected";
    public const string RosterCardLocked = "RosterCardLocked";
    public const string CardRoleLabel = "CardRoleLabel";
    public const string HudInset = "HudInset";
    public const string SheetBoxKey = "SheetBoxKey";
    public const string SheetKeyValue = "SheetKeyValue";
    public const string SheetValue = "SheetValue";
    public const string TipTag = "TipTag";
    public const string TutorialCallout = "TutorialCallout";
    public const string TipMetaLabel = "TipMetaLabel";
    public const string TipBody = "TipBody";
    public const string SheetBoxHeadline = "SheetBoxHeadline";
    public const string RuleAccent = "RuleAccent";
    public const string RuleLine = "RuleLine";
    public const string RowLabel = "RowLabel";
    public const string SheetCaption = "SheetCaption";
    public const string SheetCaptionSmall = "SheetCaptionSmall";
    public const string TraitChip = "TraitChip";
    public const string TipFooter = "TipFooter";
    public const string MapHpHigh = "MapHpHigh";
    public const string MapHpMid = "MapHpMid";
    public const string MapHpLow = "MapHpLow";
    public const string MapLegend = "MapLegend";
    public const string MapWardValue = "MapWardValue";
    public const string MapWardPreviewValue = "MapWardPreviewValue";
    public const string EventOption = "EventOption";
    public const string EventOptionSelected = "EventOptionSelected";
    public const string EventCaption = "EventCaption";
    public const string EventBody = "EventBody";
    public const string PartyChip = "PartyChip";
    public const string PartyChipActive = "PartyChipActive";
    public const string ReactionReady = "ReactionReady";
    public const string ReactionSpent = "ReactionSpent";
    public const string ClearPanel = "ClearPanel";
    public const string CaptionDisabled = "CaptionDisabled";
    public const string HeadingLabel = "HeadingLabel";
    public const string HeadingLabelDisabled = "HeadingLabelDisabled";
    public const string FeatCardLocked = "FeatCardLocked";
    public const string MemberAlert = "MemberAlert";
    public const string ScreenScrim = "ScreenScrim";
    public const string FrameTab = "FrameTab";
    public static string MapHpBarFor(float ratio)
        => ratio > 0.5f ? MapHpHigh : ratio > 0.25f ? MapHpMid : MapHpLow;

    /// <summary>The party menu (assets/ui/party_menu_theme.tres). A row's and a count's lit and dim looks add
    /// "Lit", "Dim" or "LitDim".</summary>
    public const string PartyCount = "PartyCount";
    public const string PartyPlate = "PartyPlate";
    public const string PartyPlateLit = "PartyPlateLit";
    public const string PartyText = "PartyText";
    public const string PartyMuted = "PartyMuted";
    public const string PartyAlert = "PartyAlert";
    public const string PartyPop = "PartyPop";
    public const string PartyPopBad = "PartyPopBad";
    public const string PartyName = "PartyName";
    public const string PartyNameDim = "PartyNameDim";
    /// <summary>A name in a list of what can be done, when it can't be done now.</summary>
    public const string ListNameDim = "ListNameDim";
    public const string PartyNumberShort = "PartyNumberShort";
    public const string PartyStepDone = "PartyStepDone";
    public const string PartyStepNext = "PartyStepNext";
    public const string PartySmall = "PartySmall";
    public const string PartyValue = "PartyValue";
    public const string PartyValueUp = "PartyValueUp";
    public const string PartyValueDown = "PartyValueDown";

    /// <summary>Freeplay setup screens, in the party menu theme.</summary>
    public const string SetupText = "SetupText";
    public const string SetupBody = "SetupBody";
    public const string SetupSmall = "SetupSmall";
    public const string SetupAct = "SetupAct";
    /// <summary>The button that accept presses, while the focus is in a list.</summary>
    public const string SetupActOn = "SetupActOn";
    public const string SetupRows = "SetupRows";
    public const string SetupGrid = "SetupGrid";
    public const string SetupHeading = "SetupHeading";

    /// <summary>HP-bar variation for a remaining-HP ratio — same 0.5 / 0.25 thresholds as
    /// <see cref="UiColors.HpFillColor"/>.</summary>
    public static string HpBarFor(float ratio)
        => ratio > 0.5f ? HpBarHigh : ratio > 0.25f ? HpBarMid : HpBarLow;
}
