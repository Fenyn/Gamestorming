using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckDetailLayout(FreeplayDirector screen, SquadAssembly ui, Vector2I resolution)
    {
        foreach (string view in new[] { "loadout", "weapon", "armor", "shield", "unarmored", "free_hand", "roster", "spellbook", "instinct", "doctrine" })
        {
            if (view == "loadout") screen.ShowCharacter("fenwick");
            else if (view == "weapon") screen.ShowEquipment("player", FreeplayEquipmentSlot.Weapon);
            else if (view == "armor") screen.ShowEquipment("player", FreeplayEquipmentSlot.Armor, preview: "leather-armor");
            else if (view == "shield") screen.ShowEquipment("player", FreeplayEquipmentSlot.OffHand, preview: "shield");
            else if (view == "unarmored") screen.ShowEquipment("player", FreeplayEquipmentSlot.Armor, preview: "");
            else if (view == "free_hand") screen.ShowEquipment("player", FreeplayEquipmentSlot.OffHand, preview: "");
            else if (view == "roster") screen.ShowRoster();
            else if (view == "instinct") screen.ShowInstinct("arkus");
            else if (view == "doctrine") { screen.ShowDoctrine("tharr"); SelectChoice(ui.Left, "Cloistered Cleric"); }
            else screen.ShowSpellbook("fenwick", 1);
            await WaitSeconds(.25f);
            var viewport = GetViewport().GetVisibleRect();
            var panels = new[] { "%DetailLeft", "%DetailMiddle", "%DetailRight" }
                .Select(name => ui.GetNode<Control>(name)).Where(c => c.Visible).Select(c => c.GetGlobalRect()).ToArray();
            Check($"{view} panels fit at {resolution}", panels.All(viewport.Encloses));
            Check($"{view} panels stay separate at {resolution}", panels.SelectMany((a, i) => panels.Skip(i + 1).Select(b => (a, b))).All(p => !p.a.Intersects(p.b)));
            var back = ui.GetNode<Button>("%Back").GetGlobalRect();
            Check($"{view} navigation stays below panels at {resolution}", viewport.Encloses(back) && panels.All(p => p.End.Y <= back.Position.Y));
            if (view == "spellbook") CheckSpellBarBounds(ui, resolution);
            else Check($"{view} restores layout without spell controls at {resolution}", !ui.SlotBar.Visible
                && !ui.GetNode<Control>("%SpellbookRanks").Visible);
            Check($"{view} row labels fit their buttons at {resolution}", ChoiceRows(ui).Where(r => r.IsVisibleInTree()).All(r =>
                new[] { "%ChoiceName", "%ChoiceContext", "%ChoiceState" }.Select(name => r.GetNode<Label>(name))
                    .Where(label => label.Visible).All(label => r.GetGlobalRect().Grow(1).Encloses(label.GetGlobalRect()))));
            Check($"{view} detail text stays within its column at {resolution}", new[] { ui.Left, ui.Middle, ui.Right }
                .Where(column => column.IsVisibleInTree()).All(column => Descendants<Label>(column)
                    .Where(label => label.IsVisibleInTree()).All(label => label.GlobalPosition.X >= column.GlobalPosition.X - 1
                        && label.GetGlobalRect().End.X <= column.GetGlobalRect().End.X + 1)));
            SaveViewportCapture(ShotPath.PathJoin($"squad_{view}_{resolution.X}x{resolution.Y}.png"));
        }
        screen.ShowSpellbook("fenwick", 1, 1);
        Check($"spell rank is selected at {resolution}", SpellRankTabs(ui).Single(b => b.ButtonPressed).Text == "1");
        ui.GetNode<Button>("%Back").EmitSignal(Button.SignalName.Pressed);
        Check($"spellbook back returns to its caster at {resolution}", ui.GetNode<Label>("%DetailTitle").Text == "Fenwick"
            && ui.GetNode<Button>("%TabEquipment").ButtonPressed);
    }
    private static IEnumerable<AssemblyChoice> ChoiceRows(Node parent)
    {
        foreach (var child in parent.GetChildren())
        {
            if (child is AssemblyChoice row) yield return row;
            foreach (var nested in ChoiceRows(child)) yield return nested;
        }
    }
}
