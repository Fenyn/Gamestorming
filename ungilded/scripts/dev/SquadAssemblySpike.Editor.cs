using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckAssemblyEditor(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        var progress = screen.Session.Progress;
        Check("unavailable empty slots do not request choices", progress.Party.All(id =>
            FreeplayReadiness.UnassignedChoices(progress.PreviewBuild(id), progress.StartingLevel, progress.Unlocked) == 0));
        progress.BuildFor("fenwick").Picks.RemoveAll(pick => pick.Level == 2 && pick.Slot == FreeplayOptions.Class);
        foreach (var resolution in DetailResolutions)
        {
            GetWindow().Size = resolution;
            screen.ShowCamp();
            await WaitSeconds(.3f);
            var cards = ui.GetNode<HBoxContainer>("%Cards").GetChildren().Cast<SquadCard>().ToArray();
            var viewport = GetViewport().GetVisibleRect();
            Check($"overview cards fit at {resolution}", cards.All(c => viewport.Encloses(c.GetGlobalRect())));
            Check($"overview cards clear the footer at {resolution}", cards.All(c => c.GetGlobalRect().End.Y
                <= ui.GetNode<Button>("%CampTitle").GlobalPosition.Y));
            Check($"overview card actions fit at {resolution}", cards.All(c => new[] { "%Edit", "%Replace", "%Spellbook" }
                .Select(name => c.GetNode<Button>(name)).Where(b => b.Visible).All(b => c.GetGlobalRect().Encloses(b.GetGlobalRect()))));
            Check($"overview has visible unassigned advisories at {resolution}", cards.Any(c => c.GetNode<Button>("%Readiness").Text.Length > 0)
                && !ui.GetNode<Button>("%Depart").Disabled);
            SaveViewportCapture(ShotPath.PathJoin($"target_party_{resolution.X}x{resolution.Y}.png"));
            ui.GetNode<Button>("%DepartureNotice").EmitSignal(Button.SignalName.Pressed);
            Check("departure advisory opens first actionable hero", ui.GetNode<Label>("%DetailTitle").Text == "Fenwick"
                && ui.Right.GetChildren().OfType<Button>().Any(b => b.Text == "Assign" && !b.Disabled));
            screen.ShowCamp();
            cards = ui.GetNode<HBoxContainer>("%Cards").GetChildren().Cast<SquadCard>().ToArray();
            cards[2].GetNode<Button>("%Readiness").EmitSignal(Button.SignalName.Pressed);
            Check("readiness opens an eligible feat picker", ui.GetNode<Label>("%DetailSubtitle").Text.Contains("Level 2")
                && ui.Right.GetChildren().OfType<Button>().Any(b => b.Text == "Assign" && !b.Disabled));
            screen.ShowCamp();
            ui.GetNode<Button>("%UnlocksMenu").EmitSignal(Button.SignalName.Pressed);
            Check("unlock collection opens", ui.GetNode<Control>("%UnlocksPopup").Visible);
            ui.GetNode<Button>("%JournalMenu").EmitSignal(Button.SignalName.Pressed);
            Check("collections are exclusive", !ui.GetNode<Control>("%UnlocksPopup").Visible && ui.GetNode<Control>("%JournalPopup").Visible);
            ui.GetNode<Button>("%Bestiary").EmitSignal(Button.SignalName.Pressed);
            Check("journal opens bestiary", ui.IsDetail);
            screen.ShowCamp();
            ui.GetNode<HBoxContainer>("%Cards").GetChild<SquadCard>(2).GetNode<Button>("%Edit").EmitSignal(Button.SignalName.Pressed);
            Check("edit opens equipment", ui.GetNode<Button>("%TabEquipment").ButtonPressed);
            ui.GetNode<Button>("%SlotArmor").EmitSignal(Button.SignalName.Pressed);
            Check("changing slot keeps keyboard focus on slot", ui.GetNode<Button>("%SlotArmor").HasFocus());
            string buildBefore = JsonSerializer.Serialize(progress.PreviewBuild("fenwick"));
            string saveBefore = JsonSerializer.Serialize(store.Load().PreviewBuild("fenwick"));
            string? offHandBefore = progress.BuildFor("fenwick").OffHand;
            screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.OffHand, preview: "dagger");
            Check("preview keeps build and save", JsonSerializer.Serialize(progress.PreviewBuild("fenwick")) == buildBefore
                && JsonSerializer.Serialize(store.Load().PreviewBuild("fenwick")) == saveBefore);
            await WaitSeconds(.25f);
            Check($"equipment panels fit at {resolution}", new[] { "%EquipmentSlots", "%CombatSummary", "%DetailLeft", "%DetailRight" }
                .Select(name => ui.GetNode<Control>(name)).All(c => viewport.Encloses(c.GetGlobalRect())));
            Check("combat summary shares the equipment frame", ui.GetNode<Control>("%EquipmentSlots").GetGlobalRect()
                .Encloses(ui.GetNode<Control>("%CombatSummary").GetGlobalRect()));
            var comparisons = ui.Right.GetChildren().OfType<EquipmentComparisonRow>().ToArray();
            Check("comparison uses aligned readable columns", comparisons.Length >= 5 && comparisons.All(row =>
                new[] { "%Field", "%Current", "%Preview" }.All(name => row.GetNode<Label>(name).GetLineCount() <= 1
                    && row.GetGlobalRect().Grow(1).Encloses(row.GetNode<Label>(name).GetGlobalRect()))));
            Check("detail panels follow keyboard focus", ui.GetNode<ScrollContainer>("%DetailMiddleScroll").FollowFocus
                && ui.GetNode<ScrollContainer>("%DetailRightScroll").FollowFocus);
            SaveViewportCapture(ShotPath.PathJoin($"target_equipment_{resolution.X}x{resolution.Y}.png"));
            var diceRow = comparisons.Single(row => row.GetNode<Label>("%Field").Text == "Weapon dice");
            var improvedAttack = comparisons.Single(row => row.GetNode<Label>("%Field").Text == "Attack");
            Check("better attack preview is green", improvedAttack.GetNode<Label>("%Preview").GetThemeColor("font_color")
                == improvedAttack.GetThemeColor("comparison_improved", "Palette"));
            Check("weapon dice explanation can receive hover", diceRow.MouseFilter == Control.MouseFilterEnum.Pass
                && diceRow.TooltipText.Contains("ability modifiers"));
            ui.Right.GetChildren().OfType<Button>().Single(b => b.Text == "Item details").EmitSignal(Button.SignalName.Pressed);
            await WaitSeconds(.15f);
            var detailScroll = ui.GetNode<ScrollContainer>("%DetailRightScroll");
            detailScroll.ScrollVertical = (int)detailScroll.GetVScrollBar().MaxValue;
            await WaitSeconds(.15f);
            Check("expanded equipment details can scroll to the end", ui.Right.GetGlobalRect().End.Y <= detailScroll.GetGlobalRect().End.Y + 1);
            SaveViewportCapture(ShotPath.PathJoin($"target_equipment_expanded_{resolution.X}x{resolution.Y}.png"));
            ui.Right.GetChildren().OfType<Button>().Single(b => b.Text == "Item details").GrabFocus();
            await WaitSeconds(.15f);
            Check("focused detail control scrolls into view", detailScroll.GetGlobalRect().Grow(1)
                .Encloses(GetViewport().GuiGetFocusOwner().GetGlobalRect()));
            ui.Right.GetChildren().OfType<Button>().Single(b => b.Text == "Equip").EmitSignal(Button.SignalName.Pressed);
            Check("explicit equip commits and saves the selected slot", progress.BuildFor("fenwick").OffHand == "dagger"
                && store.Load().BuildFor("fenwick").OffHand == "dagger");
            Check("equip keeps keyboard focus in item list", GetViewport().GuiGetFocusOwner() is AssemblyChoice choice && choice.Title == "Dagger");
            screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.OffHand, preview: "torch");
            var worseAttack = ui.Right.GetChildren().OfType<EquipmentComparisonRow>().Single(row => row.GetNode<Label>("%Field").Text == "Attack");
            Check("worse attack preview is red", worseAttack.GetNode<Label>("%Preview").GetThemeColor("font_color")
                == worseAttack.GetThemeColor("comparison_worsened", "Palette"));
            await WaitSeconds(.15f);
            SaveViewportCapture(ShotPath.PathJoin($"target_comparison_worse_{resolution.X}x{resolution.Y}.png"));
            progress.BuildFor("fenwick").OffHand = offHandBefore;
            screen.Save();
            ui.GetNode<Button>("%NextHero").EmitSignal(Button.SignalName.Pressed);
            Check("next hero keeps equipment task", ui.GetNode<Label>("%DetailTitle").Text == "Tharr"
                && ui.GetNode<Button>("%TabEquipment").ButtonPressed);
            Check("hero stepping keeps keyboard focus on arrow", ui.GetNode<Button>("%NextHero").HasFocus());
            ui.GetNode<Button>("%PreviousHero").EmitSignal(Button.SignalName.Pressed);
            foreach (string tab in new[] { "Feats", "Stats", "Spellbook" })
            {
                ui.GetNode<Button>($"%Tab{tab}").EmitSignal(Button.SignalName.Pressed);
                await WaitSeconds(.25f);
                Check($"{tab} tab selected at {resolution}", ui.GetNode<Button>($"%Tab{tab}").ButtonPressed);
                if (tab == "Feats")
                    Check("feats opens actionable slot details", ui.Right.GetChildren().OfType<Button>().Any(b => b.Text == "Choose feat")
                        && ui.Left.GetChildren().OfType<AssemblyChoice>().Any(row => row.ButtonPressed && row.Title == "Unassigned"));
                SaveViewportCapture(ShotPath.PathJoin($"target_{tab.ToLowerInvariant()}_{resolution.X}x{resolution.Y}.png"));
            }
            screen.ShowEquipment("elara", FreeplayEquipmentSlot.Weapon);
            await WaitSeconds(.25f);
            var browseViewport = ui.GetNode<ScrollContainer>("%DetailLeftScroll").GetGlobalRect();
            Check($"equipment browse shows at least five complete options at {resolution}", ui.Left.GetChildren().OfType<AssemblyChoice>()
                .Count(row => browseViewport.Encloses(row.GetGlobalRect())) >= 5);
            SaveViewportCapture(ShotPath.PathJoin($"target_equipment_list_{resolution.X}x{resolution.Y}.png"));
            screen.ShowCharacter("player");
            Check("martial character cannot open spellbook", ui.GetNode<Button>("%TabSpellbook").Disabled);
            screen.ShowEquipment("player", FreeplayEquipmentSlot.Armor, preview: "leather-armor");
            var beforeArmor = progress.PreviewBuild("player").Armor;
            ui.GetNode<Button>("%Back").EmitSignal(Button.SignalName.Pressed);
            Check("back discards equipment preview", !ui.IsDetail && progress.PreviewBuild("player").Armor == beforeArmor);
        }
        screen.ShowCamp();
    }
}
