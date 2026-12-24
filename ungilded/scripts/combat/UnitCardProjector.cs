using System.Linq;
using Ungilded.UI;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// The FFT unit cards: the hero card bottom left, and the band on the centre axis with the attacker
/// card bottom left, the target card bottom right and the roll row between them, above a docked
/// reaction prompt. On turns that show the action bar the roll row sits above the bar's stack.
/// </summary>
public partial class UnitCardProjector : Node
{
    [Export] public UnitInspectPanel HeroCard { get; set; } = null!;
    [Export] public UnitInspectPanel ActorCard { get; set; } = null!;
    [Export] public UnitInspectPanel TargetCard { get; set; } = null!;
    [Export] public DiceRollPanel Dice { get; set; } = null!;
    [Export] public ActionBar ActionBar { get; set; } = null!;
    [Export] public ReactionPromptPanel ReactionPrompt { get; set; } = null!;
    [Export] public HudRoot Hud { get; set; } = null!;
    [Export] public HudSelection Selection { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    /// <summary>Pixels between the roll row and the bar or docked prompt under it.</summary>
    [Export] public float BandGap { get; set; } = 8;

    private float _rollRestBottom;
    private float _rollWidth;

    /// <summary>Narrowest the roll row gets between the menu and the target card.</summary>
    [Export] public float MinRollWidth { get; set; } = 520f;

    /// <summary>The units the band's two cards show now, or null.</summary>
    public ICharacter? ActorCardUnit { get; private set; }
    public ICharacter? TargetCardUnit { get; private set; }

    public override void _Ready()
        => (_rollRestBottom, _rollWidth) = (Dice.OffsetBottom, Dice.CustomMinimumSize.X);

    private static float CardRight(Control card) => card.IsVisibleInTree() ? card.GetGlobalRect().End.X : 0;

    private CombatSession? Session => Encounter.Session;

    public bool EnemyTurnShowing => Session?.CurrentActor is { TeamId: not 1 } && !Selection.Finished && !Selection.IntroPlaying;

    /// <summary>The hero card shows the pinned hero, else the ally whose turn it is while the command
    /// menu beside the card is open (the menu has no name, so the card names its owner), else the
    /// focused party member, else the actor; a hovered or focused unit goes to the target card
    /// (<see cref="RefreshBand"/>). On an enemy turn the band's attacker card takes the left
    /// corner, so the hero card stays hidden.</summary>
    public void Refresh()
    {
        if (Session is not { } session) { HeroCard.Render(null); ClearBand(); return; }
        ICharacter? shown = null;
        if (Selection.PinnedHero != null)
            shown = Selection.PinnedHero;
        else if (ActionBar.Visible && session.CurrentActor is { TeamId: 1 } commanded && commanded.Health?.IsAlive == true)
            shown = commanded;
        else if (Selection.FocusedMember is { } focused && Board.Units.TryGetValue(focused, out var focusedUnit))
            shown = focusedUnit.Character;
        else if (session.CurrentActor is { TeamId: 1 } actor && actor.Health?.IsAlive == true)
            shown = actor;
        bool hidden = Selection.PinnedHero == null && (EnemyTurnShowing || Selection.PromptOpen);
        HeroCard.Render(shown == null || hidden ? null : InspectFor(session, shown));
        RefreshBand();
    }

    /// <summary>FFT forecast: on an enemy turn the band shows the acting enemy and its target; on a
    /// player turn the target card shows the unit the player is aiming at, else the hovered unit.</summary>
    public void RefreshBand()
    {
        var session = Session;
        var actor = session?.CurrentActor;
        // During a reaction prompt, on any turn, the reactor is the one acting: it takes the left
        // card and the creature that set it off the right.
        ICharacter? reactor = Selection.PromptOpen && !Selection.Finished && Selection.ReactorId is { } rid
            && Board.Units.TryGetValue(rid, out var r) ? r.Character : null;
        bool band = reactor != null || EnemyTurnShowing && actor?.Health?.IsAlive == true;
        var left = reactor ?? actor;
        // A pinned hero card takes the left corner from the band's attacker card.
        ActorCardUnit = band && Selection.PinnedHero == null ? left : null;
        ActorCard.Render(ActorCardUnit != null && session != null ? InspectFor(session, ActorCardUnit) : null);
        int? targetId = Selection.PinnedCreature?.UniqueId ?? (reactor != null ? Selection.ReactionSourceId ?? actor?.UniqueId
            : band ? Selection.ActionTargetId ?? Selection.ReactorId
            : Selection.PlayerTargetId ?? Selection.HoveredId ?? (ActionBar.Visible ? Selection.FocusedMember : null));
        ICharacter? target = targetId is { } id && Board.Units.TryGetValue(id, out var unit) ? unit.Character : null;
        TargetCardUnit = target != null && target != left && !Selection.Finished ? target : null;
        TargetCard.Render(TargetCardUnit != null && session != null ? InspectFor(session, TargetCardUnit) : null);
    }

    public void ClearBand()
    {
        ActorCardUnit = null;
        TargetCardUnit = null;
        ActorCard.Render(null);
        TargetCard.Render(null);
    }

    /// <summary>Pulse <paramref name="row"/> on each band card that shows <paramref name="creature"/>.
    /// False when no card shows it.</summary>
    public bool PulseKnowledgeRow(ICharacter creature, string row)
    {
        bool shown = ReferenceEquals(ActorCardUnit, creature) && ActorCard.PulseKnowledgeRow(row);
        shown |= ReferenceEquals(TargetCardUnit, creature) && TargetCard.PulseKnowledgeRow(row);
        return shown;
    }

    /// <summary>Keep the roll row above the action bar, or above a docked reaction prompt, and right
    /// of the open command menu, where it sits on the target card's bottom line, over the key hints.</summary>
    public void LayoutBand()
    {
        float height = Hud.Size.Y;
        float bottom = height + _rollRestBottom;
        if (ActionBar.Visible) bottom = ActionBar.DecisionTop - BandGap;
        // A prompt beside its trigger is up on the board; only a docked one takes the bottom centre.
        else if (ReactionPrompt.Visible && !ReactionPrompt.Pointing) bottom = ReactionPrompt.BoxRect.Position.Y - BandGap;
        // Centred, and pushed right by the menu or the cards. A long roll widens it up to the free room.
        float wanted = Mathf.Max(_rollWidth, Dice.ContentWidth);
        bool beside = ActionBar.MenuRight + BandGap > (Hud.Size.X - wanted) / 2 && ActionBar.MenuRight > 0;
        float free = Mathf.Max(beside ? ActionBar.MenuRight : 0, Mathf.Max(CardRight(HeroCard), CardRight(ActorCard))) + BandGap;
        float right = (TargetCard.IsVisibleInTree() ? TargetCard.GetGlobalRect().Position.X : Hud.Size.X) - BandGap;
        float room = Mathf.Max(MinRollWidth, right - free);
        Dice.Room = room;
        float width = Mathf.Min(room, wanted);
        float left = Mathf.Max(free, Mathf.Min((Hud.Size.X - width) / 2, right - width));
        if (beside) bottom = Mathf.Min(bottom, height + TargetCard.OffsetBottom);
        float offset = bottom - height;
        left -= Hud.Size.X / 2;
        if (Mathf.IsEqualApprox(offset, Dice.OffsetBottom) && Mathf.IsEqualApprox(left, Dice.OffsetLeft)
            && Mathf.IsEqualApprox(width, Dice.CustomMinimumSize.X)) return;
        Dice.CustomMinimumSize = Dice.CustomMinimumSize with { X = width };
        Dice.OffsetLeft = left;
        Dice.OffsetRight = left + width;
        Dice.OffsetBottom = offset;
        Dice.OffsetTop = offset;
    }

    /// <summary>Inspect view with the encounter letter, the portrait source, temporary HP, the
    /// shield and, for the acting hero, the action economy.</summary>
    private UnitInspectView InspectFor(CombatSession session, ICharacter character)
    {
        var view = WithDefenceReadouts(character, UnitInspectFactory.BuildInspectView(character, session.Knowledge, Board.Units.ShownHp(character)) with
        {
            Letter = session.Letters.LetterFor(character),
            BaseName = session.Letters.BaseNameFor(character),
            SpriteFolder = CombatBoard.EnemyFolderFor(session, character) ?? "",
            SharingText = session.Grid.SharingWith(character) is { Count: > 0 } others ? $"Same square: {string.Join(", ", others.Select(o => o.Name))}" : "",
        });
        // The command menu's top row shows the commanded hero's actions and reaction.
        if (character == session.CurrentActor && ActionBar.Visible)
            view = view with { Reaction = ReactionMark.None };
        else if (character == session.CurrentActor && character.CreatureStats == null)
            view = view with
            {
                ActionsRemaining = character.Actions?.TotalActionsRemaining ?? 0,
                MaxActions = character.Actions?.MaxBaseActions ?? 0,
            };
        return TutorialBridge.WithKnowledgeRows(session.Tutorial, session.Knowledge, character, view);
    }

    /// <summary>The card's temporary HP and shield lines read the live engine values, as the rest
    /// of the card does.</summary>
    private static UnitInspectView WithDefenceReadouts(ICharacter character, UnitInspectView view)
    {
        var shield = character.Equipment?.EquippedShield;
        return view with
        {
            TempHp = character.Health?.TempHP ?? 0,
            ShieldText = shield == null ? ""
                : shield.IsDestroyed ? "Shield Destroyed"
                : shield.IsBroken ? $"Shield {shield.CurrentHP}/{shield.MaxHP} Broken"
                : $"Shield {shield.CurrentHP}/{shield.MaxHP}",
            ShieldHover = shield == null ? ""
                : $"Shield Block Hardness {PF2e.Utilities.ShieldWeaponRules.GetBlockHardness(character)}. Broken at {shield.BrokenThreshold} HP or less.",
        };
    }
}
