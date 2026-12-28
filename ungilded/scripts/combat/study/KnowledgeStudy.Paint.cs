using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Data;

namespace Ungilded.Combat;

public partial class KnowledgeStudy
{
    [ExportGroup("Outcomes")]
    [Export] public float FloodSeconds { get; set; } = 0.25f;
    [Export] public float GlowSeconds { get; set; } = 1.5f;
    /// <summary>How long a critical success shines whiter, and how much stronger its light is.</summary>
    [Export] public float PulseSeconds { get; set; } = 0.9f;
    [Export] public float PulseStrength { get; set; } = 0.6f;
    [Export] public float BoardBackSeconds { get; set; } = 0.35f;
    /// <summary>The first thread of light starts this long after the result, and a second one this long after the first.</summary>
    [Export] public float FactAfterSeconds { get; set; } = 0.25f;
    [Export] public float NextFactSeconds { get; set; } = 0.6f;
    [Export] public float ThreadSeconds { get; set; } = 0.2f;
    [Export] public float WriteSeconds { get; set; } = 0.35f;
    [Export] public float FactHoldSeconds { get; set; } = 1.2f;
    [Export] public float FailureSeconds { get; set; } = 1.3f;
    [Export] public float BreakSeconds { get; set; } = 0.7f;
    [Export] public float CriticalFailureSeconds { get; set; } = 1.6f;
    [Export] public float RedSeconds { get; set; } = 0.5f;
    /// <summary>How far each half of the torn page moves, in pixels of a 270-line picture, and the shards of its edge.</summary>
    [Export] public float TearReach { get; set; } = 7f;
    [Export] public int PageShards { get; set; } = 130;
    [Export] public float SnapBackSeconds { get; set; } = 0.15f;
    [Export] public float ShakeTrauma { get; set; } = 0.25f;
    [Export] public float StepBackMetres { get; set; } = 0.1f;
    [Export] public int Shards { get; set; } = 170;
    [Export] public int Motes { get; set; } = 50;

    /// <summary>When the board starts to come back, in seconds from the result.</summary>
    private float _backAt;
    private bool _shattered, _rearing;

    private void OpenOutcome(DegreeOfSuccess degree, IReadOnlyList<StudyFact> facts)
    {
        switch (degree)
        {
            case DegreeOfSuccess.CriticalSuccess:
            case DegreeOfSuccess.Success:
                bool critical = degree == DegreeOfSuccess.CriticalSuccess;
                OpenFacts(facts);
                _backAt = _learned.Count > 0 ? _learned[^1].Start + ThreadSeconds + FactHoldSeconds + 0.3f : GlowSeconds * 0.6f;
                OutcomeLength = _backAt + BoardBackSeconds;
                if (_learned.Count > 0 && Page.Ghost.Known + _learned.Count == Page.Ghost.Facts.Count) OpenCompletion();
                if (critical) Marks.Burst(CreatureSprite.Body, CreatureSprite.Shows ? Motes : 0);
                Play(critical ? CriticalSounds : SuccessSounds);
                break;
            case DegreeOfSuccess.Failure:
                (_backAt, OutcomeLength) = (FailureSeconds - BoardBackSeconds, FailureSeconds);
                if (CreatureSprite.Shows) AskTwice();
                Play(FailureSounds);
                break;
            default:
                (_backAt, OutcomeLength) = (RedSeconds + 0.05f, CriticalFailureSeconds);
                Play(CriticalFailureSounds);
                break;
        }
    }

    private void AskTwice()
    {
        var body = CreatureSprite.Body;
        float wide = Marks.MarkFontSize * 0.5f;
        Marks.Ask(new Vector2(body.GetCenter().X - body.Size.X * 0.2f - wide, body.Position.Y + body.Size.Y * 0.1f), 0.1f, 0.9f);
        Marks.Ask(new Vector2(body.GetCenter().X + body.Size.X * 0.2f, body.Position.Y - body.Size.Y * 0.02f), 0.3f, 0.9f);
    }

