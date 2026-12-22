using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Fx;
using Ungilded.Tutorial.Encounters;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// How the safety net's roamer fights open and close (plan: design/onboarding/sewer_polish.md, E12,
/// E13, F14 and the rescue lob). Every fight plays the intro with the HUD hidden and the foe list as
/// its title, New on the first fight with a kind only; the HUD slides in as the reveal ends with both
/// groups on screen. Each roamer board starts the heroes 4 to 6 steps from the pack, and its
/// brazier is a rule light on its own tile (FieldRoamSpike.Board.cs, with the intro's orbit and the
/// banner's place). A win shows the short Victory banner only once the death dust is gone. The
/// Friend's rescue draught flies high and long enough to read. A sweep of generated boards checks the
/// start and the brazier on every seed. Rendered, it saves the intro in the title's hold, the opening
/// frame, the Victory banner and the draught mid-flight.
/// </summary>
public partial class FieldRoamSpike
{
    [Export] public string IntroShotFile { get; set; } = "r4_intro.png";
    [Export] public string OpeningShotFile { get; set; } = "r4_roam_board.png";
    [Export] public string VictoryShotFile { get; set; } = "r4_victory.png";
    [Export] public string LobShotFile { get; set; } = "polish_combat_lob.png";

    /// <summary>Seconds into the intro the shot in the title's hold is taken.</summary>
    [Export] public float IntroShotSeconds { get; set; } = 0.8f;

    /// <summary>Seconds after the Victory banner shows that its shot is taken.</summary>
    [Export] public float VictoryShotSeconds { get; set; } = 0.5f;

    /// <summary>Seeds of the generated-board sweep, per pack size.</summary>
    [Export] public int BoardSweepSeeds { get; set; } = 40;

    /// <summary>The canvas the opening frame is checked on; a headless run sets its window to it.</summary>
    [Export] public Vector2I OpeningViewport { get; set; } = new(1920, 1080);

    private sealed class FightWatch
    {
        public string Fight = "";
        public int Attempt;
        public int IntroFrames, HudDuringIntro, DustSpawned;
        public int DustAtFlash = -1;
        public string Title = "";
        public bool SlidAfterReveal, HudSettled, Framed;
        public string Offscreen = "";
        public string Start = "";
        public bool StartInBand;
        public readonly Presentation Look = new();
    }

    private readonly List<FightWatch> _fightWatches = new();
    private readonly List<(float Flight, float Apex, float Hand)> _lobShapes = new();
    private PrologueEncounterRunner? _opened;
    private FightWatch? _watch;
    private bool _wasIntro, _introShot, _openingShot, _victoryShot, _lobShot;
    private float _introClock;

    private void WatchOpening(PrologueEncounterRunner runner)
    {
        _opened = runner;
        if (Headless) GetWindow().Size = OpeningViewport;
        runner.Prepared += OnFightPrepared;
        GetTree().ProcessFrame += WatchFightFrame;
        GetTree().NodeAdded += WatchOpeningFx;
        CheckBoardSweep();
    }

    private void StopWatchingOpening()
    {
        if (_opened != null) _opened.Prepared -= OnFightPrepared;
        GetTree().ProcessFrame -= WatchFightFrame;
        GetTree().NodeAdded -= WatchOpeningFx;
    }

    private void OnFightPrepared(int index)
    {
        var runner = _opened!;
        var session = runner.Scene!.Session!;
        _watch = new FightWatch { Fight = runner.CurrentFieldFight?.Id ?? $"encounter {index}", Attempt = runner.CurrentAttempt };
        _fightWatches.Add(_watch);
        _wasIntro = false;
        if (runner.CurrentFieldFight is not { } fight) return;
        var battle = FieldBattles.Build(fight);
        NoteStart(_watch, battle, session);
        NoteBrazier(_watch, battle, runner.Scene!);
    }

