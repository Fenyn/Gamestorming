using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private void CheckSpellRankBounds(SquadAssembly ui, Vector2I resolution)
    {
        var ranks = ui.GetNode<Control>("%SpellbookRanks");
        var title = ui.GetNode<Control>("%DetailTitle").GetGlobalRect();
        var subtitle = ui.GetNode<Control>("%DetailSubtitle").GetGlobalRect();
        var panes = new[] { "%DetailLeft", "%DetailMiddle" }.Select(name => ui.GetNode<Control>(name).GetGlobalRect());
        var rect = ranks.GetGlobalRect();
        Check($"rank strip stays above browsing and clear of title at {resolution}", ranks.IsVisibleInTree()
            && GetViewport().GetVisibleRect().Encloses(rect) && !rect.Intersects(title) && !rect.Intersects(subtitle)
            && panes.All(pane => rect.End.Y <= pane.Position.Y)
            && SpellRankTabs(ui).Where(tab => tab.Visible).All(tab => Mathf.IsEqualApprox(tab.GlobalPosition.Y, SpellRankTabs(ui)[0].GlobalPosition.Y)));
        Check($"spell list scrolling owns no rank controls at {resolution}", !Descendants<Button>(ui.Left)
            .Any(button => button.Name.ToString().StartsWith("Rank")));
    }

    private async Task CheckCompactSpellPalette(FreeplayDirector screen, SquadAssembly ui)
    {
        int initialLevel = screen.Session.Progress.StartingLevel;
        foreach (var resolution in DetailResolutions)
        {
            GetWindow().Size = resolution; await WaitSeconds(.15f);
            foreach (var fixture in new[] { ("tharr", 3, 1), ("tharr", 3, 0), ("fenwick", 3, 0), ("fenwick", 10, 5) })
            {
                var (heroId, level, rank) = fixture;
                screen.Session.Progress.StartingLevel = level;
                screen.ShowSpellbook(heroId, rank); await WaitSeconds(.4f);
                await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                var hero = PresetCharacters.BuildFreeplay(screen.Session.Progress.BuildFor(heroId), level);
                var rows = SpellRows(ui);
                var pool = FreeplaySpellbook.Pool(hero, rank);
                Check($"{heroId} rank {rank} palette preserves every full spell name at {resolution}",
                    rows.Select(row => row.Title).SequenceEqual(pool.Select(spell => spell.ActionName)));
                Check($"{heroId} rank {rank} complete labels remain readable at {resolution}", rows.All(row =>
                {
                    var name = row.GetNode<Label>("%SpellName");
                    var state = row.GetNode<Label>("%SpellState");
                    return Descendants<Label>(row).Where(label => label.Visible)
                        .All(label => row.GetGlobalRect().Grow(1).Encloses(label.GetGlobalRect()))
                        && name.GetVisibleLineCount() == name.GetLineCount()
                        && !name.ClipText && name.VisibleCharacters == -1
                        && state.GetVisibleLineCount() == state.GetLineCount() && !state.ClipText && state.VisibleCharacters == -1;
                }));
                Check($"{heroId} rank {rank} choices have equal full widths and 56px heights at {resolution}",
                    rows.Length > 0 && rows.All(row => Mathf.IsEqualApprox(row.Size.X, rows[0].Size.X)
                        && Mathf.IsEqualApprox(row.Size.Y, 56) && Mathf.IsEqualApprox(row.Size.X, ui.Left.Size.X))
                    && rows.SelectMany((row, index) => rows.Skip(index + 1)
                        .Select(other => !row.GetGlobalRect().Intersects(other.GetGlobalRect()))).All(value => value));
                Check($"{heroId} rank {rank} icon name and assignment columns align at {resolution}", rows.All(row =>
                    new[] { "%SpellIcon", "%SpellName", "%SpellState" }.All(node =>
                        Mathf.IsEqualApprox(row.GetNode<Control>(node).GlobalPosition.X, rows[0].GetNode<Control>(node).GlobalPosition.X))
                    && row.GetNode<TextureRect>("%SpellIcon").Size == new Vector2(32, 32)
                    && row.GetNode<Label>("%SpellName").GetThemeFontSize("font_size") == 21));
                Check($"{heroId} rank {rank} has one selected spell at {resolution}", rows.Count(row => row.ButtonPressed) == 1);
                if (heroId == "tharr" && rank == 1)
                {
                    Check($"Thattr rank 1 has four ordered equal choices at {resolution}", rows.Length == 4
                        && rows.Zip(rows.Skip(1)).All(pair => pair.First.GetGlobalRect().End.Y <= pair.Second.GlobalPosition.Y));
                    Check($"assigned and unassigned spells retain identical geometry at {resolution}", rows.Any(row => row.GetNode<Label>("%SpellState").Text.Length > 0)
                        && rows.Any(row => row.GetNode<Label>("%SpellState").Text.Length == 0)
                        && rows.All(row => row.Size == rows[0].Size));
                }
                if (heroId == "tharr" && rank == 0)
                    Check($"Tharr shows its complete cantrip palette at {resolution}", rows.Length == pool.Count && rows.Length > 5);
                CheckSpellRankBounds(ui, resolution);
                CheckSpellBarBounds(ui, resolution);
                CheckSpellPreviewHierarchy(ui, resolution);
                SaveViewportCapture(ShotPath.PathJoin($"spell_uniform_{heroId}_l{level}_rank{rank}_{resolution.X}x{resolution.Y}.png"));
                if (heroId == "tharr" && rank == 1)
                {
                    var unassigned = rows.First(row => row.GetNode<Label>("%SpellState").Text.Length == 0);
                    await ClickControl(unassigned); await WaitSeconds(.2f);
                    await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                    CheckSpellPreviewHierarchy(ui, resolution);
                    Check($"unassigned preview keeps current occupant separate from selected spell at {resolution}",
                        Descendants<SpellbookPreview>(ui.Middle).Single() is var active && !active.Assign.Disabled
                        && active.Card.Detail!.Id == unassigned.SpellId && active.Card.GetNode<Label>("%ActionRules").Text == active.Card.Detail.Description);
                    SaveViewportCapture(ShotPath.PathJoin($"spell_uniform_unassigned_preview_{resolution.X}x{resolution.Y}.png"));
                }
                if (heroId == "fenwick" && rank == 0)
                {
                    var longest = rows.Single(row => row.Title == "Telekinetic Projectile");
                    ui.GetNode<ScrollContainer>("%DetailLeftScroll").EnsureControlVisible(longest);
                    await WaitSeconds(.1f);
                    await ClickControl(longest); await WaitSeconds(.2f);
                    await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                    Check($"long spell name and effect remain readable at {resolution}", longest.ButtonPressed
                        && Descendants<SpellbookPreview>(ui.Middle).Single().Card.Detail!.Id == longest.SpellId
                        && longest.GetNode<Label>("%SpellName").GetLineCount() == 1
                        && Descendants<Ungilded.UI.ActionDetailCard>(ui.Middle).All(card => MeaningfulDescription(card.Detail!.Description)));
                    SaveViewportCapture(ShotPath.PathJoin($"spell_uniform_long_name_{resolution.X}x{resolution.Y}.png"));
                }
                if (heroId == "fenwick" && rank == 5)
                {
                    var scroll = ui.GetNode<ScrollContainer>("%DetailLeftScroll");
                    var resources = ui.GetNode<Control>("%SpellbookResources");
                    var bounds = resources.GetGlobalRect();
                    scroll.ScrollVertical = (int)scroll.GetVScrollBar().MaxValue; await WaitSeconds(.1f);
                    Check($"dense spell pool scroll keeps resources fixed at {resolution}", rows.Length >= 14 && scroll.ScrollVertical > 0
                        && resources.GetGlobalRect() == bounds && resources.IsVisibleInTree());
                    SaveViewportCapture(ShotPath.PathJoin($"spell_uniform_dense_scrolled_{resolution.X}x{resolution.Y}.png"));
                }
            }
            screen.Session.Progress.StartingLevel = 3;
            var duplicateBuild = screen.Session.Progress.BuildFor("tharr");
            var savedAssignments = duplicateBuild.Spells.ToArray();
            var duplicateHero = PresetCharacters.BuildFreeplay(duplicateBuild, 3);
            string repeated = FreeplaySpellbook.Assigned(duplicateHero, 1).First(spell => spell.ActionName == "Heal").SpellId;
            FreeplaySpellbook.Assign(duplicateBuild, duplicateHero, 1, 1, repeated);
            screen.ShowSpellbook("tharr", 1, selectedId: repeated); await WaitSeconds(.15f);
            var repeatedRow = SpellRows(ui).Single(row => row.SpellId == repeated);
            var repeatedState = repeatedRow.GetNode<Label>("%SpellState");
            Check($"repeated preparations keep their complete state inside uniform rows at {resolution}",
                SpellSlots(ui).Count(slot => slot.AssignedId == repeated) == 3 && repeatedState.Text == "3 slots"
                && repeatedRow.TooltipText.Contains("01, 02, 03")
                && repeatedState.GetVisibleLineCount() == repeatedState.GetLineCount()
                && repeatedRow.GetGlobalRect().Grow(1).Encloses(repeatedState.GetGlobalRect()) && repeatedRow.Size.Y == 56);
            SaveViewportCapture(ShotPath.PathJoin($"spell_uniform_duplicate_preparations_{resolution.X}x{resolution.Y}.png"));
            duplicateBuild.Spells.Clear(); duplicateBuild.Spells.AddRange(savedAssignments);
            screen.ShowSpellbook("fenwick", 1); await WaitSeconds(.1f);
            Press(Descendants<SpellbookPaletteRow>(ui.GetNode<Control>("%SpellbookResources")).First(button => button.Title == "Force Bolt"));
            await WaitSeconds(.1f);
            Check($"focus spell remains inspect-only with top ranks at {resolution}",
                !Descendants<Button>(ui.Middle).Any(button => button.IsVisibleInTree()) && SpellRows(ui).All(row => !row.ButtonPressed)
                && SpellSlots(ui).All(slot => !slot.ButtonPressed));
            SaveViewportCapture(ShotPath.PathJoin($"spell_uniform_focus_{resolution.X}x{resolution.Y}.png"));
            screen.ShowCharacter("fenwick"); await WaitSeconds(.1f);
            Check($"caster loadout removes both spell strips at {resolution}",
                !ui.GetNode<Control>("%SpellbookRanks").Visible && !ui.SlotBar.Visible);
            screen.ShowRoster(); await WaitSeconds(.1f);
            Check($"roster removes both spell strips at {resolution}",
                !ui.GetNode<Control>("%SpellbookRanks").Visible && !ui.SlotBar.Visible);
        }
        screen.Session.Progress.StartingLevel = initialLevel;
    }

    private void CheckSpellPreviewHierarchy(SquadAssembly ui, Vector2I resolution)
    {
        var preview = Descendants<SpellbookPreview>(ui.Middle).Single();
        var body = preview.Card.GetNode<Label>("%ActionRules");
        var scroll = ui.Middle.GetParent<ScrollContainer>();
        var title = preview.GetNode<Label>("%ActionName");
        Check($"preview has one visible spell identity with cost before effect at {resolution}",
            title.IsVisibleInTree() && title.Text == preview.Card.Detail!.Name
            && Descendants<Label>(preview).Count(label => label.IsVisibleInTree() && label.Text == title.Text) == 1
            && preview.GetNode<Label>("%ActionUse").IsVisibleInTree()
            && title.GetGlobalRect().End.Y <= body.GlobalPosition.Y);
        Check($"preview effect and explicit target are visible without scrolling at {resolution}",
            MeaningfulDescription(body.Text) && scroll.GetGlobalRect().Grow(1).Encloses(body.GetGlobalRect())
            && preview.Context.IsVisibleInTree() && preview.Context.Text.Contains("slot")
            && scroll.GetGlobalRect().Grow(1).Encloses(preview.Assign.GetGlobalRect()));
    }
}
