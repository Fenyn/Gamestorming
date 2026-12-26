using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CaptureOptionStateBaseline(FreeplayDirector screen, SquadAssembly ui)
    {
        GetWindow().Size = DetailResolutions[0];
        var progress = screen.Session.Progress;
        progress.Points = 0;
        screen.ShowRoster();
        var locked = FreeplayRoster.All.First(hero => !progress.Heroes.Contains(hero.Id));
        Press(ui.Left.GetChildren().OfType<Button>().First(row => Descendants<Label>(row).Any(label => label.Text == locked.Name)));
        await OptionCapture("roster_locked_unaffordable");
        screen.ShowUnlocks();
        Press(ui.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Free archetypes"));
        Press(ui.Middle.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Inspiring Marshal Stance"));
        await OptionCapture("archetype_wild_boss");
        Press(ui.Middle.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Medic Dedication"));
        await OptionCapture("archetype_medic_unaffordable");
        screen.ShowBlueprints(); await OptionCapture("blueprints");
        screen.ShowEquipment("player", FreeplayEquipmentSlot.Weapon); await OptionCapture("equipment_weapons");
        screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.Armor); await OptionCapture("equipment_armor");
        screen.Embark();
        Check("the dungeon opens", await screen.FieldOpen());
        var run = screen.Session.Run;
        run.Gold = 0;
        run.Current = new(8701, FreeplayNodeKind.Merchant, 1, "forest", "");
        run.CurrentResolved = true;
        screen.ShowRun(); await OptionCapture("shop_unaffordable");
        Check("baseline option views captured", true);
    }

    private async Task OptionCapture(string name)
    {
        await WaitSeconds(.3f);
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        SaveViewportCapture(ShotPath.PathJoin($"option_states_{name}_{GetWindow().Size.X}x{GetWindow().Size.Y}.png"));
    }
}
