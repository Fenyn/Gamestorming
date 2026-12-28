using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Conditions;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Knowledge;
using Ungilded.Tutorial.Encounters;
using EncounterOutcome = Ungilded.Story.EncounterOutcome;

namespace Ungilded.Dev;

/// <summary>
/// The rescued hero and the heroes after a win, on the safety runner. In fight A the Dying badge
/// reads "1/4" before the draught flies, at least <see cref="RescueLead"/> s after the drop, with no
/// cap hover while the hover is empty, and the dying Player has each condition once; the rescued
/// Player wakes prone with the Prone mark on the board, its weapon and shield on its square, drawn
/// there, and the Pick Up chip offered (FieldRoamSpike.PickUp.cs); no empty tip shows. Fight C: the
/// Friend is down at the win, so the Player treats her; three failed attempts leave her at 0 HP and
/// she wakes at 1 HP after them, with one plate listing the totals. Fight D: the Player is down at the
/// win; one critical success heals him from 0 HP to full, which ends the attempts and the rail's
/// Wounded mark. Rendered, it saves the prone hero and the plate.
/// </summary>
public partial class FieldRoamSpike
{
    /// <summary>Seconds the rescue holds on the drop (the net's RescueLeadSeconds).</summary>
    [Export] public float RescueLead { get; set; } = 0.8f;

    /// <summary>Most Treat Wounds attempts on one patient after a win (the net's TreatWoundsTries).</summary>
    [Export] public int TreatTries { get; set; } = 3;

    [Export] public string ProneShotFile { get; set; } = "r3_rescue_prone.png";
    [Export] public string PlateShotFile { get; set; } = "r3_treat_plate.png";

    /// <summary>Seconds after the plate appears that its shot is taken: the total has finished
    /// counting and the outcome word is up.</summary>
    [Export] public float PlateShotSeconds { get; set; } = 2.0f;

    private const string PickUpId = "pick-up";
    private const string Medicine = "Medicine: ";

    /// <summary>World size of a ground item's icon pixel (the ground items scene's PixelSize).</summary>
    [Export] public float GroundItemPixelSize { get; set; } = 0.024f;

    /// <summary>Metres from the hero's feet to each item on an occupied square, and between one on the right and one
    /// on the left (the ground items scene's SideMetres, once and twice).</summary>
    [Export] public float GroundItemSide { get; set; } = 0.5f;
    [Export] public float GroundItemSpread { get; set; } = 1f;

    private ulong _dropAt;
    private string? _lobBadge;
    private string _lobCounts = "";
    private bool _lobHover;
    private float _lobAfter;
    private string _risen = "";
    private bool _risenOk;
    private bool _shootProne, _shootPlate;

    private void NoteDrop() => _dropAt = Time.GetTicksMsec();

    /// <summary>The draught leaves the Friend's hand: the Player's Dying badge as it reads now, and
    /// one instance each of Unconscious, Prone and Blinded on the dying Player.</summary>
    private void NoteLob()
    {
        if (_lobBadge != null || _net.Scene?.UnitVisual(_net.Player!) is not { } token) return;
        _lobBadge = token.Dying.Text;
        _lobHover = token.Dying.CapHoverShown;
        _lobAfter = (Time.GetTicksMsec() - _dropAt) / 1000f;
        _lobCounts = Counts(_net.Player!, Condition.Unconscious, Condition.Prone, Condition.Blinded, Condition.OffGuard);
    }

