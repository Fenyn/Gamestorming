using System;
using System.Linq;
using Godot;
using PF2e.Spellcasting.Exploration;

namespace Ungilded.Freeplay;

/// <summary>The map's Spells screen: each caster's exploration spells, the cast, and the records still running.</summary>
public partial class FreeplayDirector
{
    private void ShowExplorationSpells(string heroId, string? spellId = null)
    {
        Clear(); PresentRunStats(Session.Run);
        ResetRunBrowseScrolls();
        _heading.Text = "Spells";
        CampHeading(_left, "Casters");
        var people = new ButtonGroup();
        foreach (var caster in Session.Heroes.Where(h => h.Spellcasting != null))
            _assembly.AddChoice(_left, caster.Name, FreeplayRoster.Find(caster.Id).Class, $"{Session.ExplorationOptions(caster.Id).Count}",
                caster.Id == heroId, people, () => Guard(() => ShowExplorationSpells(caster.Id)));
        ShowActiveSpells(_left);

        var hero = Session.Heroes.First(h => h.Id == heroId);
        CampHeading(_middle, hero.Name);
        var options = Session.ExplorationOptions(heroId);
        var selected = options.FirstOrDefault(o => o.SpellId == spellId) ?? options.FirstOrDefault();
        var group = new ButtonGroup();
        foreach (var option in options)
            _assembly.AddChoice(_middle, option.Name, RankText(option), CastTimeText(option), option == selected, group,
                () => Guard(() => Preview(option)), option.Spell.Description ?? "");
        if (selected != null) Preview(selected);
        else _rightColumn.Visible = false;
        PrimaryButton("Map", ShowRun);

        void Preview(ExplorationOption option)
        {
            ClearCampRows(_right);
            GetNode<ScrollContainer>("%Right").ScrollVertical = 0;
            CampHeading(_right, option.Name).TooltipText = option.Spell.Description ?? "";
            CampFields(_right, new("Rank", RankText(option)), new("Cast time", CastTimeText(option)), new("Cost", CostText(option)));
            if (option.TargetsCreatures)
                foreach (var target in Session.Heroes.Where(h => !h.Health.IsDead))
                    Button(_right, $"Cast on {target.Name}", () => CastExploration(heroId, option.SpellId, target.Id));
            else Button(_right, "Cast", () => CastExploration(heroId, option.SpellId, null));
        }
    }

    private async void CastExploration(string heroId, string spellId, string? targetId)
    {
        try
        {
            var result = await Session.CastExplorationAsync(heroId, spellId, targetId);
            Save();
            if (Session.Run.Defeated) { ShowRun(); return; }
            ShowExplorationSpells(heroId, spellId);
            if (result.Outcome != PF2e.Actions.ActionExecutionResult.Completed) _notice.Present(result.Reason ?? "");
        }
        catch (Exception e) { GD.PushError($"[Freeplay] {e}"); _notice.Present(e.Message); }
    }

    /// <summary>The party's running exploration records as name and time-left pairs. Nothing when none run.</summary>
    private void ShowActiveSpells(Node parent)
    {
        var records = Session.ExplorationRecords;
        if (records.Count == 0) return;
        CampHeading(parent, "Active");
        AddPairs(parent, records.Select(r => (r.SpellName ?? r.SpellId, DurationText(r), DurationHover(r))).ToArray());
    }

    private string DurationHover(ExplorationRecord record)
    {
        string caster = Session.Heroes.FirstOrDefault(h => h.Id == record.CasterId)?.Name ?? record.CasterId;
        string ends = record.Duration switch
        {
            ExplorationDurationKind.NextNode => "Takes effect at the next node, then ends.",
            ExplorationDurationKind.UntilDailyPreparations => "Ends at the next rest.",
            ExplorationDurationKind.Unlimited => "Lasts until dismissed.",
            _ => "Travel, rest and casting use up its time.",
        };
        return $"Cast by {caster}. {ends}";
    }

    private static string DurationText(ExplorationRecord record) => record.Duration switch
    {
        ExplorationDurationKind.NextNode => "Next node",
        ExplorationDurationKind.UntilDailyPreparations => "Until rest",
        ExplorationDurationKind.Unlimited => "Unlimited",
        _ => record.Remaining.TotalHours >= 1
            ? $"{(int)record.Remaining.TotalHours} h {record.Remaining.Minutes:00} min"
            : record.Remaining.TotalMinutes >= 1 ? $"{(int)Math.Ceiling(record.Remaining.TotalMinutes)} min" : $"{(int)Math.Ceiling(record.Remaining.TotalSeconds)} s",
    };

    private static string RankText(ExplorationOption option)
        => option.Spell.Spell.IsCantrip ? $"Cantrip {option.Rank}" : $"Rank {option.Rank}";

    private static string CostText(ExplorationOption option)
        => option.Spell.Spell.IsCantrip ? "None" : option.Spell.Spell.IsFocusSpell ? "1 Focus Point" : "Spell slot";

    private static string CastTimeText(ExplorationOption option)
        => option.CastTime > TimeSpan.Zero ? ExplorationSpells.Describe(option.CastTime) : $"{6 * Math.Max(1, option.Actions)} s";
}
