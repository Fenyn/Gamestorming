using System.Linq;
using Godot;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private Label CampHeading(Node parent, string text)
    {
        var label = Text(parent, text); label.ThemeTypeVariation = "DetailHeading";
        label.RemoveThemeFontSizeOverride("font_size"); return label;
    }
    private Label CampContext(Node parent, string text)
    {
        var label = Text(parent, text); label.ThemeTypeVariation = "DetailContext";
        label.RemoveThemeFontSizeOverride("font_size"); return label;
    }
    private static void ClearCampRows(Node parent)
    {
        foreach (var child in parent.GetChildren()) { parent.RemoveChild(child); child.QueueFree(); }
    }
    private void ClearCampPreview()
    {
        ClearCampRows(_assembly.Right);
        _assembly.GetNode<ScrollContainer>("%DetailRightScroll").ScrollVertical = 0;
    }
    private void ShowBuildChoices(string heroId, FreeplaySlot slot, string? selectedId = null)
    {
        CampDetail(FreeplayRoster.Find(heroId).Name, $"Level {slot.Level}     /     {slot.Kind}");
        SetCampBack(() => ShowCharacterFeats(heroId), "Back to loadout");
        _assembly.Stage.Focus(heroId);
        var p = Session.Progress;
        var build = p.PreviewBuild(heroId);
        var current = build.Picks.FirstOrDefault(p => p.Level == slot.Level && p.Slot == slot.Kind);
        var candidate = build.Copy();
        int slotOrder = FreeplayOptions.Slots(heroId, Session.Progress.StartingLevel, build.Instinct).ToList().IndexOf(slot);
        var allowedSlots = FreeplayOptions.Slots(heroId, Session.Progress.StartingLevel, build.Instinct).Take(slotOrder).ToHashSet();
        candidate.Picks = candidate.Picks.Where(p => allowedSlots.Contains(new(p.Level, p.Slot))).ToList();
        var hero = PresetCharacters.BuildFreeplay(candidate, slot.Level);
        hero.BuildChoices.FaithRetrainingAllowed = true;
        var eligible = FreeplayOptions.Eligible(candidate, slot, hero, p.Unlocked).Select(o => o.Id).ToHashSet();
        var options = FreeplayOptions.ForSlot(slot).Where(o => o.Heroes.Length == 0 || o.Heroes.Contains(heroId))
            .OrderBy(o => o.Level).ThenBy(o => o.Name).ToArray();
        var selected = options.FirstOrDefault(o => o.Id == selectedId) ?? options.FirstOrDefault(o => o.Id == current?.Option)
            ?? options.FirstOrDefault(o => eligible.Contains(o.Id)) ?? options.FirstOrDefault();
        var chosen = candidate.Picks.Select(pick => pick.Option).ToHashSet();
        int laterPicks = build.Picks.Count(pick => !allowedSlots.Contains(new(pick.Level, pick.Slot))
            && !(pick.Level == slot.Level && pick.Slot == slot.Kind));
        CampContext(_assembly.Left, $"{eligible.Count} available / {options.Length} options");
        var group = new ButtonGroup();
        void Preview(FreeplayOption option)
        {
            ClearCampPreview();
            var access = FreeplayAccess.Option(option, p, FeatCost);
            bool assigned = current?.Option == option.Id;
            CampContext(_assembly.Right, $"Level {option.Level}   /   {option.Slot}");
            CampHeading(_assembly.Right, option.Name);
            CampAccess(_assembly.Right, access, access.Owned ? null : () =>
            {
                if (p.BuyOption(option.Id, FeatCost)) Save();
                ShowBuildChoices(heroId, slot, option.Id);
            });
            CampAchievement(_assembly.Right, FreeplayAchievements.ForOption(option), () => ShowBuildChoices(heroId, slot, option.Id));
            var missing = FreeplayOptionRequirements.Check(option, hero, chosen).Where(requirement => !requirement.Met)
                .Select(requirement => requirement.Label == $"Level {option.Level}"
                    ? $"Level {option.Level}+ feat slot" : requirement.Label).ToList();
            if (chosen.Contains(option.Id)) missing.Add("Already assigned in an earlier slot");
            CampFields(_assembly.Right, new("This slot", assigned ? "Assigned" : eligible.Contains(option.Id) ? "Available" : "Unavailable"));
            CampRequirements(_assembly.Right, missing);
            if (laterPicks > 0 && !assigned)
            {
                var consequence = CampContext(_assembly.Right, $"Later feats / {laterPicks} reset");
                consequence.TooltipText = "Changing this feat clears later feat picks. Unlocked eligible feats fill those slots again.";
            }
            Button(_assembly.Right, assigned ? "Assigned" : "Assign", () =>
            {
                if (!p.Heroes.Contains(heroId)
                    || !FreeplayOptions.Eligible(candidate, slot, hero, p.Unlocked).Any(o => o.Id == option.Id)
                    || current?.Option == option.Id) return;
                var replacement = candidate.Copy();
                replacement.Picks.Add(new(slot.Level, slot.Kind, option.Id));
                void Assign()
                {
                    p.Builds[heroId] = replacement;
                    Session.PrepareBuilds(); Save(); ShowCharacterFeats(heroId);
                }
                if (option.Id == "minor-magic") ShowMinorMagicSelection(heroId, build.MinorMagic,
                    choice => { replacement.MinorMagic = choice; Assign(); }, () => ShowBuildChoices(heroId, slot, option.Id));
                else if (FreeplayFaithSelections.RequiresChoice(option.Id)) ShowFaithFeatSelection(candidate, option.Id, slot.Level, true,
                    choice => { FreeplayFaithSelections.Apply(replacement, choice); Assign(); }, () => ShowBuildChoices(heroId, slot, option.Id));
                else Assign();
            }, disabled: !p.Heroes.Contains(heroId) || assigned || !eligible.Contains(option.Id));
            _assembly.Right.AddChild(new HSeparator());
            CampOption(_assembly.Right, option);
        }
        CampBrowseSections(_assembly.Left, options, option => option.Id == current?.Option || eligible.Contains(option.Id), option =>
        {
            var access = FreeplayAccess.Option(option, p, FeatCost);
            string state = option.Id == current?.Option ? "Assigned" : !access.Owned ? "Locked"
                : eligible.Contains(option.Id) ? "Available" : "Requires";
            _assembly.AddChoice(_assembly.Left, option.Name, OptionContext(option, access),
                state, option == selected, group, () => Guard(() => Preview(option)), option.Description, access.Owned);
        }, option => !p.Unlocked.Contains(option.Id));
        if (selected != null) Preview(selected);
        else CampContext(_assembly.Right, "No options");
    }
}