    /// <summary>After the first rescue, on the Player's turn: he is prone, with the Prone mark on the
    /// board, his held items lie on his square and are drawn there, and Pick Up is offered.</summary>
    private Task NoteRisen(CombatSession session, ICharacter player)
    {
        var lying = session.Runtime!.DroppedItems.Lying().Where(l => ReferenceEquals(l.Owner, player)).ToList();
        bool prone = player.Conditions.HasCondition(Condition.Prone);
        bool mark = ConditionMarks.For(player).Any(m => m.IconKey == nameof(Condition.Prone));
        var dyingBadge = _net.Scene!.UnitVisual(player)?.Dying;
        bool badge = dyingBadge?.ProneShown == true && dyingBadge.Text == nameof(Condition.Prone);
        var offsets = _net.Scene.GroundItemOffsets;
        bool beside = offsets.Count == 2 && offsets.All(o => o.Length() >= GroundItemSide - 0.001f)
            && Mathf.IsEqualApprox((offsets[0] - offsets[1]).Length(), GroundItemSpread, 0.001f);
        bool onSquare = lying.Count > 0 && lying.All(l => l.Square == player.GridPosition);
        bool drawn = _net.Scene.GroundItemSquares.Contains(player.GridPosition);
        bool pickUp = session.Query(() => session.PlayerActions.GetSkillEntries(player).Any(e => e.ActionId == PickUpId));
        bool handsEmpty = player.Equipment.MainHandWeapon == null;
        string counts = Counts(player, Condition.Unconscious, Condition.Prone, Condition.OffGuard);
        _risen = $"prone {prone}, chip {mark}, board mark '{dyingBadge?.Text}' {badge}, {counts}, {lying.Count} items on {player.GridPosition} {onSquare}, "
            + $"drawn {drawn} at {_net.Scene.GroundItemPixelSize}, beside and apart {beside} ({string.Join(" ", offsets.Select(o => $"{o.Length():0.00}"))}), "
            + $"Pick Up {pickUp}, hands empty {handsEmpty}";
        _risenOk = prone && mark && badge && beside && counts == "0 Unconscious, 1 Prone, 1 OffGuard" && onSquare && drawn
            && Mathf.IsEqualApprox(_net.Scene.GroundItemPixelSize, GroundItemPixelSize) && pickUp && handsEmpty;
        if (!_shootProne) return Task.CompletedTask;
        _shootProne = false;
        return ShootAfter(BindShotSeconds, ProneShotFile);
    }

    private void CheckRisen()
    {
        Check($"safety: the Dying badge read 1/4 when the draught flew, {_lobAfter:0.00} s after the drop (lead {RescueLead} s), with no cap hover while it is empty ({_lobBadge}, hover {_lobHover})",
            _lobBadge == $"1/{PF2eRules.DyingThreshold}" && _lobAfter >= RescueLead && !_lobHover);
        Check($"safety: the dying Player has each condition once ({_lobCounts})", _lobCounts == "1 Unconscious, 1 Prone, 1 Blinded, 1 OffGuard");
        Check($"safety: the rescued Player wakes prone and empty-handed, his items on his square ({_risen})", _risenOk);
        Check($"safety: Pick Up takes one item per action ({_pickUps})", _pickUpsOk);
        Check($"safety: no tip shows while the rescue, prone and dropped-item tips are empty ({_net.PopupLog.Count} popups)", _net.PopupLog.Count == 0);
    }

    /// <summary>How many times each condition shows on the hero: "1 Unconscious, 1 Prone". Two effects'
    /// applications of one condition are one condition.</summary>
    private static string Counts(ICharacter hero, params Condition[] conditions)
        => string.Join(", ", conditions.Select(c => $"{hero.Conditions.GetDistinctConditions().Count(i => i.Definition.Condition == c)} {c}"));

    private async Task CheckWakeAndTreat()
    {
        await FallbackHealer();
        await WokenAndHealed();
        await SharedKnowledge();
    }

    /// <summary>Fight E, a Sewer Rat and a Vicious Sewer Rat: the Sewer Rat's revealed AC shows on the
    /// vicious rat, and the journal lists one Sewer Rat.</summary>
    private async Task SharedKnowledge()
    {
        var fight = new FieldEncounter("safety:e", "deep", 5, new[] { PrologueBestiary.SewerRatId, PrologueBestiary.ViciousSewerRatId });
        bool acShown = false, studied = false;
        int listed = -1, groups = -1;
        string ac = "";
        await Prepare(fight, () =>
        {
            var session = _net.Scene!.Session!;
            var journal = _net.Journal;
            journal.Reveal(PrologueBestiary.SewerRatId, PF2e.Data.DegreeOfSuccess.Success, forced: new[] { PF2e.Data.CreatureKnowledgeField.AC });
            var vicious = session.Team2.First(f => f.CreatureStats?.SourceDefinition?.CreatureId == PrologueBestiary.ViciousSewerRatId);
            acShown = BestiaryGate.Known(journal, vicious, PF2e.Data.CreatureKnowledgeField.AC);
            ac = BestiaryGate.Value(vicious.CreatureStats!.Data.AC, acShown);
            studied = vicious.CreatureStats.KnowledgeId == PrologueBestiary.SewerRatId;
            groups = CombatJournalRows.Build(session.Team2, session.Letters, journal).Count;
            _net.Hooks.OnTurnStarted(unit =>
            {
                if (unit.TeamId == 1 && _step++ == 0) KillFoes(_net.Scene!.Session!);
                return Task.CompletedTask;
            });
        });
        var (outcome, _, _) = await RunToEnd(fight);
        _net.ReleaseField(fight);
        var journal = _net.Journal;
        listed = journal.IsEncountered(PrologueBestiary.ViciousSewerRatId) ? -1
            : journal.Encountered.Count(e => e.Id == MonsterJournal.Key(PrologueBestiary.SewerRatId));
        Check($"safety: a revealed Sewer Rat AC shows on the Vicious Sewer Rat (AC {ac}, shared knowledge {studied})", acShown && studied && ac != BestiaryGate.Hidden);
        Check($"safety: the journal lists the Sewer Rat once for both rats ({listed} entries, {groups} journal groups, {outcome})", listed == 1 && groups == 1);
    }

