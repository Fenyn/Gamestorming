using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Spellcasting.Summoning.Extra;
using PF2e.Spellcasting.Sustain;

namespace Ungilded.Combat;

/// <summary>The token of each Ghostly Carrier while its spell lasts.</summary>
public partial class CombatScene
{
    private CarrierTokens _carriers = null!;

    private void WireCarriers()
    {
        _carriers = new CarrierTokens { Name = "CarrierTokens" };
        AddChild(_carriers);
        _carriers.Appeared += OnCarrierAppeared;
        _carriers.Lost += carrier => { if (_session is { } session && session.Fields(carrier)) ClearToken(session, carrier); };
    }

    private void OnCarrierAppeared(ICharacter caster, ICharacter carrier)
    {
        var session = _session;
        if (session == null || ActiveSpell.Of(caster).FirstOrDefault(s => s.Behavior is GhostlyCarrierBehavior) is not { } spell) return;
        session.AdoptSummon(carrier);
        if (_board.Units.For(carrier) == null) AddUnitVisual(carrier);
        _presenter.PlaySummoning(spell.Action as SpellCastAction, caster, carrier);
        _ruleViews?.MarkTokensDirty();
        // Core kills the carrier when the spell ends. One that no hit destroyed leaves the board before that, with no death shown.
        spell.OnEnd(() =>
        {
            if (ReferenceEquals(session, _session) && session.Fields(carrier) && carrier.Health.CurrentHP > 0) ClearToken(session, carrier);
        });
    }
}
