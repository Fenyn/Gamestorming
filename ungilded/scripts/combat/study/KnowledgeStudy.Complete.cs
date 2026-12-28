using System.Collections.Generic;
using Godot;

namespace Ungilded.Combat;

/// <summary>The end of a creature's last study: its page turns to paper, takes a wax seal and flies into the journal.</summary>
public partial class KnowledgeStudy
{
    [ExportGroup("Complete")]
    /// <summary>The second sweep starts this long after the last fact is written.</summary>
    [Export] public float PaperAfterSeconds { get; set; } = 0.33f;
    [Export] public float PaperSeconds { get; set; } = 0.4f;
    [Export] public float SealAfterSeconds { get; set; } = 0.25f;
    /// <summary>The ink that flicks up as the level is written on the new paper.</summary>
    [Export] public float LevelFlickSeconds { get; set; } = 0.25f;
    [Export] public float SealSeconds { get; set; } = 0.12f;
    [Export] public float SealFrom { get; set; } = 2f;
    [Export] public float BumpSeconds { get; set; } = 0.1f;
    [Export] public float BumpPixels { get; set; } = 4f;
    [Export] public int WaxSpecks { get; set; } = 12;
    [Export] public float PaperHoldSeconds { get; set; } = 0.9f;
    [Export] public float FlySeconds { get; set; } = 0.45f;
    [Export] public float FlyLeast { get; set; } = 0.06f;
    [Export] public float ButtonSeconds { get; set; } = 0.3f;
    [Export] public Color ButtonLight { get; set; } = new(1.7f, 1.85f, 1.95f);
    [Export] public Godot.Collections.Array<AudioStreamPlayer> SealSounds { get; set; } = new();
    [Export] public Godot.Collections.Array<AudioStreamPlayer> FlySounds { get; set; } = new();

    /// <summary>When the paper starts to show and when the seal lands, in seconds from the result. Null while the page is not finished by this study.</summary>
    private float? _paperAt;
    private float _sealAt;
    private bool _drawn, _levelled, _sealed, _flown;

    private void OpenCompletion()
    {
        _paperAt = _learned[^1].Start + ThreadSeconds + WriteSeconds + PaperAfterSeconds;
        _sealAt = _paperAt.Value + PaperSeconds + SealAfterSeconds + SealSeconds;
        _backAt = _sealAt + PaperHoldSeconds;
        OutcomeLength = _backAt + FlySeconds + ButtonSeconds;
        Page.PreparePaper();
    }

    private void PaintCompletion()
    {
        if (_paperAt is not { } from || OutcomeTime < from) { PaintPage(PageEdge, 0f, strength: _dark); return; }
        Page.Paper.Tally(true);
        if (!_drawn)
        {
            _drawn = true;
            if (CreatureSprite.Shows) Page.Paper.Drawing.Copy(CreatureSprite, Page.Place.Position);
        }
        if (OutcomeTime >= _backAt) { FlyPage(); return; }
        float share = Mathf.Clamp((OutcomeTime - from) / PaperSeconds, 0f, 1f);
        float y = share < 1f ? Mathf.Lerp(Page.Place.End.Y, Page.Place.Position.Y, share) : -GhostJournalPage.Far;
        PaintPage(PageEdge, 0f, paper: y);
        // The drawing on the paper takes the creature's place.
        CreatureSprite.CutBelow(y);
        if (share < 1f) Marks.Band(new Vector2(Page.Place.Position.X - BandPast * Marks.Unit, y), new Vector2(Page.Place.End.X + BandPast * Marks.Unit, y), 0.85f);
        if (share >= 1f && !_levelled)
        {
            _levelled = true;
            Page.Paper.ShowLevel(true);
            var level = Page.Paper.Level.GetGlobalRect();
            Marks.Flick(Page.Place.Position + level.GetCenter(), Page.Paper.ValueInk, LevelFlickSeconds);
        }
        PressSeal();
    }

    private void PressSeal()
    {
        float left = _sealAt - OutcomeTime;
        if (left > SealSeconds) return;
        Page.Paper.Press(Mathf.Lerp(1f, SealFrom, Mathf.Clamp(left / SealSeconds, 0f, 1f)));
        if (left > 0) return;
        if (!_sealed)
        {
            _sealed = true;
            var seal = Page.Paper.Seal;
            Marks.Specks(Page.Place.Position + seal.Position + seal.Size * 0.5f, WaxSpecks, seal.Wax);
            Play(SealSounds);
        }
        Page.Nudge(-left < BumpSeconds ? BumpPixels : 0f);
    }

    private void FlyPage()
    {
        CreatureSprite.CutBelow(GhostJournalPage.Far);
        if (!_flown) Play(FlySounds);
        _flown = true;
        var button = HeroFaces.Journal;
        float since = OutcomeTime - _backAt, share = Mathf.Clamp(since / FlySeconds, 0f, 1f);
        if (!button.IsVisibleInTree()) { PaintPage(PageEdge, 0f, paper: -GhostJournalPage.Far, strength: 1f - share); return; }
        PaintPage(PageEdge, 0f, paper: -GhostJournalPage.Far);
        Page.Fly(button.GetGlobalRect().GetCenter(), share * share * (3f - 2f * share), FlyLeast);
        if (share >= 1f) button.SelfModulate = ButtonLight.Lerp(Colors.White, Mathf.Clamp((since - FlySeconds) / ButtonSeconds, 0f, 1f));
    }

    private void ClearCompletion()
    {
        if (_flown && IsInstanceValid(HeroFaces)) HeroFaces.Journal.SelfModulate = Colors.White;
        if (_drawn && IsInstanceValid(CreatureSprite)) CreatureSprite.CutBelow(GhostJournalPage.Far);
        _paperAt = null;
        _drawn = _levelled = _sealed = _flown = false;
    }
}