    /// <summary>Each hero's steps and straight distance to the nearest creature.</summary>
    private static void NoteStart(FightWatch watch, PrologueBattle battle, CombatSession session)
    {
        var pack = session.Team2.Select(c => c.GridPosition).ToList();
        var starts = session.Team1.Select(h =>
        {
            int? steps = FieldBattles.StepsTo(battle.Layout, pack, h.GridPosition, battle.Braziers);
            int straight = pack.Min(p => Math.Max(Math.Abs(p.x - h.GridPosition.x), Math.Abs(p.y - h.GridPosition.y)));
            return (h.Name, steps, straight);
        }).ToList();
        watch.Start = string.Join("; ", starts.Select(s => $"{s.Name} {s.steps} steps, {s.straight} straight"));
        watch.StartInBand = starts.All(s => s.steps is >= FieldBattles.NearestStart and <= FieldBattles.FarthestStart
            && s.straight >= FieldBattles.NearestStart);
    }

    private static string Short(LightLevel level) => level switch
    {
        LightLevel.BrightLight => "bright",
        LightLevel.DimLight => "dim",
        _ => "dark",
    };

    private void WatchFightFrame()
    {
        var scene = _opened?.Scene;
        var watch = _watch;
        if (scene?.Session == null || watch == null) return;
        bool intro = scene.IntroPlaying;
        if (intro)
        {
            watch.IntroFrames++;
            if (scene.HudVisible) watch.HudDuringIntro++;
            if (watch.Title.Length == 0) watch.Title = scene.IntroTitleShown;
            _introClock += (float)GetProcessDeltaTime();
            NoteIntro(scene, watch);
            if (!Headless && !_introShot && _introClock >= IntroShotSeconds)
            {
                _introShot = true;
                _ = Shot(IntroShotFile);
            }
        }
        else if (_wasIntro)
        {
            watch.SlidAfterReveal = scene.HudSliding;
            watch.Offscreen = Offscreen(scene);
            watch.Framed = true;
        }
        if (!intro && watch.IntroFrames > 0 && !watch.HudSettled && scene.HudVisible && !scene.HudSliding)
        {
            watch.HudSettled = true;
            if (!Headless && !_openingShot)
            {
                _openingShot = true;
                _ = Shot(OpeningShotFile);
            }
        }
        NoteVictory(scene, watch);
        NoteMarkers(scene, watch);
        if (scene.VictoryFlashShowing && watch.DustAtFlash < 0)
        {
            watch.DustAtFlash = scene.DeathDustLeft;
            if (!Headless && !_victoryShot)
            {
                _victoryShot = true;
                _ = ShootAfter(VictoryShotSeconds, VictoryShotFile);
            }
        }
        _wasIntro = intro;
        if (!intro) _introClock = 0f;
    }

    /// <summary>The units whose tile centre is off the viewport, by name.</summary>
    private string Offscreen(CombatScene scene)
    {
        var view = GetViewport().GetVisibleRect();
        var session = scene.Session!;
        return string.Join(", ", session.Team1.Concat(session.Team2)
            .Where(u => scene.TileScreenPoint(u.GridPosition) is not { } point || !view.HasPoint(point))
            .Select(u => u.Name));
    }

    private void WatchOpeningFx(Node node)
    {
        if (node is DeathDust && _watch != null) _watch.DustSpawned++;
        if (node is DamagePopup3D popup) _ = CheckPopupClear(popup);
        if (node is not FlaskThrow flask) return;
        flask.Ready += () =>
        {
            var hand = new Vector2(flask.Start.X - flask.Position.X, flask.Start.Z - flask.Position.Z).Length();
            _lobShapes.Add((flask.FlightSeconds, flask.ApexHeight, hand));
            if (Headless || _lobShot) return;
            _lobShot = true;
            _ = ShootAfter(flask.FlightSeconds * RescueShotAt, LobShotFile);
        };
    }

