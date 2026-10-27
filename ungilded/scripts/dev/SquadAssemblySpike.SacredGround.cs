using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckSacredGroundSelection(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        var progress = screen.Session.Progress; var previousRun = progress.Run; var previousSize = GetWindow().Size;
        try
        {
            var healer = new FreeplayBuild { HeroId = "tharr", Picks = [new(4, FreeplayOptions.Class, "sacred-ground")] };
            progress.Run = new FreeplayRun { Level = 4, Party = [progress.BuildFor("player").Copy(), progress.BuildFor("elara").Copy(),
                progress.BuildFor("fenwick").Copy(), healer] };
            screen.Session.Rebuild(); foreach (var hero in screen.Session.Heroes) hero.Health.SetCurrentHP(1);
            screen.ShowSacredGround("tharr");
            Check("Sacred Ground selection shows its prayer and full-duration recovery", Descendants<Label>(ui.Right).Any(label => label.Text == "1 min")
                && Descendants<Label>(ui.Right).Any(label => label.Text == "10 min") && Descendants<Label>(ui.Right).Any(label => label.Text == "4 HP"));
            if (!Headless)
                foreach (var resolution in DetailResolutions)
                {
                    GetWindow().Size = resolution; await WaitSeconds(.2f); screen.ShowSacredGround("tharr"); await WaitSeconds(.2f);
                    var viewport = GetViewport().GetVisibleRect();
                    Check($"Sacred Ground panels fit at {resolution}", new[] { "%DetailLeft", "%DetailRight" }
                        .Select(path => ui.GetNode<Control>(path).GetGlobalRect()).All(viewport.Encloses));
                    Check($"Sacred Ground labels fit their column at {resolution}", Descendants<Label>(ui.Right).Where(label => label.IsVisibleInTree())
                        .All(label => label.GetGlobalRect().End.X <= ui.Right.GetGlobalRect().End.X + 1));
                    SaveViewportCapture(ShotPath.PathJoin($"cleric_sacred_ground_{resolution.X}x{resolution.Y}.png"));
                }
            screen.ShowSacredGround("tharr");
            Press(ui.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Pray and remain · 11 min"));
            Check("The Sacred Ground control heals the party, advances eleven minutes, and saves", screen.Session.Run.PreparationMinutes == 11
                && screen.Session.Heroes.All(hero => hero.Health.CurrentHP == 5) && store.Load().Run?.Resources["player"].Hp == 5);
        }
        finally
        {
            progress.Run = previousRun; GetWindow().Size = previousSize;
            if (previousRun == null) screen.Session.Heroes.Clear(); else screen.Session.Rebuild();
            store.Write(progress); screen.ShowCamp();
        }
    }
}
