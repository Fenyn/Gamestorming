using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckSpellSlotInteraction(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        screen.Save();
        screen.ShowSpellbook("fenwick", 1);
        await WaitSeconds(.2f);
        var build = screen.Session.Progress.BuildFor("fenwick");
        var before = build.Spells.ToArray();
        string save = SpellSave();
        var slots = SpellSlots(ui);
        await ClickControl(slots[1]);
        Check("default preview and slot inspection do not assign or save", before.SequenceEqual(build.Spells) && save == SpellSave());
        Check("slot inspection keeps keyboard focus", slots[1].HasFocus());
        var hero = PresetCharacters.BuildFreeplay(build, 3);
        var source = SpellRows(ui).First(row => FreeplaySpellbook.CanAssign(hero, 1, 1, row.SpellId));
        ui.GetNode<ScrollContainer>("%DetailLeftScroll").EnsureControlVisible(source); await WaitSeconds(.1f);
        var rowNodes = SpellRows(ui).Select(n => n.GetInstanceId()).ToArray();
        var rowBounds = SpellRows(ui).Select(n => n.GetGlobalRect()).ToArray();
        int paletteOffset = ui.GetNode<ScrollContainer>("%DetailLeftScroll").ScrollVertical;
        var slotNodes = slots.Select(n => n.GetInstanceId()).ToArray();
        var titles = slots.Select(n => n.Title).ToArray();
        string id = source.SpellId;
        await StartSpellDrag(source);
        Check("palette starts a native Godot drag", GetViewport().GuiIsDragging());
        await MovePointer(slots[1].GetGlobalRect().GetCenter(), MouseButtonMask.Left);
        Check("legal native hover marks its target", slots[1].IsDropHovered && slots[1].IsDropTarget);
        var preview = Descendants<SpellbookPreview>(ui.Middle).Single();
        Check("drag preview identifies its hovered destination and current occupant", preview.Context.Text.Contains("02")
            && preview.Context.Text.Contains(slots[1].Title) && preview.Assign.Disabled);
        await Capture("spell_slots_valid_hover.png");
        await ReleasePointer(slots[1].GetGlobalRect().GetCenter());
        build = screen.Session.Progress.BuildFor("fenwick");
        Check("native Godot drop updates and saves its destination", build.Spells.Any(p => p.Rank == 1 && p.Slot == 1 && p.SpellId == id)
            && store.Load().BuildFor("fenwick").Spells.SequenceEqual(build.Spells));
        Check("native drop keeps all list and slot nodes mounted", rowNodes.SequenceEqual(SpellRows(ui).Select(n => n.GetInstanceId()))
            && slotNodes.SequenceEqual(SpellSlots(ui).Select(n => n.GetInstanceId())));
        Check("assignment label changes preserve row geometry and palette scroll", rowBounds.SequenceEqual(SpellRows(ui).Select(n => n.GetGlobalRect()))
            && paletteOffset == ui.GetNode<ScrollContainer>("%DetailLeftScroll").ScrollVertical);
        Check("native drop changes only the destination title", slots[1].AssignedId == id && slots.Where((_, i) => i != 1).All(s => s.Title == titles[s.SlotIndex]));
        Check("native drag completion clears every target and hover", !GetViewport().GuiIsDragging() && slots.All(s => !s.IsDropHovered && !s.IsDropTarget));
        Check("source retains keyboard focus after drop", source.HasFocus());
        CheckSpellIcons(ui);
        Check("preview icon uses the same spell artwork", Descendants<TextureRect>(ui.Middle).Single().Texture ==
            source.GetNode<TextureRect>("%SpellIcon").Texture);
        var icons = screen.SpellIcons!;
        var supported = FreeplayRoster.All.Select(entry => PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = entry.Id }, 10))
            .SelectMany(caster => Enumerable.Range(0, 6).SelectMany(rank => FreeplaySpellbook.Pool(caster, rank)))
            .DistinctBy(spell => spell.SpellId).ToArray();
        var missingIcons = supported.Where(spell => !icons.Icons.ContainsKey(spell.SpellId)
            || icons.ForSpell(spell.SpellId) == icons.Fallback).Select(spell => spell.SpellId).OrderBy(id => id).ToArray();
        Check($"all supported spells have explicit authored icons{(missingIcons.Length > 0 ? $" (missing: {string.Join(", ", missingIcons)})" : "")}",
            supported.Length > 0 && missingIcons.Length == 0);
        Check("heightened spell icons resolve to base artwork", supported.All(spell =>
            icons.ForSpell(spell.SpellId + "-rank-5") == icons.ForSpell(spell.SpellId)));
        await Capture("spell_slots_updated.png");

        before = build.Spells.ToArray(); save = SpellSave();
        ForceSpellPayload(source, source.ContextToken, source.SpellId);
        await MovePointer(slots[1].GetGlobalRect().GetCenter(), MouseButtonMask.Left);
        Check("same assignment is an invalid drop target", !slots[1].IsDropHovered);
        await Capture("spell_slots_invalid_hover.png");
        await ReleasePointer(slots[1].GetGlobalRect().GetCenter());
        Check("invalid drop preserves the build and save", before.SequenceEqual(build.Spells) && save == SpellSave());
        await StartSpellDrag(SpellRows(ui).First(r => r.CanDrag));
        await ReleasePointer(new Vector2(8, 8));
        Check("drop outside slots cancels without mutation or save", before.SequenceEqual(build.Spells) && save == SpellSave()
            && !GetViewport().GuiIsDragging() && slots.All(s => !s.IsDropHovered && !s.IsDropTarget));

        // A drag that began before navigation must never apply to the new view.
        string oldContext = source.ContextToken;
        screen.ShowSpellbook("fenwick", 0); await WaitSeconds(.1f);
        var currentSource = SpellRows(ui).First();
        await DispatchPayload(currentSource, oldContext, id, SpellSlots(ui)[0]);
        Check("rank change rejects the old native payload", before.SequenceEqual(build.Spells) && save == SpellSave());
        screen.ShowSpellbook("flick", 1); await WaitSeconds(.1f);
        var sorcererBefore = screen.Session.Progress.BuildFor("flick").Spells.ToArray();
        await DispatchPayload(SpellRows(ui).First(), oldContext, id, SpellSlots(ui)[0]);
        Check("hero change rejects the old native payload", sorcererBefore.SequenceEqual(screen.Session.Progress.BuildFor("flick").Spells) && save == SpellSave());
        await CheckDuplicateDrop(screen, ui, "flick", 1);
        await CheckDuplicateDrop(screen, ui, "fenwick", 0);

        screen.ShowSpellbook("fenwick", 1); await WaitSeconds(.1f);
        before = build.Spells.ToArray(); save = SpellSave();
        var focus = Descendants<SpellbookPaletteRow>(ui.GetNode<Control>("%SpellbookResources")).First();
        await WaitSeconds(.1f);
        await ClickControl(focus);
        Check("focus spells have inspect-only details", !Descendants<Button>(ui.Middle).Any(b => b.IsVisibleInTree()));
        await ClickControl(SpellSlots(ui)[0]);
        Check("focus inspection cannot arm slot assignment", before.SequenceEqual(build.Spells) && save == SpellSave());
        hero = PresetCharacters.BuildFreeplay(build, 3);
        source = SpellRows(ui).First(row => FreeplaySpellbook.CanAssign(hero, 1, 0, row.SpellId));
        ui.GetNode<ScrollContainer>("%DetailLeftScroll").EnsureControlVisible(source);
        await WaitSeconds(.1f);
        await ClickControl(source);
        await ClickControl(SpellSlots(ui)[0]);
        build = screen.Session.Progress.BuildFor("fenwick");
        Check("explicit palette pick supports click-to-slot assignment", build.Spells.Any(p => p.Rank == 1 && p.Slot == 0 && p.SpellId == source.SpellId)
            && store.Load().BuildFor("fenwick").Spells.SequenceEqual(build.Spells));
        hero = PresetCharacters.BuildFreeplay(build, 3);
        source = SpellRows(ui).First(row => FreeplaySpellbook.CanAssign(hero, 1, 0, row.SpellId));
        source.GrabFocus(); await AcceptFocused();
        var assign = Descendants<Button>(ui.Middle).First(b => !b.Disabled && b.IsVisibleInTree());
        assign.GrabFocus(); await AcceptFocused();
        build = screen.Session.Progress.BuildFor("fenwick");
        Check("keyboard selection and explicit Assign save the chosen spell", build.Spells.Any(p => p.Rank == 1 && p.Slot == 0 && p.SpellId == source.SpellId)
            && store.Load().BuildFor("fenwick").Spells.SequenceEqual(build.Spells));

        await CheckSpellBarLayout(screen, ui, store);
    }

    private async Task CheckDuplicateDrop(FreeplayDirector screen, SquadAssembly ui, string heroId, int rank)
    {
        screen.ShowSpellbook(heroId, rank); await WaitSeconds(.1f);
        var slots = SpellSlots(ui);
        var source = SpellRows(ui).First(row => row.SpellId == slots[1].AssignedId);
        var before = screen.Session.Progress.BuildFor(heroId).Spells.ToArray(); string save = SpellSave();
        ForceSpellPayload(source, source.ContextToken, source.SpellId);
        await MovePointer(slots[0].GetGlobalRect().GetCenter(), MouseButtonMask.Left);
        Check($"{heroId} rank {rank} duplicate is rejected by Godot target", !slots[0].IsDropHovered);
        await ReleasePointer(slots[0].GetGlobalRect().GetCenter());
        Check($"{heroId} rank {rank} duplicate drop changes no save", before.SequenceEqual(screen.Session.Progress.BuildFor(heroId).Spells) && save == SpellSave());
    }

    private string SpellSave() => File.ReadAllText(ProjectSettings.GlobalizePath(SavePath));
    private static SpellbookSlot[] SpellSlots(SquadAssembly ui) => ui.SlotBar.Slots.GetChildren().OfType<SpellbookSlot>().Where(slot => !slot.Disabled).ToArray();
    private static SpellbookPaletteRow[] SpellRows(SquadAssembly ui) => Descendants<SpellbookPaletteRow>(ui.Left).ToArray();
    private void CheckSpellIcons(SquadAssembly ui)
    {
        var rows = SpellRows(ui); var slots = SpellSlots(ui);
        Check("every spell source and slot displays an icon", rows.All(r => r.GetNode<TextureRect>("%SpellIcon").Texture != null)
            && slots.All(s => s.GetNode<TextureRect>("%SpellIcon").Texture != null));
        Check("assigned spell icon matches its palette source", slots.All(s => s.GetNode<TextureRect>("%SpellIcon").Texture ==
            rows.First(r => r.SpellId == s.AssignedId).GetNode<TextureRect>("%SpellIcon").Texture));
    }
    private async Task MovePointer(Vector2 point, MouseButtonMask mask = 0)
    {
        GetViewport().PushInput(new InputEventMouseMotion { Position = point, GlobalPosition = point, ButtonMask = mask }, true);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
    private async Task ReleasePointer(Vector2 point)
    {
        GetViewport().PushInput(new InputEventMouseButton { Position = point, GlobalPosition = point, ButtonIndex = MouseButton.Left, Pressed = false }, true);
        await WaitSeconds(.08f);
    }
    private async Task ClickControl(Control control)
    {
        Vector2 point = control.GetGlobalRect().GetCenter(); await MovePointer(point);
        GetViewport().PushInput(new InputEventMouseButton { Position = point, GlobalPosition = point, ButtonIndex = MouseButton.Left, Pressed = true }, true);
        await ReleasePointer(point);
    }
    private async Task StartSpellDrag(SpellbookPaletteRow source)
    {
        Vector2 point = source.GetGlobalRect().GetCenter(); await MovePointer(point);
        GetViewport().PushInput(new InputEventMouseButton { Position = point, GlobalPosition = point, ButtonIndex = MouseButton.Left, Pressed = true }, true);
        GetViewport().PushInput(new InputEventMouseMotion { Position = point + new Vector2(24, 0), GlobalPosition = point + new Vector2(24, 0),
            Relative = new Vector2(24, 0), ButtonMask = MouseButtonMask.Left }, true);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
    private async Task DispatchPayload(SpellbookPaletteRow source, string context, string id, SpellbookSlot target)
    {
        ForceSpellPayload(source, context, id);
        await MovePointer(target.GetGlobalRect().GetCenter(), MouseButtonMask.Left);
        await ReleasePointer(target.GetGlobalRect().GetCenter());
    }
    private static void ForceSpellPayload(SpellbookPaletteRow source, string context, string id) =>
        source.ForceDrag(new Godot.Collections.Dictionary { ["spellbook"] = context, ["spell"] = id }, new Label { Text = source.Title });
    private async Task AcceptFocused()
    {
        GetViewport().PushInput(new InputEventAction { Action = "ui_accept", Pressed = true }, true);
        GetViewport().PushInput(new InputEventAction { Action = "ui_accept", Pressed = false }, true);
        await WaitSeconds(.08f);
    }
}
