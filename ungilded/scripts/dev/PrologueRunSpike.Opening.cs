using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Fx;

namespace Ungilded.Dev;

/// <summary>
/// How the tutorial's fights open and close (plan: design/onboarding/sewer_polish.md, E12 and F14).
/// Every Run plays the intro with the HUD hidden and the foe list as its title: New on Encounter 1's
/// rat and on Encounter 4's Tyrant and Dire Sewer Rats, and on nothing in a later fight with the same
/// kinds or in Encounter 4's retry. The Vicious Sewer Rat shares the Sewer Rat's name, so Encounter 3
/// reads "Sewer Rat ×5". The HUD slides in as the reveal ends. Each win shows the short Victory
/// banner once the death dust is gone.
/// </summary>
public partial class PrologueRunSpike
{
    private sealed class OpeningRecord
    {
        public int Encounter, Attempt, IntroFrames, HudDuringIntro, DustSpawned;
        public int DustAtFlash = -1;
        public string Title = "";
        public bool Slid;
    }

    private static readonly (int Encounter, int Attempt, string Title)[] ExpectedTitles =
    {
        (1, 1, "Sewer Rat New"),
        (2, 1, "Sewer Rat ×2"),
        (3, 1, "Sewer Rat ×5"),
        (4, 1, "Sewer Tyrant New, Dire Sewer Rat ×2 New"),
        (4, 2, "Sewer Tyrant, Dire Sewer Rat ×2"),
    };

    private readonly List<OpeningRecord> _openings = new();
    private OpeningRecord? _opening;
    private bool _introWasPlaying;

    private void WatchOpening()
    {
        _runner.Prepared += NoteOpening;
        GetTree().ProcessFrame += WatchOpeningFrame;
        GetTree().NodeAdded += CountDeathDust;
    }

    private void NoteOpening(int index)
    {
        _opening = new OpeningRecord { Encounter = index, Attempt = _runner.CurrentAttempt };
        _openings.Add(_opening);
        _introWasPlaying = false;
    }

    private void CountDeathDust(Node node)
    {
        if (node is DeathDust && _opening != null) _opening.DustSpawned++;
    }

    private void WatchOpeningFrame()
    {
        var scene = _runner.Scene;
        var record = _opening;
        if (scene?.Session == null || record == null) return;
        bool intro = scene.IntroPlaying;
        if (intro)
        {
            record.IntroFrames++;
            if (scene.HudVisible) record.HudDuringIntro++;
            if (record.Title.Length == 0) record.Title = scene.IntroTitleShown;
        }
        else if (_introWasPlaying) record.Slid = scene.HudSliding;
        _introWasPlaying = intro;
        if (scene.VictoryFlashShowing && record.DustAtFlash < 0) record.DustAtFlash = scene.DeathDustLeft;
    }

    private void CheckOpening()
    {
        _runner.Prepared -= NoteOpening;
        GetTree().ProcessFrame -= WatchOpeningFrame;
        GetTree().NodeAdded -= CountDeathDust;
        foreach (var r in _openings)
            GD.Print($"[PrologueRun] opening E{r.Encounter}#{r.Attempt}: \"{r.Title}\", intro {r.IntroFrames} frames (HUD on {r.HudDuringIntro}), "
                + $"slid {r.Slid}, dust {r.DustSpawned} spawned, {r.DustAtFlash} left at the banner");
        string Title(int encounter, int attempt) => _openings.FirstOrDefault(r => r.Encounter == encounter && r.Attempt == attempt)?.Title ?? "";
        var wrong = ExpectedTitles.Where(e => Title(e.Encounter, e.Attempt) != e.Title)
            .Select(e => $"E{e.Encounter}#{e.Attempt} \"{Title(e.Encounter, e.Attempt)}\", not \"{e.Title}\"").ToList();
        Check($"opening: each intro's title is the foe list, with New only on kinds met for the first time{(wrong.Count > 0 ? $" ({string.Join("; ", wrong)})" : "")}",
            wrong.Count == 0);
        Check($"opening: every fight played the intro with the HUD hidden, and the HUD slid in after it ({_openings.Count} fights)",
            _openings.Count == ExpectedTitles.Length && _openings.All(r => r.IntroFrames > 0 && r.HudDuringIntro == 0 && r.Slid));
        var wins = _openings.Where(r => r.DustAtFlash >= 0).ToList();
        Check($"victory: each win showed the short Victory banner once its death dust was gone ({string.Join(", ", wins.Select(r => $"E{r.Encounter} {r.DustSpawned} dust"))})",
            wins.Count == 4 && wins.All(r => r.DustSpawned > 0 && r.DustAtFlash == 0));
    }
}