    private void ClearOutcome()
    {
        if (IsInstanceValid(Marks)) Marks.Clear();
        if (IsInstanceValid(Sparks)) Sparks.Clear();
        ClearPage();
        _shattered = _rearing = false;
    }

    /// <summary>Bring every part of the picture to this moment.</summary>
    private void Paint(float step)
    {
        var camera = CameraRig.Camera;
        HeroSprite.Follow(_hero, camera);
        CreatureSprite.Follow(_creature, camera);
        Marks.Unit = Sparks.Unit = Dark.GetViewportRect().Size.Y / 270f;
        Marks.Cell = Mathf.Max(2f, Mathf.Round(CreatureSprite.Shows ? CreatureSprite.Cell : HeroSprite.Cell));
        Sparks.Cell = Mathf.Max(3f, Marks.Cell);
        Marks.Advance(step);
        Sparks.Advance(step);

        bool back = Outcome != null && OutcomeTime >= _backAt;
        float backSeconds = Outcome == DegreeOfSuccess.CriticalFailure ? SnapBackSeconds : BoardBackSeconds;
        float inSeconds = _brief ? Mathf.Min(DarkSeconds, BriefSeconds) : DarkSeconds;
        _dark = Mathf.MoveToward(_dark, back ? 0f : 1f, step / Mathf.Max(0.01f, back ? backSeconds : inSeconds));
        var board = (ShaderMaterial)Dark.Material;
        board.SetShaderParameter("dark", _dark);
        board.SetShaderParameter("cell", Marks.Cell);
        CreatureSprite.SetLook("clock", StudyTime);

        if (Outcome is not { } degree) PaintStudy();
        else if (degree >= DegreeOfSuccess.Success) PaintSuccess(degree == DegreeOfSuccess.CriticalSuccess);
        else if (degree == DegreeOfSuccess.Failure) PaintFailure();
        else PaintCriticalFailure();
    }

    private void Light(Color colour, float strength)
    {
        var body = CreatureSprite.Shows ? CreatureSprite.Body : HeroSprite.Body;
        float tall = Mathf.Max(PoolLeast * Marks.Unit, Mathf.Max(body.Size.Y, body.Size.X * 0.8f));
        var board = (ShaderMaterial)Dark.Material;
        board.SetShaderParameter("pool_at", body.GetCenter());
        board.SetShaderParameter("pool_radius", PoolReach * tall);
        board.SetShaderParameter("pool_colour", new Vector3(colour.R, colour.G, colour.B));
        board.SetShaderParameter("pool", CreatureSprite.Shows || HeroSprite.Shows ? strength : 0f);
    }

    private void Lines(Color colour, float strength, float halo, float shade)
    {
        CreatureSprite.SetLook("line_colour", new Vector3(colour.R, colour.G, colour.B));
        CreatureSprite.SetLook("lines", Mathf.Clamp(strength, 0f, 1f));
        CreatureSprite.SetLook("halo", Mathf.Clamp(halo, 0f, 1f));
        CreatureSprite.SetLook("shade", Mathf.Clamp(shade, 0f, 1f));
        if (Outcome == null) return;
        CreatureSprite.SetLineHeight(-10000f);
        CreatureSprite.SetLook("band", 0f);
        CreatureSprite.SetLook("shimmer", 0f);
    }