    /// <summary>Fight C: the Friend drops twice and is down at the win; the Player treats her. Three
    /// failed attempts leave her at 0 HP, and she wakes at 1 HP only after their 30 minutes. One plate
    /// lists the three totals.</summary>
    private async Task FallbackHealer()
    {
        var fight = new FieldEncounter("safety:c", "rats", 3, new[] { PrologueBestiary.SewerRatId });
        await Prepare(fight, () => _net.Hooks.OnTurnStarted(unit => DownAtWin(unit, _net.Friend!)));
        var player = _net.Player!;
        var friend = _net.Friend!;
        var watch = WatchAfterWin(friend);
        _shootPlate = !Headless;
        void Fumbles(BattleResult result)
        {
            _net.Hooks.ForceNextD20(Enumerable.Repeat(1, TreatTries).ToArray());
            if (_shootPlate) _ = ShootPlate();
        }
        _net.Scene!.EncounterFinished += Fumbles;
        var (outcome, _, _) = await RunToEnd(fight);
        _net.Scene.EncounterFinished -= Fumbles;
        string log = _net.Scene.LogText;
        var state = StateOf(friend);
        string rail = RailMarks(friend);
        watch.Stop();
        _net.ReleaseField(fight);
        int tries = TriesIn(log, player, friend);
        var plate = watch.Plates.FirstOrDefault();
        Check($"safety: with the Friend down at the win, the Player treats her ({outcome})",
            outcome == EncounterOutcome.Victory && log.Contains($"{player.Name} uses Treat Wounds on {friend.Name}"));
        Check($"safety: the Friend, down at the win, stays at 0 HP through {tries} failed attempts and wakes at 1 HP after them ({state}; heals {watch.HealsText})",
            tries == TreatTries && state is { Hp: 1, Dying: 0, Unconscious: false } && log.Contains($"{friend.Name} HP 0 → 1")
            && watch.Heals.Count == 1 && watch.Heals[0].Amount == 1 && watch.Heals[0].Minute >= watch.WinMinute + TreatTries * TreatWoundsBeat.Minutes);
        Check($"safety: one plate lists every Treat Wounds total ('{plate?.TriesText}')",
            plate != null && plate.Totals.Count == TreatTries && plate.TriesText.StartsWith("Medicine ") && plate.TriesText.EndsWith(", critical failure"));
        Check("safety: no degree enum name reaches the log", !log.Contains("CriticalFailure") && !log.Contains("CriticalSuccess"));
        Check($"safety: the rail shows the Friend's Wounded as the tracker holds it ({rail})", rail.Contains($"{nameof(Condition.Wounded)} {state.Wounded}"));
    }

    /// <summary>Fight D: the Player drops twice and is down at the win; one critical success heals
    /// him from 0 HP to full, which ends the attempts and his Wounded, with no 1 HP wake first.</summary>
    private async Task WokenAndHealed()
    {
        var fight = new FieldEncounter("safety:d", "rats", 4, new[] { PrologueBestiary.SewerRatId });
        await Prepare(fight, () => _net.Hooks.OnTurnStarted(unit => DownAtWin(unit, _net.Player!)));
        var player = _net.Player!;
        var friend = _net.Friend!;
        var watch = WatchAfterWin(player);
        void Crit(BattleResult result)
        {
            _net.Hooks.ForceNextD20(20);
            _net.Hooks.ForceNextDice(8, 8, 8, 8);
        }
        _net.Scene!.EncounterFinished += Crit;
        var (outcome, _, _) = await RunToEnd(fight);
        _net.Scene.EncounterFinished -= Crit;
        string log = _net.Scene.LogText;
        var state = StateOf(player);
        string rail = RailMarks(player);
        watch.Stop();
        _net.ReleaseField(fight);
        int tries = TriesIn(log, friend, player);
        Check($"safety: the Player, down at the win, is treated from 0 HP to full with no 1 HP wake first ({state}, heals {watch.HealsText}, {outcome})",
            outcome == EncounterOutcome.Victory && state.Hp == player.Health.MaxHP && log.Contains($"{player.Name} HP 0 → {state.Hp}")
            && watch.Heals.Count == 1 && watch.Heals[0].Amount == player.Health.MaxHP);
        Check($"safety: the attempts stop at full HP ({tries} attempt, HP {state.Hp}/{player.Health.MaxHP})",
            tries == 1 && state.Hp == player.Health.MaxHP);
        Check($"safety: the rail drops the Wounded and Dying marks Treat Wounds removed ({rail}; tracker wounded {state.Wounded})",
            state.Wounded == 0 && !rail.Contains(nameof(Condition.Wounded)) && !rail.Contains(nameof(Condition.Dying)));
    }

