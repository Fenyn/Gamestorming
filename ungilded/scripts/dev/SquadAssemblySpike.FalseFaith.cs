using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Utilities;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckFalseFaithSelection(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        var progress = screen.Session.Progress; var oldRun = progress.Run; var oldSize = GetWindow().Size;
        try
        {
            progress.Run = new FreeplayRun { Level = 2, Party = [new() { HeroId = "tharr", Deity = "droskar", Weapon = "light-hammer",
                Picks = [new(2, FreeplayOptions.Class, "false-faith")] }],
                Current = new(1, FreeplayNodeKind.Camp, 0, "forest", ""), CurrentResolved = true };
            screen.Session.Rebuild(); screen.ShowFalseFaith("tharr");
            Check("False Faith shows its one-hour prayer and both alternate faith choices", Descendants<Label>(ui.Right).Any(label => label.Text == "1 h")
                && Descendants<Button>(ui.Left).Count(button => Caption(button).Contains("Aveline") || Caption(button).Contains("Thessora")) >= 2);
            if (!Headless)
                foreach (var size in DetailResolutions)
                {
                    GetWindow().Size = size; await WaitSeconds(.2f); screen.ShowFalseFaith("tharr"); await WaitSeconds(.2f);
                    var viewport = GetViewport().GetVisibleRect();
                    Check($"False Faith panels fit at {size}", new[] { "%DetailLeft", "%DetailRight" }.Select(path => ui.GetNode<Control>(path).GetGlobalRect()).All(viewport.Encloses));
                    Check($"False Faith labels fit at {size}", Descendants<Label>(ui.Right).Where(label => label.IsVisibleInTree())
                        .All(label => label.GetGlobalRect().End.X <= ui.Right.GetGlobalRect().End.X + 1));
                    SaveViewportCapture(ShotPath.PathJoin($"cleric_false_faith_{size.X}x{size.Y}.png"));
                }
            screen.ShowFalseFaith("tharr");
            Press(ui.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Pray · 1 h"));
            Check("False Faith's camp control spends one hour and saves the permitted alternate symbol", screen.Session.Run.Hours == 1
                && FalseFaithRules.ActiveDeityId(screen.Session.Heroes.Single()) != null && store.Load().Run?.Hours == 1);
        }
        finally
        {
            progress.Run = oldRun; GetWindow().Size = oldSize;
            if (oldRun == null) screen.Session.Heroes.Clear(); else screen.Session.Rebuild();
            store.Write(progress); screen.ShowCamp();
        }
    }
}
