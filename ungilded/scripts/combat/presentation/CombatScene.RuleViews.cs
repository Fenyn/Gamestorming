using PF2e.Actions;
using PF2e.Companions;
using PF2e.Spellcasting.Summoning;
using PF2e.Spellcasting.Summoning.Extra;
using PF2e.Spellcasting.Sustain;
using Ungilded.Terrain;

namespace Ungilded.Combat;

/// <summary>
/// The board's rule views (<see cref="BoardRuleViews"/>) and the tokens of creatures that join or
/// leave mid-fight: spell summons and a recalled familiar.
/// </summary>
public partial class CombatScene
{
    private BoardRuleViews? _ruleViews;
    private bool _summonsWired;
    private readonly RiderTokens _riders = new() { Name = "RiderTokens" };
    private readonly NarrowBodies _narrow = new() { Name = "NarrowBodies" };

    /// <summary>The rule views of the board. Dev spikes read their counts.</summary>
    public BoardRuleViews? RuleViews => _ruleViews;

    /// <summary>Call once per encounter, after the tokens spawn.</summary>
    private void InstallRuleViews(CombatSession session, TerrainHeightMap heights)
    {
        if (_ruleViews == null)
        {
            _ruleViews = new BoardRuleViews { Name = "RuleViews", Auras = GetNode<AuraFieldView>("%AuraFields"), Lights = GetNode<BoardLightView>("%BoardLights") };
            AddChild(_ruleViews);
        }
        _ruleViews.Begin(session, _board.Units, heights);
        if (!_summonsWired)
        {
            _summonsWired = true;
            SummonSpellBehavior.Summoned += OnSummoned;
            SummonSpellBehavior.Departed += OnDeparted;
            ExtraMinions.Appeared += OnSummoned;
            ExtraMinions.Departed += OnDeparted;
            WireCarriers();
            AddChild(_riders);
            AddChild(_narrow);
            _encounter.Stopping += UnhookFamiliars;
            TreeExiting += () =>
            {
                SummonSpellBehavior.Summoned -= OnSummoned;
                SummonSpellBehavior.Departed -= OnDeparted;
                ExtraMinions.Appeared -= OnSummoned;
                ExtraMinions.Departed -= OnDeparted;
                UnhookFamiliars();
            };
        }
        _carriers.Begin(session, _board.Units);
        _riders.Begin(session, _board);
        _narrow.Begin(_board);
        UnhookFamiliars();
        foreach (var bond in session.Familiars)
        {
            var familiar = bond;
            void Recalled(FamiliarBond b) => OnFamiliarRecalled(session, b);
            familiar.Recalled += Recalled;
            _familiarUnhooks.Add(() => familiar.Recalled -= Recalled);
        }
    }

    private readonly System.Collections.Generic.List<System.Action> _familiarUnhooks = new();

    private void UnhookFamiliars()
    {
        foreach (var unhook in _familiarUnhooks) unhook();
        _familiarUnhooks.Clear();
    }

    private void OnSummoned(ActiveSpell spell, Companion companion)
    {
        var session = _session;
        if (session == null || _presenter == null || !session.Fields(spell.Caster)) return;
        var creature = companion.Creature;
        session.AdoptSummon(creature);
        if (_board.Units.For(creature) == null) AddUnitVisual(creature);
        _presenter.PlaySummoning(spell.Action as SpellCastAction, spell.Caster, creature);
        _ruleViews?.MarkTokensDirty();
    }

    private void OnDeparted(ActiveSpell spell, Companion companion)
    {
        var session = _session;
        var creature = companion.Creature;
        if (session == null || !session.Fields(creature)) return;
        ClearToken(session, creature);
    }

    private void ClearToken(CombatSession session, PF2e.Core.ICharacter creature)
    {
        session.ReleaseSummon(creature);
        _board.Units.Remove(creature.UniqueId);
        _projector.ForgetUnit(creature);
        _presenter?.RetireUnit(creature);
        _projector.RefreshBarVisibility();
    }

    /// <summary>Recall Familiar moves the familiar into its master's space with no move event.</summary>
    private void OnFamiliarRecalled(CombatSession session, FamiliarBond bond)
    {
        if (!ReferenceEquals(session, _session) || _board.Units.For(bond.Creature) is not { } token) return;
        token.PlaceOnGround(bond.Creature.GridPosition, _board.Heights);
        token.ShowAltitude(bond.Creature.AltitudeFeet);
    }
}