    private void PaintStudy()
    {
        // A moving camera comes to rest before the sweep starts.
        float from = _framed && !_brief ? (float)CameraRig.TacticalBlendSeconds : 0f;
        float climb = Mathf.Clamp((StudyTime - from) / ((_brief ? BriefSeconds * 0.9f : ClimbSeconds) - from), 0f, 1f);
        PlacePage(StudyTime >= from);
        var body = CreatureSprite.Body;
        Light(LightCold, StudyLight * _dark);
        Lines(Chalk, 1f, 0.2f, BodyShade * _dark);
        CreatureSprite.SetLook("broken", 0f);
        CreatureSprite.SetLook("flash", 0f);
        CreatureSprite.SetLook("band", climb < 1f ? 1f : 0f);
        CreatureSprite.SetLook("shimmer", climb < 1f ? 0f : 1f);
        var page = Page.Place;
        float y = Mathf.Lerp(Mathf.Max(page.End.Y, body.End.Y), Mathf.Min(page.Position.Y, body.Position.Y), climb);
        PaintPage(PageEdge, 0f, sweep: climb < 1f ? y : -GhostJournalPage.Far);
        CreatureSprite.SetLineHeight(climb < 1f ? y : -10000f);
        if (climb >= 1f || StudyTime < from) return;
        Marks.Band(new Vector2(page.Position.X - BandPast * Marks.Unit, y), new Vector2(page.End.X + BandPast * Marks.Unit, y), 0.85f);
    }

    private void PaintSuccess(bool critical)
    {
        float glow = Mathf.Clamp(1.15f - OutcomeTime / (GlowSeconds * 1.07f), 0f, 1f);
        float light = 0.55f + 0.6f * Mathf.Clamp(1f - OutcomeTime / 0.5f, 0f, 1f);
        float pulse = critical ? Mathf.Clamp(1f - OutcomeTime / PulseSeconds, 0f, 1f) : 0f;
        Light(LightCold.Lerp(LightWhite, pulse), (light + PulseStrength * pulse) * _dark);
        Lines(Chalk.Lerp(Colors.White, pulse), glow, glow, BodyShade * (1f - OutcomeTime / FloodSeconds));
        PaintFacts();
    }

    private void PaintFailure()
    {
        Light(LightGrey, StudyLight * _dark);
        Lines(Grey, 1f, 0f, BodyShade * _dark);
        CreatureSprite.SetLook("broken", Mathf.Clamp(OutcomeTime / BreakSeconds, 0f, 1f));
        PlacePage(false);
        PaintPage(Grey, Mathf.Clamp(OutcomeTime / BreakSeconds, 0f, 1f), strength: 1f - 0.5f * OutcomeTime / BreakSeconds);
    }

    private void PaintCriticalFailure()
    {
        bool red = OutcomeTime < RedSeconds;
        Light(LightRed, (red ? 0.9f : 0.9f * _dark) * (_dark > 0 ? 1f : 0f));
        Lines(Red, red ? 1f : 0f, red ? 1f : 0f, BodyShade * (red ? 0.6f : _dark * 0.6f));
        CreatureSprite.SetLook("flash", red ? 0.35f : 0f);
        PlacePage(false);
        float torn = Mathf.Clamp((OutcomeTime - RedSeconds * 0.3f) / (RedSeconds * 0.7f), 0f, 1f);
        PaintPage(PageEdge, 0f, torn: torn * torn * TearReach * Marks.Unit, red: Mathf.Clamp(OutcomeTime / 0.08f, 0f, 1f), strength: red ? 1f : 0f);
        if (red) return;
        if (!_shattered)
        {
            _shattered = true;
            Marks.Shatter(CreatureSprite.LinePoints(), CreatureSprite.Body.GetCenter(), Shards);
            Marks.Shatter(Page.EdgePoints(Marks.Cell * 2f), Page.Place.GetCenter(), PageShards);
            CameraRig.Shake.AddTrauma(ShakeTrauma);
            _rearing = _creature?.BeginRear() == true;
            _hero?.FlashAttack(-StepBackMetres, 0.15f, 0.6f);
        }
        // Up fast, a hold, and down again before the end.
        float since = OutcomeTime - RedSeconds, left = OutcomeLength - OutcomeTime;
        if (_rearing) _creature?.RearTo(Mathf.Min(since / 0.3f, left / 0.25f));
    }
}
