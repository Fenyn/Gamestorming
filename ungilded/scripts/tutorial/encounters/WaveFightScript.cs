using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using EncounterOutcome = Ungilded.Story.EncounterOutcome;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// Plays a <see cref="WaveFight"/>: the heroes are the player's and go first, more enemies come in as each round starts, and the
/// fight stops where it stands the moment a hero drops or an enemy bites or grabs the Friend. The outcome is always
/// <see cref="EncounterOutcome.Victory"/>, which here only means that the story goes on: no banner shows and the fight is not
/// played again. Once it is off the board both heroes are on their feet and free.
/// </summary>
internal sealed partial class WaveFightScript : EncounterScript
{
    /// <summary>Seconds the camera stays on newcomers, and on the board once the fight has stopped.</summary>
    private const double ArrivalSeconds = 1.2;
    private const double LastSeconds = 1.2;

    internal const string ResistedTipId = "wave_resisted";
    internal const string ResistedTip = "Resistance. These undead take less damage from each weapon hit.";

    private readonly WaveFight _fight;
    private readonly List<ICharacter> _enemies = new();
    private readonly TaskCompletionSource _over = new(TaskCreationOptions.RunContinuationsAsynchronously);
    private int _round = 1;
    private int _nextEntry;
    private bool _resistedSeen;

    public WaveFightScript(WaveFight fight) => _fight = fight;

    /// <summary>How the fight ended, for logs.</summary>
    private string _ending = "the encounter's own result";

    public override bool LocksControl => false;
    public override bool Rescues => false;

    public override CombatSetup Configure(CombatSetup setup) => setup with { FixedInitiative = true, NoRecallKnowledge = true, Music = _fight.Music };

    protected override void OnArm()
    {
        _enemies.AddRange(S.Enemies);
        S.Hooks.AfterEventPresented(StopIfOver);
        S.Hooks.AfterEventPresented(ShowResisted);
    }

    public override async Task<EncounterOutcome> Play()
    {
        S.Scene.ResultBannerEnabled = false;
        if (S.Session.Runtime is { } runtime)
        {
            runtime.Planning.Quarry = QuarryOf;
            runtime.Planning.AllowsStrike = AllowsStrike;
            runtime.Planning.StopsAtHit = strike => IsBite(strike.Attacker, strike.Defender, strike.StrikeName ?? strike.WeaponName);
        }
        S.Unlock();
        while (true)
        {
            var next = S.NextTurn();
            if (await Task.WhenAny(next, _over.Task) == _over.Task) break;
            if (await next is not { } gate) break;
            await BringIn(Due(gate.Round));
            S.Release(gate);
        }
        Godot.GD.Print($"[WaveFight] {_fight.Id} ended in round {S.Session.RoundNumber}: {_ending}; {_enemies.Count} came, {Standing().Count} stand");
        if (End is not { Bitten: true }) await S.Delay(LastSeconds);
        return EncounterOutcome.Victory;
    }

    public override void OnReleased()
    {
        foreach (var hero in new[] { S.Player, S.Friend })
        {
            hero.Health.ClearPermanentDeath();
            // HP first: removing Dying at 0 HP would grant Wounded.
            ZeroHpWake.Wake(hero);
            hero.Conditions?.RemoveAllConditions();
        }
    }

    private List<ICharacter> Standing() => _enemies.Where(c => c.Health is { IsDead: false, CurrentHP: > 0 }).ToList();

    private readonly System.Random _random = new();
    private readonly Dictionary<ICharacter, (int Round, bool Friend)> _drawn = new();

    /// <summary>The Friend for some and the Player for the rest, drawn once a round for each. One with the Friend beside it and the Player further off stays on him.</summary>
    private ICharacter? QuarryOf(ICharacter enemy)
    {
        if (!_enemies.Contains(enemy) || S.Friend.Health is not { IsDead: false, CurrentHP: > 0 }) return null;
        var other = Conscious(S.Player) ? S.Player : null;
        int round = S.Session.RoundNumber, away = Away(enemy, S.Friend), toPlayer = Away(enemy, S.Player);
        if (!_drawn.TryGetValue(enemy, out var drawn) || drawn.Round != round)
        {
            float pull = _fight.FriendPull + (away < toPlayer ? _fight.NearerPull : 0f) + (Bites(enemy) ? _fight.BiterPull : 0f);
            bool room = Standing().Count(e => e != enemy && _drawn.TryGetValue(e, out var o) && o.Friend) < _fight.RoundFriend;
            // One that may not bite yet has no Strike for the Friend, so it takes the Player when he is in reach.
            room &= !(FriendSafe && Bites(enemy) && toPlayer <= 1);
            _drawn[enemy] = drawn = (round, room && (away <= 1 && toPlayer > 1 || _random.NextSingle() < pull));
            Godot.GD.Print($"[WaveFight] round {round}: {enemy.Name} ({ArtOf(enemy)}) goes for {(drawn.Friend ? "the Friend" : "the Player")}, pull {pull:0.00}, {away} and {toPlayer} squares off");
        }
        return drawn.Friend ? S.Friend : other;
    }

    /// <summary>Whether this one may bite the Friend. The scene after the fight shows the bite with that body only.</summary>
    private bool Bites(ICharacter enemy) => _fight.Biter.Length == 0 || ArtOf(enemy) == _fight.Biter;

    private string ArtOf(ICharacter enemy) => S.Session.ArtNames.GetValueOrDefault(enemy, "");

    /// <summary>The first rounds, in which no enemy bites the Friend.</summary>
    private bool FriendSafe => S.Session.RoundNumber <= _fight.FriendSafeRounds;

