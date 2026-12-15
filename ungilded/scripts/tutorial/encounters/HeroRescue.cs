using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Rules;
using Ungilded.Story;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// The safety net's rescue in one fight. The first time a hero drops to 0 HP, the other hero, if
/// conscious, brings them back at once, free of actions and items. The drop is read from the
/// presented DamageDealt (its DamageResult going from above 0 HP to 0) at the
/// <see cref="TutorialHooks.AfterEventPresented"/> pause point, so the drop has played and the next
/// action has not resolved. The camera frames the two heroes and holds on the drop for
/// <see cref="SafetyNet.RescueLeadSeconds"/>, so the Dying badge shows; the rescuer's bark plays,
/// and the Friend lobs a draught. The heal goes through Health.Heal, so Dying ends and Wounded comes
/// as the rules have it, and the runner plays it as an ordinary Healed event: the Treat Wounds
/// effect, the heal number and the log row. Then the run's first rescue shows the tip beside the
/// hero's card. The rescued hero wakes as the rules have it: still prone, its dropped items on its
/// square; Stand and Pick Up cost their actions. At a turn start the net's first-time tips can name
/// those (<see cref="SafetyNet.ProneTip"/>, <see cref="SafetyNet.DroppedItemTip"/>). Once per hero;
/// a restart makes a new stage and a new rescue.
/// </summary>
internal sealed class HeroRescue
{
    /// <summary>The id of the tip after the run's first rescue.</summary>
    internal const string TipId = "rescue_tip";

    /// <summary>The id of the tip when a rescued hero first starts a turn prone.</summary>
    internal const string ProneTipId = "rescue_prone_tip";

    /// <summary>The id of the tip when a hero first starts a turn with a dropped item on the floor.</summary>
    internal const string DroppedItemTipId = "dropped_item_tip";

    private readonly EncounterStage _stage;
    private readonly SafetyNet _net;
    private readonly Func<string, bool> _claimTip;
    private readonly HashSet<ICharacter> _rescued = new();

    /// <param name="claimTip">True the first time a tip id is asked for in a run, so each tip shows once.</param>
    public HeroRescue(EncounterStage stage, SafetyNet net, Func<string, bool> claimTip)
    {
        _stage = stage;
        _net = net;
        _claimTip = claimTip;
    }

    /// <summary>The heroes rescued in this fight.</summary>
    public IReadOnlyCollection<ICharacter> Rescued => _rescued;

    /// <summary>A rescue finished: the fallen hero, the rescuer and the HP restored.</summary>
    public event Action<ICharacter, ICharacter, int>? Done;

    public async Task OnEventPresented(BattleEvent evt)
    {
        if (!_net.Rescue || evt.Type != BattleEventType.DamageDealt
            || evt.Damage is not { HpBefore: > 0, HpAfter: <= 0 } || evt.Target is not { } fallen) return;
        var rescuer = ReferenceEquals(fallen, _stage.Player) ? _stage.Friend
            : ReferenceEquals(fallen, _stage.Friend) ? _stage.Player : null;
        if (rescuer == null || _rescued.Contains(fallen) || !ZeroHpWake.IsDown(fallen) || !Conscious(rescuer)) return;
        _rescued.Add(fallen);
        await Rescue(fallen, rescuer);
    }

    /// <summary>A hero's turn start: the first-time tips for a rescued hero still prone and for a
    /// dropped item on the floor. Empty tips show nothing.</summary>
    public async Task OnTurnStarted(ICharacter unit)
    {
        if (!ReferenceEquals(unit, _stage.Player) && !ReferenceEquals(unit, _stage.Friend)) return;
        if (_rescued.Contains(unit) && unit.Conditions?.HasCondition(Condition.Prone) == true)
            await FirstTip(ProneTipId, unit, _net.ProneTip);
        if (_stage.Session.Query(() => PickUpAction.HasDroppedItems(unit)))
            await FirstTip(DroppedItemTipId, unit, _net.DroppedItemTip);
    }

    private async Task FirstTip(string id, ICharacter hero, string text)
    {
        if (text.Length == 0 || !_claimTip(id)) return;
        await _stage.Rule(id, TutorialFocus.HpBar(hero), text);
    }

    private async Task Rescue(ICharacter fallen, ICharacter rescuer)
    {
        _stage.Scene.FrameUnits(rescuer, fallen);
        if (_net.RescueLeadSeconds > 0) await _stage.Delay(_net.RescueLeadSeconds);
        bool friend = ReferenceEquals(rescuer, _stage.Friend);
        await _stage.Say(friend ? _net.FriendRescueBark : _net.PlayerRescueBark);
        if (friend) await _stage.Scene.PresentLob(rescuer, fallen);

        var session = _stage.Session;
        int before = fallen.Health.CurrentHP;
        session.Run(() => fallen.Health.Heal(session.Runtime!.Random.Roll(DiceFormula.Parse(_net.RescueHealing)).Total, rescuer));
        int healed = fallen.Health.CurrentHP - before;
        await session.PresentPendingHealth(fallen, rescuer);
        if (_net.RescueHoldSeconds > 0)
        {
            // The heal's own beat ends before the bandage is tied; the camera stays for it.
            _stage.Scene.FrameUnits(rescuer, fallen);
            await _stage.Delay(_net.RescueHoldSeconds);
            _stage.Scene.UnframeUnits();
        }
        Done?.Invoke(fallen, rescuer, healed);

        if (_net.RescueTip.Length > 0 && _claimTip(TipId))
            await _stage.Rule(TipId, TutorialFocus.HpBar(fallen), _net.RescueTip);
    }

    private static bool Conscious(ICharacter hero)
        => hero.Health is { CurrentHP: > 0, IsDead: false } && hero.Conditions?.HasCondition(Condition.Unconscious) != true;
}
