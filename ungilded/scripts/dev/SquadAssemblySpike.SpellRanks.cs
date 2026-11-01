using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private void CheckSpellRankRules()
    {
        foreach (string heroId in FreeplayRoster.All.Where(h => h.Class is "Wizard" or "Cleric" or "Sorcerer" or "Psychic" or "Magus" or "Summoner").Select(h => h.Id))
        foreach (int level in new[] { 1, 3, 10 })
        {
            var build = new FreeplayBuild { HeroId = heroId };
            var hero = PresetCharacters.BuildFreeplay(build, level);
            var ranks = FreeplaySpellbookLayout.Ranks(hero, 10);
            Check($"{heroId} L{level} displays ten ordered ranks", ranks.Select(r => r.Rank).SequenceEqual(Enumerable.Range(0, 10)));
            Check($"{heroId} L{level} rank availability follows assigned spells", ranks.All(r =>
                r.AssignedCount == FreeplaySpellbook.Assigned(hero, r.Rank).Count && r.IsAvailable == (r.AssignedCount > 0)));
            Check($"{heroId} L{level} current positions separate assignments from catalog gaps", ranks.All(r =>
                r.Slots.Count(s => s.State == FreeplaySpellSlotState.Assigned) == r.AssignedCount
                && r.Slots.Count(s => s.State != FreeplaySpellSlotState.Locked) == r.CurrentPositionCount
                && r.Slots.Select(s => s.Index).SequenceEqual(Enumerable.Range(0, r.Slots.Count))));
            Check($"{heroId} L{level} locked positions have a supported future level", ranks.All(r => r.Slots
                .Where(s => s.State == FreeplaySpellSlotState.Locked).All(s => s.UnlockLevel > level && s.UnlockLevel <= 10)));
            Check($"{heroId} L{level} ranks above the level cap have no projected positions", ranks.Where(r => r.Rank >= 6)
                .All(r => !r.IsAvailable && r.Slots.Count == 0));
            var snapshot = build.Spells.ToArray();
            string validId = FreeplaySpellbook.Assigned(hero, 0).Select(FreeplaySpellbook.BaseId).FirstOrDefault() ?? "missing-spell";
            Check($"{heroId} L{level} display positions cannot become assignments", ranks.All(r => r.Slots
                .Where(s => s.State != FreeplaySpellSlotState.Assigned).All(s =>
                    !FreeplaySpellbook.Assign(build, hero, r.Rank, s.Index, validId))) && snapshot.SequenceEqual(build.Spells));
            var futureHeroes = ranks.SelectMany(r => r.Slots).Where(s => s.UnlockLevel.HasValue).Select(s => s.UnlockLevel!.Value)
                .Distinct().ToDictionary(future => future, future => PresetCharacters.BuildFreeplay(build, future));
            Check($"{heroId} L{level} locked positions match constructed future capacity", ranks.All(r => r.Slots
                .Where(s => s.State == FreeplaySpellSlotState.Locked).All(s =>
                    futureHeroes[s.UnlockLevel!.Value].Spellcasting.GetMaxSlots(r.Rank) > s.Index)));
        }
        var wizard = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "fenwick" }, 1);
        var wizardRank = FreeplaySpellbookLayout.Ranks(wizard, 10)[1];
        Check("wizard school preparation grows at level 2", wizardRank.CurrentPositionCount == 3
            && wizardRank.Slots.Any(s => s.State == FreeplaySpellSlotState.Locked && s.Index == 3 && s.UnlockLevel == 2));
        var sorcerer = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "flick" }, 3);
        sorcerer.Spellcasting.LeveledSpells.Remove(FreeplaySpellbook.Assigned(sorcerer, 2).Last());
        var shortage = FreeplaySpellbookLayout.Ranks(sorcerer, 10);
        Check("incomplete repertoire uses unavailable current positions", shortage.Any(r => r.Slots.Any(s => s.State == FreeplaySpellSlotState.Unavailable))
            && shortage.SelectMany(r => r.Slots).Where(s => s.State == FreeplaySpellSlotState.Unavailable).All(s => s.UnlockLevel == null));
        int unavailable = shortage[2].Slots.Single(s => s.State == FreeplaySpellSlotState.Unavailable).Index;
        Check("unavailable repertoire position cannot become an assignment", !FreeplaySpellbook.CanAssign(sorcerer, 2, unavailable,
            FreeplaySpellbook.BaseId(FreeplaySpellbook.Assigned(sorcerer, 2)[0])));
        string summonerId = FreeplayRoster.All.Single(h => h.Class == "Summoner").Id;
        var summoner = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = summonerId }, 5);
        var retained = FreeplaySpellbookLayout.Ranks(summoner, 10)[1];
        Check("retained low-rank repertoire stays inspectable after casting slots move", summoner.Spellcasting.GetMaxSlots(1) == 0
            && retained.IsAvailable && retained.AssignedCount > 0 && retained.Slots.All(s => s.State == FreeplaySpellSlotState.Assigned));
    }

    private async Task CheckSpellRankInteraction(FreeplayDirector screen, SquadAssembly ui)
    {
        int initialLevel = screen.Session.Progress.StartingLevel;
        screen.Save();
        foreach (var resolution in DetailResolutions)
        {
            GetWindow().Size = resolution; await WaitSeconds(.15f);
            foreach (var fixture in new[] { ("fenwick", 1, 1), ("fenwick", 3, 2), ("flick", 4, 2), ("fenwick", 10, 5) })
            {
                var (heroId, level, rank) = fixture;
                screen.Session.Progress.StartingLevel = level;
                screen.ShowSpellbook(heroId, rank); await WaitSeconds(.15f);
                var hero = PresetCharacters.BuildFreeplay(screen.Session.Progress.BuildFor(heroId), level);
                var layout = FreeplaySpellbookLayout.Ranks(hero, screen.MaximumLevel);
                var tabs = SpellRankTabs(ui);
                Check($"{heroId} L{level} has fixed rank controls at {resolution}", tabs.Length == 10
                    && tabs.Select(b => b.Text).SequenceEqual(new[] { "Cantrips", "1", "2", "3", "4", "5", "6", "7", "8", "9" }));
                Check($"{heroId} L{level} rank controls match legal availability at {resolution}", tabs.Select((b, i) =>
                    b.Visible && b.Disabled == !layout[i].IsAvailable && (!b.Disabled || b.FocusMode == Control.FocusModeEnum.None)).All(v => v)
                    && tabs.Single(b => b.ButtonPressed).Name == $"Rank{rank}");
                var ranks = ui.GetNode<Control>("%SpellbookRanks").GetGlobalRect();
                var visibleTabs = tabs.Where(b => b.Visible).ToArray();
                Check($"current ranks fit the top strip at {resolution}", visibleTabs.All(b => ranks.Grow(1).Encloses(b.GetGlobalRect()))
                    && visibleTabs.SelectMany((b, i) => visibleTabs.Skip(i + 1).Select(other => !b.GetGlobalRect().Intersects(other.GetGlobalRect()))).All(v => v));
                CheckSpellRankBounds(ui, resolution);
                var placeholders = ui.SlotBar.Slots.GetChildren().OfType<SpellbookSlot>().Where(s => s.Disabled).ToArray();
                var expected = layout[rank].Slots.Where(s => s.State == FreeplaySpellSlotState.Unavailable).ToArray();
                Check($"{heroId} L{level} disabled cells match model positions at {resolution}", placeholders.Length == expected.Length
                    && placeholders.All(s => s.FocusMode == Control.FocusModeEnum.None && !s.IsDropTarget && !s.IsDropHovered));
                await Capture($"spell_ranks_{heroId}_l{level}_rank{rank}_{resolution.X}x{resolution.Y}.png");
                if (resolution == DetailResolutions[0] && heroId == "fenwick" && level == 1)
                {
                    var build = screen.Session.Progress.BuildFor(heroId);
                    var before = build.Spells.ToArray(); string save = SpellSave();
                    Check("future ranks stay visible and disabled while future preparations are hidden", tabs[9].Visible && tabs[9].Disabled
                        && ui.SlotBar.Slots.GetChildCount() == layout[rank].CurrentPositionCount);
                    tabs[1].GrabFocus();
                    await ClickControl(tabs[9]); await AcceptFocused();
                    tabs = SpellRankTabs(ui);
                    Check("unavailable rank navigation preserves the selection and save", tabs[1].ButtonPressed
                        && !tabs[9].HasFocus() && before.SequenceEqual(build.Spells) && save == SpellSave());
                    screen.ShowSpellbook(heroId, 9); await WaitSeconds(.1f);
                    Check("opening a future rank falls back without changing the save", SpellRankTabs(ui)[0].ButtonPressed
                        && before.SequenceEqual(build.Spells) && save == SpellSave());
                    tabs = SpellRankTabs(ui);
                    await ClickControl(tabs[0]); await WaitSeconds(.1f);
                    Check("enabled rank mouse navigation selects cantrips without saving", SpellRankTabs(ui)[0].ButtonPressed
                        && before.SequenceEqual(build.Spells) && save == SpellSave());
                    SpellRankTabs(ui)[1].GrabFocus(); await AcceptFocused(); await WaitSeconds(.1f);
                    Check("enabled rank keyboard navigation restores prepared rank without saving", SpellRankTabs(ui)[1].ButtonPressed
                        && before.SequenceEqual(build.Spells) && save == SpellSave());
                }
            }
        }
        screen.Session.Progress.StartingLevel = initialLevel;
        screen.ShowSpellbook("fenwick", 1);
    }

    private static Button[] SpellRankTabs(SquadAssembly ui) => Descendants<Button>(ui.GetNode<Control>("%SpellbookRanks"))
        .Where(b => b.Name.ToString().StartsWith("Rank") && int.TryParse(b.Name.ToString()[4..], out _))
        .OrderBy(b => int.Parse(b.Name.ToString()[4..])).ToArray();
}