    private void CheckOpening()
    {
        foreach (var w in _fightWatches)
            GD.Print($"[FieldRoam] opening {w.Fight}#{w.Attempt}: title \"{w.Title}\", intro {w.IntroFrames} frames "
                + $"(HUD on {w.HudDuringIntro}), slid {w.SlidAfterReveal}, settled {w.HudSettled}, offscreen [{w.Offscreen}], "
                + $"start {w.Start}, dust {w.DustSpawned} spawned, {w.DustAtFlash} left at the banner");
        string TitleOf(string fight, int attempt) => _fightWatches.FirstOrDefault(w => w.Fight == fight && w.Attempt == attempt)?.Title ?? "";
        string first = TitleOf("safety:a", 1), again = TitleOf("safety:a", 2), next = TitleOf("safety:b", 1);
        Check($"opening: the intro title is the foe list, with New on the first fight with a kind only (\"{first}\", \"{again}\", \"{next}\")",
            first == "Sewer Rat ×2 New" && again == "Sewer Rat ×2" && next == "Sewer Rat");
        Check($"opening: every fight played the intro with the HUD hidden ({_fightWatches.Count} fights)",
            _fightWatches.Count >= 3 && _fightWatches.All(w => w.IntroFrames > 0 && w.HudDuringIntro == 0));
        Check("opening: the HUD slides in as the reveal ends and settles", _fightWatches.All(w => w.SlidAfterReveal && w.HudSettled));
        Check("opening: both groups are on screen as the reveal ends", _fightWatches.All(w => w.Framed && w.Offscreen.Length == 0));
        Check($"roamer board: the heroes start {FieldBattles.NearestStart} to {FieldBattles.FarthestStart} steps from the pack",
            _fightWatches.All(w => w.StartInBand));
        CheckPresentation();
        // Every safety fight is won but the first try of fight A, which is lost on purpose.
        int wins = _fightWatches.Count(w => !(w.Fight == "safety:a" && w.Attempt == 1));
        var won = _fightWatches.Where(w => w.DustAtFlash >= 0).ToList();
        Check($"victory: the short Victory banner showed after each of the {wins} wins once the death dust was gone ({string.Join(", ", won.Select(w => $"{w.Fight}#{w.Attempt} {w.DustSpawned} dust"))})",
            wins >= 2 && won.Count == wins && won.All(w => w.DustSpawned > 0 && w.DustAtFlash == 0));
        string lobs = string.Join("; ", _lobShapes.Select(l => $"{l.Flight:0.00} s, apex {l.Apex:0.00} m, hand {l.Hand:0.00} m"));
        Check($"rescue lob: each draught flies at least 0.6 s with an apex of at least 1.4 m and leaves the Friend's hand in front of him, short of the hero a tile away ({lobs})",
            _lobShapes.Count > 0 && _lobShapes.All(l => l.Flight >= 0.6f - Tolerance && l.Apex >= 1.4f - Tolerance
                && l.Hand is >= 0.3f - Tolerance and < 1f));
    }

    private const float Tolerance = 0.01f;

    /// <summary>Generated boards for every pack size and <see cref="BoardSweepSeeds"/> seeds: the
    /// heroes start in the band, and a brazier stands on plain floor that no unit starts on.</summary>
    private void CheckBoardSweep()
    {
        int boards = 0, inBand = 0, braziers = 0;
        var misses = new List<string>();
        for (int size = 1; size <= 4; size++)
            for (int seed = 1; seed <= BoardSweepSeeds; seed++)
            {
                var pack = Enumerable.Repeat(PrologueBestiary.SewerRatId, size).ToArray();
                var battle = FieldBattles.Build(new FieldEncounter($"sweep:{size}", "rats", seed, pack));
                var foes = battle.Enemies.Select(e => battle.Anchor(e.Anchor)).ToList();
                boards++;
                bool ok = new[] { PrologueBattle.PlayerAnchor, PrologueBattle.FriendAnchor }.All(a =>
                {
                    var hero = battle.Anchor(a);
                    int? steps = FieldBattles.StepsTo(battle.Layout, foes, hero, battle.Braziers);
                    int straight = foes.Min(p => Math.Max(Math.Abs(p.x - hero.x), Math.Abs(p.y - hero.y)));
                    return steps is >= FieldBattles.NearestStart and <= FieldBattles.FarthestStart && straight >= FieldBattles.NearestStart;
                });
                if (ok) inBand++;
                else if (misses.Count < 8) misses.Add($"seed {seed} size {size}");
                var starts = battle.Anchors.Values.ToHashSet();
                if (battle.Braziers.Count == 1 && battle.Layout.GetTile(battle.Braziers[0].x, battle.Braziers[0].y) == PF2e.MapGen.TileRole.Ground
                    && !starts.Contains(battle.Braziers[0])) braziers++;
            }
        Check($"roamer board sweep: the heroes start in the band on {inBand} of {boards} boards ({string.Join(", ", misses)})", inBand == boards);
        Check($"roamer board sweep: a brazier stands on plain floor no unit starts on, on {braziers} of {boards} boards", braziers == boards);
    }
}