    private static int Away(ICharacter enemy, ICharacter hero)
        => AreaCalculator.GetPF2eDistance(enemy.GridPosition, enemy.TileWidth, hero.GridPosition, hero.TileWidth);

    /// <summary>On the Friend those with the biter's body bite and the others strike with the other Strike. On anyone else each is free.</summary>
    private bool AllowsStrike(ICharacter enemy, ICharacter target, BaseAction strike)
        => !ReferenceEquals(target, S.Friend) || !_enemies.Contains(enemy)
            || !(FriendSafe && Bites(enemy)) && (Bites(enemy) ? _fight.BiteStrike : _fight.OtherStrike) is var wanted && (wanted.Length == 0 || strike.ActionName == wanted);

    /// <summary>Whether a Strike that hit is the one that ends the fight. The scene after it shows what it does.</summary>
    private bool IsBite(ICharacter? attacker, ICharacter? target, string? strike)
        => _fight.BiteStrike.Length > 0 && strike == _fight.BiteStrike && ReferenceEquals(target, S.Friend) && attacker != null
            && _enemies.Contains(attacker) && Bites(attacker);

    /// <summary>Once, after a hero's first hit that an enemy resists: the rule, then the heroes' lines about it. It comes after
    /// <see cref="StopIfOver"/>, so a fight that has just ended shows neither.</summary>
    private async Task ShowResisted(BattleEvent evt)
    {
        if (_resistedSeen || _over.Task.IsCompleted || evt.Type != BattleEventType.DamageDealt || evt.Target is not { } target || !_enemies.Contains(target)
            || !ReferenceEquals(evt.Source, S.Player) && !ReferenceEquals(evt.Source, S.Friend) || evt.Damage is not { ResistanceApplied: > 0 } damage) return;
        _resistedSeen = true;
        Godot.GD.Print($"[WaveFight] first resisted hit: {damage.PreMitigationDamage} before, {damage.TotalDamage} after");
        await S.Rule(ResistedTipId, TutorialFocus.Units(target), ResistedTip, "Resistance");
        if (Conscious(S.Player) && Conscious(S.Friend)) await S.Say(S.Lines.Resisted);
    }

    private static bool Conscious(ICharacter hero) => hero.Health is { IsDead: false, CurrentHP: > 0 };

    /// <summary>Hold the fight where it is for good: the blow has played by now, and nothing after it does.</summary>
    private async Task StopIfOver(BattleEvent evt)
    {
        bool fell = _fight.EndsWhenPlayerFalls && evt.Type == BattleEventType.DamageDealt && ReferenceEquals(evt.Target, S.Player)
            && evt.Damage is { HpAfter: <= 0 };
        bool grabbed = _fight.EndsWhenFriendGrabbed && evt.Type == BattleEventType.ConditionApplied && ReferenceEquals(evt.Target, S.Friend)
            && evt.Condition is Condition.Grabbed or Condition.Restrained;
        bool friendFell = _fight.EndsWhenFriendFalls && evt.Type == BattleEventType.DamageDealt && ReferenceEquals(evt.Target, S.Friend)
            && evt.Damage is { HpAfter: <= 0 };
        bool bitten = evt.Type == BattleEventType.AttackRolled && evt.Degree >= PF2e.Data.DegreeOfSuccess.Success && IsBite(evt.Source, evt.Target, evt.Get<string>(BattleEventKeys.Strike));
        if (!fell && !grabbed && !friendFell && !bitten) return;
        _ending = fell ? "the Player dropped" : friendFell ? "the Friend dropped" : grabbed ? "the Friend was grabbed" : $"{evt.Source.Name} bit the Friend, at {S.Friend.Health.CurrentHP} HP, on the turn of {S.Session.CurrentActor?.Name}";
        Record(fell ? null : evt.Source, bitten);
        _over.TrySetResult();
        await Task.Delay(System.Threading.Timeout.Infinite, S.Token);
    }

    /// <summary>How many enemies come in as a turn of <paramref name="round"/> starts.</summary>
    private int Due(int round)
    {
        int standing = Standing().Count;
        int due = round > _round ? _fight.EachRound : 0;
        _round = round;
        due = System.Math.Min(System.Math.Max(due, _fight.KeepStanding - standing), _fight.MostStanding - standing);
        return Standing().Any(Bites) ? due : System.Math.Max(due, 1);
    }

    private PF2eVec EntryNearestFriend()
    {
        var nearest = _fight.Entries[0];
        S.Session.Run(() => nearest = _fight.Entries.MinBy(e => AreaCalculator.GetPF2eDistance(e, 1, S.Friend.GridPosition, 1)));
        return nearest;
    }

    private async Task BringIn(int count)
    {
        if (count <= 0 || Standing().LastOrDefault() is not { } ally) return;
        var arrived = new List<ICharacter>();
        for (int i = 0; i < count; i++)
        {
            // One that is to bite the Friend comes in near him.
            var at = Standing().Concat(arrived).Any(Bites) ? _fight.Entries[_nextEntry++ % _fight.Entries.Count] : EntryNearestFriend();
            var newcomer = _fight.Maker(_fight.CreatureId, ally.TeamId);
            S.Session.Dress(newcomer, _fight.NextLook(Standing().Concat(arrived).Select(e => (ArtOf(e), e.GridPosition)).ToList(), at));
            bool came = false;
            S.Session.Run(() => { came = Reinforcements.Arrive(newcomer, ally, at); });
            if (!came) continue;
            S.Scene.ShowArrivals();
            arrived.Add(newcomer);
        }
        _enemies.AddRange(arrived);
        if (arrived.Count == 0) return;
        S.Scene.FrameUnits(arrived[0], arrived[^1]);
        await S.Delay(ArrivalSeconds);
        S.Scene.UnframeUnits();
    }
}
