using PF2e.Core;
using PF2e.Data;
using Ungilded.Audio;
using Ungilded.Fx;

namespace Ungilded.Combat;

/// <summary>What each board event sounds like. The names are the sound bank's.</summary>
public sealed partial class GodotPresenter3D
{
    /// <summary>A blow under a spell's own sound.</summary>
    private const float UnderSpellDb = -8f;
    private const double HurtVoiceChance = 0.5;

    /// <summary>The sound of one tile walked on this board.</summary>
    public string StepSound { get; set; } = "step_stone";

    private static void Sound(string name, float volumeDb = 0f) => SoundBoard.Instance?.Play(name, volumeDb);

    private void SoundStep(BattleEvent evt)
    {
        if (evt.Source!.AltitudeFeet <= 0) Sound(StepSound);
    }

    private static void SoundSwing(BattleEvent evt, bool thrown)
        => Sound(thrown ? "throw" : evt.Get(BattleEventKeys.RangedStrike, false) ? "shot" : "swing");

    private static void SoundHit(UnitVisual3D unit, BattleEvent evt, bool crit, bool spell)
    {
        if ((evt.IntValue ?? 0) == 0)
        {
            Sound("hit_blocked");
            return;
        }
        string kind = evt.DamageType?.ToString().ToLowerInvariant() ?? "";
        if (SoundBoard.Instance?.Play("hit_" + kind, spell ? UnderSpellDb : 0f) == false) Sound("hit_bludgeoning");
        if (crit) Sound("hit_critical");
        if (unit.Character.Health?.IsDead != true && unit.VoiceFolder is { } folder && System.Random.Shared.NextDouble() < HurtVoiceChance)
            SoundBoard.Instance?.PlayVoice("hurt", folder);
    }

    private static void SoundDeath(UnitVisual3D unit)
    {
        if (unit.VoiceFolder is { } folder) SoundBoard.Instance?.PlayVoice("death", folder);
        else Sound("downed");
    }

    private static void SoundCast(BattleEvent evt)
    {
        string? kind = CastOf(evt) is { } spell ? SpellVfxCatalog.For(spell, evt.Source)?.For(evt.Source).Cast : null;
        if (SoundBoard.Instance?.PlayMagic("cast", kind) == false) Sound("cast_arcane");
    }

    /// <summary>The sound of an effect placed on the board: its spell's kind of magic, else one its scene is named for.</summary>
    public static void SoundEffect(StockSpellFx effect)
        => _ = SoundBoard.Instance?.PlayMagic("spell", SpellVfxCatalog.Find(effect.SpellId)?.Cast) == true
            || SoundBoard.Instance?.PlayMagic("spell", System.IO.Path.GetFileNameWithoutExtension(effect.SceneFilePath)) == true;
}