    /// <summary>The hero's condition marks on the turn rows: "Wounded 2, Prone".</summary>
    private string RailMarks(ICharacter hero)
        => string.Join(", ", _net.Scene!.TimelineRows.FirstOrDefault(r => r.Id == hero.UniqueId)?.Conditions
            .Select(c => c.Value > 0 ? $"{c.IconKey} {c.Value}" : c.IconKey) ?? Enumerable.Empty<string>());

    /// <summary>Heals of <see cref="Hero"/> and the plates shown, from the win on.</summary>
    private sealed class AfterWinWatch
    {
        public required ICharacter Hero;
        public required CombatScene Scene;
        public long WinMinute = -1;
        public readonly System.Collections.Generic.List<(int Amount, long Minute)> Heals = new();
        public readonly System.Collections.Generic.List<Ungilded.UI.CombatRoll> Plates = new();
        public Action<PF2e.Events.HealingEvent>? OnHeal;
        public Action<Ungilded.UI.CombatRoll>? OnPlate;
        public Action<BattleResult>? OnWin;
        public string HealsText => string.Join(", ", Heals.Select(h => $"+{h.Amount} at minute {h.Minute}"));

        public void Stop()
        {
            Hero.Health.OnHealed -= OnHeal;
            Scene.CheckPlateShown -= OnPlate;
            Scene.EncounterFinished -= OnWin;
        }
    }

    private AfterWinWatch WatchAfterWin(ICharacter hero)
    {
        var watch = new AfterWinWatch { Hero = hero, Scene = _net.Scene! };
        watch.OnWin = _ => watch.WinMinute = _net.Clock.Minute;
        watch.OnHeal = h => { if (watch.WinMinute >= 0) watch.Heals.Add((h.Amount, _net.Clock.Minute)); };
        watch.OnPlate = r => { if (r.Prefix.StartsWith(Medicine)) watch.Plates.Add(r); };
        hero.Health.OnHealed += watch.OnHeal;
        watch.Scene.CheckPlateShown += watch.OnPlate;
        watch.Scene.EncounterFinished += watch.OnWin;
        return watch;
    }

    /// <summary>The hero drops, is rescued, drops again, and the party then wins with it at 0 HP.</summary>
    private Task DownAtWin(ICharacter unit, ICharacter hero)
    {
        var session = _net.Scene!.Session!;
        bool foe = unit.TeamId != 1;
        switch (_step)
        {
            case 0 when foe:
                _net.Hooks.ForceNextDice(RescueRolls[0]);
                Hit(session, hero, unit);
                _step++;
                break;
            case 1 when foe:
                Hit(session, hero, unit);
                _step++;
                break;
            case 2 when !foe && !ReferenceEquals(unit, hero):
                KillFoes(session);
                _step++;
                break;
        }
        return Task.CompletedTask;
    }

    /// <summary>The check rows of <paramref name="healer"/>'s last Treat Wounds entry on
    /// <paramref name="patient"/>: the rows up to the next Treat Wounds entry.</summary>
    private static int TriesIn(string log, ICharacter healer, ICharacter patient)
    {
        string title = $"{healer.Name} uses Treat Wounds on {patient.Name}";
        int start = log.LastIndexOf(title, StringComparison.Ordinal);
        if (start < 0) return 0;
        int end = log.IndexOf(" uses Treat Wounds on ", start + title.Length, StringComparison.Ordinal);
        string entry = end < 0 ? log[start..] : log[start..end];
        int count = 0;
        for (int at = entry.IndexOf(Medicine, StringComparison.Ordinal); at >= 0; at = entry.IndexOf(Medicine, at + 1, StringComparison.Ordinal))
            count++;
        return count;
    }

    /// <summary>Rendered: the after-win plate once it shows a Medicine check made several times.</summary>
    private async Task ShootPlate()
    {
        _shootPlate = false;
        for (float waited = 0; waited < WaitTimeoutSeconds; waited += (float)GetProcessDeltaTime())
        {
            if (_net.Scene?.RollShowing is { Prefix: Medicine, Totals.Count: > 1 }) break;
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        await ShootAfter(PlateShotSeconds, PlateShotFile);
    }
}
