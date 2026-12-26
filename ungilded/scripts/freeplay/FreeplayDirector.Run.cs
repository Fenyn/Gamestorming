using System;
using System.Linq;
using Godot;
using Ungilded.Presets;
using PF2e.Data;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    /// <summary>Recent route stops listed in the Route panel.</summary>
    [Export] public int RouteHistoryRows { get; set; } = 6;

    /// <summary>Width of the main action button at the bottom right.</summary>
    [Export] public float PrimaryButtonWidth { get; set; } = 240f;

    public void ShowRun()
    {
        Clear(); var run = Session.Run;
        _heading.Text = "Expedition";
        PresentRunStats(run);
        if (run.Dungeon is { } dungeon) ShowDungeonFacts(run, dungeon);
        else ShowRoute(run);
        ShowParty(run);
        if (run.Defeated)
        {
            CampHeading(_middle, "Defeat");
            CampContext(_middle, $"Lost: {run.Gold} gold, run equipment");
            _rightColumn.Visible = false;
            PrimaryButton("Back to party", () => { Session.Finish(false); Save(); ShowCamp(); }); return;
        }
        if (Session.PrepareDraft() is { } draft)
        {
            Save();
            _rightColumn.Visible = false;
            CampHeading(_middle, FreeplayRoster.Find(draft.HeroId).Name);
            CampContext(_middle, $"Level {draft.Level}     /     {draft.Slot}");
            var group = new ButtonGroup();
            foreach (string id in draft.Options)
            {
                var option = FreeplayOptions.Find(id);
                string status = Session.Progress.Unlocked.Contains(id) ? "Unlocked" : "This run only";
                _assembly.AddChoice(_middle, option.Name, status, "", false, group, () => Guard(() =>
                {
                    if (id == "minor-magic") ShowMinorMagicSelection(draft.HeroId, null,
                        choice => { Session.Choose(id, choice); Save(); ShowRun(); }, ShowRun);
                    else if (id == "elemental-evolution") ShowEvolutionSelection(Session.Run.Party.First(build => build.HeroId == draft.HeroId),
                        damage => { Session.Choose(id, null, damage); Save(); ShowRun(); }, ShowRun);
                    else if (FreeplayFaithSelections.RequiresChoice(id)) ShowFaithFeatSelection(Session.Run.Party.First(build => build.HeroId == draft.HeroId),
                        id, draft.Level, false, choice => { Session.Choose(id, null, null, choice); Save(); ShowRun(); }, ShowRun);
                    else { Session.Choose(id); Save(); ShowRun(); }
                }), option.Description);
            }
            return;
        }
        if (ShowField(run)) return;
        if (run.Current == null)
        {
            ShowActiveSpells(_right);
            _rightColumn.Visible = Session.ExplorationRecords.Count > 0;
            if (run.Dungeon is { } walked) { ShowDungeonMenu(walked); return; }
            _map.Visible = true; _map.Show(run, PF2e.Utilities.AnticipateAmbushRules.TravelTimeMultiplier(Session.Heroes));
            PrimaryButton($"Rest · {TravelRestHours} h", () => { Session.Rest(false); Save(); ShowRun(); },
                "Restore HP, spells, focus, and equipment. Rest advances time and renews daily preparations.");
            return;
        }
        var node = run.Current;
        CampHeading(_middle, node.Kind == FreeplayNodeKind.Exit && run.Dungeon is { Stairs.Length: > 0 } ? "Stairs" : NodeName(node.Kind));
        switch (node.Kind)
        {
            case FreeplayNodeKind.Exit:
                if (run.Dungeon is { } stairs) ShowStairs(stairs);
                Button(_middle, "Return", () => { Session.Finish(true); Save(); ShowCamp(); },
                    "Bank 80 roster XP and 2 points, plus 1 point per 25 gold. Run equipment and remaining gold expire."); break;
            case FreeplayNodeKind.Camp:
                Button(_middle, $"Rest · {CampRestHours} h", () => { Session.Rest(true); Save(); ShowRun(); },
                    "Restore HP, spells, focus, and equipment. Rest advances time and renews daily preparations."); break;
            case FreeplayNodeKind.Merchant: ShowShop(); break;
            case FreeplayNodeKind.Retraining: ShowRetraining(); break;
        }
        PrimaryButton("Continue", () => { Session.Continue(); Save(); ShowRun(); });
    }

    /// <summary>The Route panel: totals as label and value pairs, then the latest stops.</summary>
    private void ShowRoute(FreeplayRun run)
    {
        CampHeading(_left, "Route");
        const string banked = "Kept when the expedition ends, by return, defeat or abandon.";
        AddPairs(_left, ("Victories", $"{run.Wins}", ""), ("Bosses", $"{run.Bosses}", ""),
            ("Banked roster XP", $"{run.BankedExperience}", banked), ("Banked points", $"{run.BankedPoints}", banked));
        if (run.History.Count == 0) return;
        var recent = Text(_left, "Recent"); recent.ThemeTypeVariation = "BrowseSectionHeading";
        recent.RemoveThemeFontSizeOverride("font_size");
        foreach (var visited in run.History.TakeLast(RouteHistoryRows).Reverse())
            CampContext(_left, $"{NodeName(visited.Kind)} · {visited.Biome.Capitalize()}");
    }

    /// <summary>One card per hero along the bottom, with the hero's out-of-combat actions.</summary>
    private void ShowParty(FreeplayRun run)
    {
        bool busy = run.Defeated || run.Drafts.Count > 0 || run.Current != null && !run.CurrentResolved;
        bool ill = Session.Heroes.Any(hero => !hero.Health.IsDead && TreatDiseaseActivity.Diseases(hero).Any());
        foreach (var h in Session.Heroes)
        {
            // unconscious.json "You can't act": a hero who can't act shows its actions as unavailable.
            bool acts = FreeplaySession.CanAct(h);
            bool idle = busy || !acts;
            var card = AddHeroCard();
            string casting = h.Spellcasting is { } spells
                ? $"Focus {spells.CurrentFocusPoints} / {spells.MaxFocusPoints}     Spell slots "
                    + string.Join(" · ", Enumerable.Range(1, spells.HighestSlotRank).Select(r => spells.IsPreparedCaster
                        ? spells.LeveledSpells.Count(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == r) : spells.GetCurrentSlots(r)))
                : "";
            var diseases = Ungilded.Combat.AfflictionLabels.Lasting(h);
            card.Present(h.Name, FreeplayRoster.Find(h.Id).Class, h.Health.CurrentHP, h.Health.MaxHP, casting,
                FreeplayLights.Label(h), FreeplayLights.Tooltip(h), Ungilded.Combat.ConditionMarks.For(h),
                string.Join("\n", diseases.Select(d => $"{Ungilded.Combat.AfflictionLabels.Name(d)} · {Ungilded.Combat.AfflictionLabels.NextSave(d)}")),
                string.Join("\n", diseases.Select(d => $"{d.Definition.Name}: {Ungilded.Combat.AfflictionLabels.Hover(d)}")));
            if (h.Spellcasting != null)
                Button(card.Actions, "Spells", () => ShowExplorationSpells(h.Id),
                    run.Dungeon == null ? "Cast spells outside combat. Only on the map, before choosing the next node."
                        : "Cast spells outside combat. Not at a shop, a camp or stairs.",
                    !Session.CanCastExploration || Session.ExplorationOptions(h.Id).Count == 0);
            if (FreeplayPreparation.Applies(h))
                Button(card.Actions, "Prepare", () => ShowPreparation(h.Id),
                    "Fill spell slots from the spellbook. Slots change after a rest.", run.Defeated || run.Drafts.Count > 0 || !acts);
            Button(card.Actions, "Drink potion", () => { Session.Drink(h.Id); Save(); ShowRun(); },
                "Restore 1d8 HP outside combat.", run.Potions == 0 || h.Health.IsFullHealth || run.Defeated || !FreeplaySession.CanDrink(h));
            if (PF2e.RuleEvents.Features.RogueFeatCatalog.Has(h, "scoundrels-surprise"))
                Button(card.Actions, "Disguise · 10 min", () => { Session.PrepareDisguise(h.Id); Save(); ShowRun(); },
                    "Use a disguise kit to prepare a disguise. Creatures check it when combat begins.",
                    idle || !PF2e.Utilities.DisguiseRules.HasKit(h));
            if (FreeplayEmblazon.HasFeat(h))
                Button(card.Actions, "Emblazon", () => ShowEmblazon(h.Id), "Mark a weapon or shield with your deity's symbol. Takes 10 minutes.", idle);
            if (FalseFaithRules.HasFeature(h))
                Button(card.Actions, "False Faith", () => ShowFalseFaith(h.Id), "Pray to Droskar for 1 hour to use another deity's symbol and prayers.", idle);
            if (PF2e.Utilities.SkillCalculator.GetProficiency(h, PF2e.Data.Skill.Medicine) >= PF2e.Data.ProficiencyLevel.Trained && Ungilded.Rules.HealersToolkit.Carries(h))
                Button(card.Actions, "Treat Wounds", () => ShowTreatWounds(h.Id), "Attempt a Medicine check to heal one party member. Takes 10 minutes.", idle);
            if (ill && PF2e.Utilities.SkillCalculator.GetProficiency(h, PF2e.Data.Skill.Medicine) >= PF2e.Data.ProficiencyLevel.Trained && Ungilded.Rules.HealersToolkit.Carries(h))
                Button(card.NextActions, "Treat Disease", () => ShowTreatDisease(h.Id), $"Attempt a Medicine check to help one party member's next save. Takes {TreatDiseaseTime}.", idle);
            foreach (var patient in Session.SalvePatients(h.Id))
                Button(card.NextActions, $"Salve: {patient.Name}", () => { Session.UseSalve(h.Id, patient.Id); Save(); ShowRun(); },
                    $"{AntiparalysisSalve.Name}. {AntiparalysisSalve.Effect}", idle);
            if (h.Features.ActiveFeatures.OfType<PF2e.RuleEvents.Features.SacredGroundFeature>().Any())
                Button(card.Actions, "Sacred Ground", () => ShowSacredGround(h.Id), "Pray for 1 minute, then remain in the area for 10 minutes to regain HP equal to the caster's level.",
                    idle || !Session.CanUseSacredGround(h.Id));
            if (PF2e.RuleEvents.Features.RogueFeatCatalog.Has(h, "anticipate-ambush"))
            {
                bool watching = PF2e.Utilities.AnticipateAmbushRules.Active(h);
                Button(card.Actions, $"Ambush watch: {(watching ? "On" : "Off")}", () => { Session.SetAnticipateAmbush(h.Id, !watching); Save(); ShowRun(); },
                    "Anticipate ambush. Travel takes twice as long. Use Perception for initiative; enemies using Stealth take -2 circumstance.",
                    busy);
            }
        }
    }

    /// <summary>Rows of a label and its value, the values in one column after the longest label.</summary>
    private void AddPairs(Node parent, params (string Key, string Value, string Tooltip)[] pairs)
    {
        var grid = new GridContainer { Columns = 2, SizeFlagsHorizontal = Control.SizeFlags.ShrinkBegin };
        grid.AddThemeConstantOverride("h_separation", 24);
        grid.AddThemeConstantOverride("v_separation", 6);
        parent.AddChild(grid);
        foreach (var (key, value, tooltip) in pairs)
        {
            grid.AddChild(new Label
            {
                Text = key, ThemeTypeVariation = "DetailContext", TooltipText = tooltip, MouseFilter = tooltip.Length > 0 ? Control.MouseFilterEnum.Stop : Control.MouseFilterEnum.Ignore,
            });
            grid.AddChild(new Label { Text = value, HorizontalAlignment = HorizontalAlignment.Right });
        }
    }

    /// <summary>The screen's main action, bottom right, in the accent style.</summary>
    private Button PrimaryButton(string text, Action action, string tooltip = "")
    {
        var button = Button(_footer, text, action, tooltip);
        button.ThemeTypeVariation = "AccentButton";
        button.SizeFlagsHorizontal = Control.SizeFlags.ShrinkEnd;
        button.CustomMinimumSize = new Vector2(PrimaryButtonWidth, 0);
        button.Alignment = HorizontalAlignment.Center;
        return button;
    }

    public static string NodeName(FreeplayNodeKind kind) => kind switch
    {
        FreeplayNodeKind.Retraining => "Retraining", FreeplayNodeKind.Exit => "Exit",
        FreeplayNodeKind.Treasure => "Treasure", FreeplayNodeKind.Merchant => "Merchant",
        FreeplayNodeKind.Boss => "Boss", FreeplayNodeKind.Camp => "Camp", _ => "Battle",
    };
}
