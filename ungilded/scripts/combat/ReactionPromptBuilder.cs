using System;
using System.Collections.Generic;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Reactions;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>Translates the engine's reaction context into the compact prompt view. Read-only.</summary>
internal static class ReactionPromptBuilder
{
    internal static ReactionPromptView Build(ReactionPromptContext ctx)
    {
        string description = ctx.PromptInfo.Description ?? "";
        var figures = new List<FigureView>();
        string accept = "Use";

        if (string.IsNullOrEmpty(description))
        {
            switch (ctx.Trigger)
            {
                // Shield Block and Shield Warden show what the block stops; another damage reaction (Ferocity)
                // shows its name alone.
                case ReactionTrigger.Damage when ctx.PromptInfo.Style == ReactionPromptStyle.ShieldBlockPreview:
                    description = ShieldBlock(ctx, figures);
                    if (figures.Count > 0) accept = "Block";
                    break;
                case ReactionTrigger.Movement:
                case ReactionTrigger.Action:
                    description = "";
                    accept = "Strike";
                    AddStrikeFigures(ctx, figures);
                    break;
                default:
                    description = "";
                    break;
            }
        }
        else if (ctx.PromptInfo.Style == ReactionPromptStyle.AttackPreview)
        {
            accept = "Strike";
            AddStrikeFigures(ctx, figures);
        }

        if (ctx.Trigger == ReactionTrigger.ReactionSpell && ctx.ReactionSpell != null)
            return ReactionSpell(ctx);

        return new ReactionPromptView
        {
            ReactorName = ctx.Reactor.Name,
            ReactorId = ctx.Reactor.UniqueId,
            SourceId = ctx.Source?.UniqueId,
            ReactionName = ctx.ReactionName,
            Title = $"{ctx.ReactionName}?",
            AcceptLabel = accept,
            Figures = figures,
            Trigger = Trigger(ctx),
            Description = description,
        };
    }

    /// <summary>What set the reaction off, in one sentence, so the prompt says why it appeared. The
    /// mover goes by its compact log name ("Goblin C"), so the line fits beside the title.</summary>
    private static string Trigger(ReactionPromptContext ctx)
    {
        string source = ctx.Source == null ? "An enemy" : Ungilded.UI.CombatLogFormat.ShortName(ctx.Source.Name);
        string reactor = ctx.Reactor.Name;
        return ctx.Trigger switch
        {
            // Persistent damage, a fall or an affliction is no hit, so it gets no trigger line.
            ReactionTrigger.Damage => ctx.Damage?.Cause is DamageCause.Persistent or DamageCause.Fall
                    or DamageCause.Affliction or DamageCause.HpLoss ? ""
                : $"{source} hits {(ctx.ProtectedAlly ?? ctx.Reactor).Name} for {ctx.Damage?.TotalDamage ?? 0}.",
            // PF2e: the move trigger is leaving a square within reach, not leaving reach.
            ReactionTrigger.Movement => $"{source} leaves a square in {reactor}'s reach.",
            ReactionTrigger.Action => $"{source} acts within {reactor}'s reach.",
            ReactionTrigger.Save => ctx.Source == null
                ? $"{(ctx.ProtectedAlly ?? ctx.Reactor).Name} is about to attempt a saving throw."
                : $"{(ctx.ProtectedAlly ?? ctx.Reactor).Name} is about to save against {source}'s ability.",
            _ => "",
        };
    }

    /// <summary>A spell with a reaction cast time: the spell's prompt line is the trigger, its rules
    /// text is the hover, and the slot a spontaneous caster would spend is the one figure.</summary>
    private static ReactionPromptView ReactionSpell(ReactionPromptContext ctx)
    {
        var spell = ctx.ReactionSpell;
        var figures = new List<FigureView>();
        if (PF2e.Spellcasting.Reactions.ReactionSpells.LowestSlot(ctx.Reactor, spell as PF2e.Actions.SpellCastAction) is int slot)
            figures.Add(new FigureView("Slot", $"Rank {slot}"));
        string trigger = ctx.PromptInfo.Description ?? "";
        return new ReactionPromptView
        {
            ReactorName = ctx.Reactor.Name,
            ReactorId = ctx.Reactor.UniqueId,
            SourceId = ctx.Source?.UniqueId ?? ctx.ProtectedAlly?.UniqueId,
            ReactionName = ctx.ReactionName,
            Title = $"{ctx.ReactionName}?",
            AcceptLabel = "Cast",
            Figures = figures,
            Trigger = trigger == ctx.ReactionName ? "" : trigger,
            Description = spell.Description ?? "",
        };
    }

    private static string ShieldBlock(ReactionPromptContext ctx, List<FigureView> figures)
    {
        int incoming = ctx.Damage?.TotalDamage ?? 0;
        var shield = ctx.Reactor.Equipment?.EquippedShield;
        int absorbed = Math.Min(PF2e.Utilities.ShieldWeaponRules.GetBlockHardness(ctx.Reactor), incoming);
        int rest = incoming - absorbed;
        string target = (ctx.ProtectedAlly ?? ctx.Reactor).Name;
        string description = $"Blocking stops {absorbed}. {target} and the shield each take {rest}.";
        if (shield == null) return description;

        int after = Math.Max(0, shield.CurrentHP - rest);
        bool broken = after <= shield.BrokenThreshold;
        figures.Add(new FigureView(target, rest.ToString()) { Before = incoming.ToString() });
        figures.Add(new FigureView(after == 0 ? "Shield destroyed" : broken ? "Shield breaks" : "Shield",
            after.ToString()) { Before = shield.CurrentHP.ToString() });
        return description;
    }

    private static void AddStrikeFigures(ReactionPromptContext ctx, List<FigureView> figures)
    {
        if (ctx.Source == null) return;
        Forecast preview;
        try
        {
            preview = ForecastBuilder.Attack(ctx.Reactor, ctx.Source,
                ctx.PromptInfo.PreviewStrike is { } strike
                    ? CombatPreviewCalculator.CalculateAttackPreview(ctx.Reactor, ctx.Source, strike)
                    : CombatPreviewCalculator.CalculateAttackPreview(ctx.Reactor, ctx.Source, mapOverride: 0));
        }
        catch (Exception e)
        {
            Godot.GD.PushWarning($"[ReactionPrompt] {ctx.ReactionName} forecast failed, so the prompt shows no hit chance: {e.Message}");
            return;
        }
        // "Hit 75%", or "Attack +7" while the target's AC is masked, then the damage formula.
        figures.AddRange(ForecastFigures.Lead(preview));
    }
}
