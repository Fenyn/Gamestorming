using System.Collections.Generic;
using System.Linq;
using Ungilded.UI;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// The FFT unit cards: the hero card and the attacker card bottom left, and the target card, which
/// <see cref="BoardCardPresenter"/> places on the board beside its creature.
/// </summary>
public partial class UnitCardProjector : Node
{
    [Export] public UnitInspectPanel HeroCard { get; set; } = null!;
    [Export] public UnitInspectPanel ActorCard { get; set; } = null!;
    [Export] public UnitInspectPanel TargetCard { get; set; } = null!;
    [Export] public DiceRollPanel Dice { get; set; } = null!;
    [Export] public ActionBar ActionBar { get; set; } = null!;
    [Export] public HudSelection Selection { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    /// <summary>The units the band's two cards show now, or null.</summary>
    public ICharacter? ActorCardUnit { get; private set; }
    public ICharacter? TargetCardUnit { get; private set; }

    /// <summary>Raised after the band's two cards render.</summary>
    public event System.Action? BandChanged;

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
        else if (ActionBar.Visible && session.CurrentActor is { TeamId: 1 } commanded && !Board.Units.ShownDead(commanded))
            shown = commanded;
        else if (Selection.FocusedMember is { } focused && Board.Units.TryGetValue(focused, out var focusedUnit))
            shown = focusedUnit.Character;
        else if (session.CurrentActor is { TeamId: 1 } actor && !Board.Units.ShownDead(actor))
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
        bool band = reactor != null || EnemyTurnShowing && actor != null && !Board.Units.ShownDead(actor);
        var left = reactor ?? actor;
        // A pinned hero card takes the left corner from the band's attacker card.
        ActorCardUnit = band && Selection.PinnedHero == null ? left : null;
        ActorCard.Render(ActorCardUnit != null && session != null ? InspectFor(session, ActorCardUnit) : null);
        int? targetId = Selection.PinnedCreature?.UniqueId ?? (reactor != null ? Selection.ReactionSourceId ?? actor?.UniqueId
            : band ? Selection.ActionTargetId ?? Selection.ReactorId
            : Selection.GroupAim ? null
            : Selection.PreviewTargetId ?? Selection.PlayerTargetId ?? Selection.ResolvingTargetId ?? Selection.HoveredId
                ?? (ActionBar.Visible ? Selection.FocusedMember : null));
        // A creature the action killed keeps its card until the action has played out.
        bool struck = band || targetId == Selection.ResolvingTargetId;
        ICharacter? target = targetId is not { } id ? null : (struck ? Board.Units.Shown(id) : Board.Units.GetValueOrDefault(id))?.Character;
        TargetCardUnit = target != null && target != left && !Selection.Finished ? target : null;
        TargetCard.Render(TargetCardUnit != null && session != null ? InspectFor(session, TargetCardUnit) : null);
        BandChanged?.Invoke();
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

    /// <summary>A forecast or a sub-menu that opens over the roll in the log ends its hold.</summary>
    public void ClearRollPanel()
    {
        if (!Dice.Visible || !ActionBar.Visible) return;
        var row = Dice.GetGlobalRect();
        bool forecast = ActionBar.Decision.IsVisibleInTree() && ActionBar.Decision.GetGlobalRect().Intersects(row);
        if (forecast || ActionBar.MenuRect.Intersects(row)) Dice.Yield();
    }

    /// <summary>Inspect view with the encounter letter, the portrait source, temporary HP, the
    /// shield and, for the acting hero, the action economy.</summary>
    private UnitInspectView InspectFor(CombatSession session, ICharacter character)
    {
        var view = WithDefenceReadouts(character, UnitInspectFactory.BuildInspectView(character, session.Knowledge, Board.Units.ShownHp(character),
            Board.Units.Shown(character.UniqueId)?.Badges.Marks) with
        {
            Letter = session.Letters.LetterFor(character),
            BaseName = session.Letters.BaseNameFor(character),
            SpriteFolder = Board.Units.Shown(character.UniqueId)?.ShapeFolder ?? CombatBoard.EnemyFolderFor(session, character) ?? "",
            SharingText = session.Grid.SharingWith(character) is { Count: > 0 } others ? $"Same square: {string.Join(", ", others.Select(o => o.Name))}" : "",
        });
        view = AcInStep(character, view);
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

    private readonly Dictionary<int, (int Ac, string Text)> _ac = new();

    /// <summary>A condition changes the AC as the action resolves. The card keeps the old AC until the board has shown
    /// the condition.</summary>
    private UnitInspectView AcInStep(ICharacter character, UnitInspectView view)
    {
        bool shown = Board.Units.Shown(character.UniqueId)?.Badges.Marks is not { } marks || marks.Select(mark => mark.Label).SequenceEqual(ConditionMarks.Labels(character));
        if (!shown && _ac.TryGetValue(character.UniqueId, out var ac)) return view with { Ac = ac.Ac, AcText = ac.Text };
        _ac[character.UniqueId] = (view.Ac, view.AcText);
        return view;
    }

    /// <summary>The card's temporary HP follows the board. The shield line reads the live engine values.</summary>
    private UnitInspectView WithDefenceReadouts(ICharacter character, UnitInspectView view)
    {
        var shield = character.Equipment?.EquippedShield;
        return view with
        {
            TempHp = Board.Units.Shown(character.UniqueId)?.ShownTempHp ?? character.Health?.TempHP ?? 0,
            ShieldText = shield == null ? ""
                : shield.IsDestroyed ? "Shield Destroyed"
                : shield.IsBroken ? $"Shield {shield.CurrentHP}/{shield.MaxHP} Broken"
                : $"Shield {shield.CurrentHP}/{shield.MaxHP}",
            ShieldHover = shield == null ? ""
                : $"Shield Block Hardness {PF2e.Utilities.ShieldWeaponRules.GetBlockHardness(character)}. Broken at {shield.BrokenThreshold} HP or less.",
        };
    }
}
