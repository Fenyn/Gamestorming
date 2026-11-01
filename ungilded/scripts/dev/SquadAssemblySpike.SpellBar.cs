using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckSpellBarLayout(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        var build = screen.Session.Progress.BuildFor("fenwick");
        foreach (var resolution in DetailResolutions)
        {
            GetWindow().Size = resolution; await WaitSeconds(.15f);
            screen.ShowSpellbook("fenwick", 0); await WaitSeconds(.2f);
            build = screen.Session.Progress.BuildFor("fenwick");
            var slots = SpellSlots(ui);
            int preparedCount = FreeplaySpellbook.Assigned(PresetCharacters.BuildFreeplay(build,
                screen.Session.Progress.StartingLevel), 0).Count;
            var scroll = ui.SlotBar.Scroll;
            var bar = ui.SlotBar.GetGlobalRect();
            var header = ui.SlotBar.GetNode<Label>("%SlotBarTitle").GetGlobalRect();
            var last = slots.Last();
            Check($"prepared cantrips share one horizontal row at {resolution}", preparedCount > 1 && slots.Length == preparedCount
                && slots.All(s => Mathf.IsEqualApprox(s.GlobalPosition.Y, slots[0].GlobalPosition.Y))
                && slots.Zip(slots.Skip(1)).All(pair => pair.First.GetGlobalRect().End.X <= pair.Second.GlobalPosition.X));
            CheckSpellBarBounds(ui, resolution);
            var before = build.Spells.ToArray(); string save = SpellSave();
            last.GrabFocus(); await WaitSeconds(.15f); await AcceptFocused();
            Check($"keyboard reaches and inspects the last cantrip at {resolution}", scroll.GetGlobalRect().Grow(1).Encloses(last.GetGlobalRect())
                && last.HasFocus() && last.ButtonPressed && before.SequenceEqual(build.Spells) && save == SpellSave());
            Check($"horizontal scroll keeps its heading stationary at {resolution}", header == ui.SlotBar.GetNode<Label>("%SlotBarTitle").GetGlobalRect()
                && bar == ui.SlotBar.GetGlobalRect());
            Check($"spell palette and long slot names fit their cards at {resolution}", SpellRows(ui).Cast<Control>().Concat(slots).All(cell =>
                Descendants<Label>(cell).Where(label => label.Visible).All(label => cell.GetGlobalRect().Grow(1).Encloses(label.GetGlobalRect()))));
            await Capture($"spell_slots_cantrip_focus_{resolution.X}x{resolution.Y}.png");
            if (resolution == DetailResolutions[0])
            {
                // The default preparations fit the logical 1920px viewport at every window size.
                // Constrain only this fixture's bar to exercise overflow with valid assignment indices.
                float anchorRight = ui.SlotBar.AnchorRight;
                ui.SlotBar.AnchorRight = .72f; scroll.ScrollHorizontal = 0;
                SpellSlots(ui)[0].GrabFocus(); await WaitSeconds(.1f);
                last.GrabFocus(); await WaitSeconds(.15f);
                Check("constrained bar exposes horizontal overflow and follows keyboard focus", scroll.GetHScrollBar().Visible
                    && scroll.ScrollHorizontal > 0 && scroll.GetGlobalRect().Grow(1).Encloses(last.GetGlobalRect()));
                await Capture("spell_slots_overflow_fixture_focus_1280x720.png");
                var hero = PresetCharacters.BuildFreeplay(build, 3);
                var source = SpellRows(ui).First(row => FreeplaySpellbook.CanAssign(hero, 0, last.SlotIndex, row.SpellId));
                var leftScroll = ui.GetNode<ScrollContainer>("%DetailLeftScroll");
                leftScroll.EnsureControlVisible(source); await WaitSeconds(.1f);
                int leftOffset = leftScroll.ScrollVertical, slotOffset = scroll.ScrollHorizontal;
                var rowNodes = SpellRows(ui).Select(n => n.GetInstanceId()).ToArray();
                var slotNodes = slots.Select(n => n.GetInstanceId()).ToArray();
                await StartSpellDrag(source);
                await MovePointer(last.GetGlobalRect().GetCenter(), MouseButtonMask.Left);
                Check("native drag reaches the last horizontally scrolled cantrip", GetViewport().GuiIsDragging() && last.IsDropHovered);
                await Capture("spell_slots_overflow_fixture_valid_hover.png");
                await ReleasePointer(last.GetGlobalRect().GetCenter());
                Check("scrolled cantrip replacement saves its exact slot", last.AssignedId == source.SpellId
                    && store.Load().BuildFor("fenwick").Spells.Any(p => p.Rank == 0 && p.Slot == last.SlotIndex && p.SpellId == source.SpellId));
                Check("scrolled replacement retains both scroll offsets and mounted cards", leftScroll.ScrollVertical == leftOffset && scroll.ScrollHorizontal == slotOffset
                    && rowNodes.SequenceEqual(SpellRows(ui).Select(n => n.GetInstanceId())) && slotNodes.SequenceEqual(SpellSlots(ui).Select(n => n.GetInstanceId())));
                Check("only the replaced slot plays saved feedback", last.GetNode<Control>("%SavedFlash").Modulate.A > 0
                    && slots.Where(s => s != last).All(s => s.GetNode<Control>("%SavedFlash").Modulate.A == 0));
                ui.SlotBar.AnchorRight = anchorRight;
                await WaitSeconds(.1f);
            }
            await Capture($"spell_slots_cantrips_{resolution.X}x{resolution.Y}.png");
            screen.ShowSpellbook("fenwick", 1); await WaitSeconds(.15f);
            Check($"leveled rank has fewer slots and resets overflow at {resolution}", SpellSlots(ui).Length < slots.Length && ui.SlotBar.Scroll.ScrollHorizontal == 0);
            Check($"rank navigation starts both browsing panels at the top at {resolution}", ui.GetNode<ScrollContainer>("%DetailLeftScroll").ScrollVertical == 0
                && ui.Middle.GetParent<ScrollContainer>().ScrollVertical == 0);
            var previewScroll = ui.GetNode<Control>("%DetailMiddle").GetChild<ScrollContainer>(0);
            var assign = Descendants<Button>(ui.Middle).Single();
            Check($"explicit assignment is visible without scrolling at {resolution}", assign.IsVisibleInTree()
                && previewScroll.GetGlobalRect().Grow(1).Encloses(assign.GetGlobalRect()));
            CheckSpellBarBounds(ui, resolution);
            await Capture($"spell_slots_{resolution.X}x{resolution.Y}.png");
            if (resolution == DetailResolutions[0])
            {
                await WaitSeconds(.4f);
                await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                SaveViewportCapture(ShotPath.PathJoin("spell_slots_1280x720_settled.png"), new(1600, 900));
                await ClickControl(ui.GetNode<Button>("%Back"));
                Check("native Back click returns from the 720p spellbook to its caster", ui.GetNode<Label>("%DetailTitle").Text == "Fenwick"
                    && ui.GetNode<Button>("%TabEquipment").ButtonPressed && !ui.SlotBar.Visible);
            }
            screen.ShowCharacter("fenwick"); await WaitSeconds(.1f);
            Check($"leaving spellbook removes its strip at {resolution}", !ui.SlotBar.Visible && SpellSlots(ui).Length == 0);
        }
    }

    private void CheckSpellBarBounds(SquadAssembly ui, Vector2I resolution)
    {
        var viewport = GetViewport().GetVisibleRect();
        var bar = ui.SlotBar.GetGlobalRect();
        var panels = new[] { ui.GetNode<Control>("%DetailLeft"), ui.GetNode<Control>("%DetailMiddle") }.Select(c => c.GetGlobalRect()).ToArray();
        var back = ui.GetNode<Button>("%Back").GetGlobalRect();
        Check($"slot bar stays below browsing and above Back at {resolution}", ui.GetNode<Button>("%Back").IsVisibleInTree()
            && viewport.Encloses(back) && viewport.Encloses(bar) && panels.All(p => p.End.Y < bar.Position.Y)
            && bar.End.Y < back.Position.Y && !ui.GetNode<Control>("%DetailRight").Visible);
        Check($"slot bar owns all active tile content at {resolution}", SpellSlots(ui).All(slot =>
            slot.GlobalPosition.Y >= bar.Position.Y && slot.GetGlobalRect().End.Y <= bar.End.Y));
    }
}
