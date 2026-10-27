using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckTreatWoundsSelection(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        var progress = screen.Session.Progress; var previousRun = progress.Run; var previousSize = GetWindow().Size;
        try
        {
            var healer = new FreeplayBuild { HeroId = "tharr", Picks = [new(1, FreeplayOptions.Class, "healing-hands"), new(6, FreeplayOptions.Class, "magic-hands")] };
            progress.Run = new FreeplayRun { Level = 6, Party = [progress.BuildFor("player").Copy(), progress.BuildFor("elara").Copy(),
                progress.BuildFor("fenwick").Copy(), healer] };
            screen.Session.Rebuild(); var patient = screen.Session.Heroes.Single(hero => hero.Id == "player"); patient.Health.SetCurrentHP(1);
            screen.ShowTreatWounds("tharr"); SelectChoice(ui.Left, patient.Name);
            Check("Treatment selection shows its ten-minute activity and Magic Hands healing", Descendants<Label>(ui.Right).Any(label => label.Text == "2d10+6")
                && Descendants<Label>(ui.Right).Any(label => label.Text == "10 min"));
            Press(ui.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Magic Hands: On"));
            Check("The optional Magic Hands toggle updates the native preview", Descendants<Label>(ui.Right).Any(label => label.Text == "2d8"));
            if (!Headless)
                foreach (var resolution in DetailResolutions)
                {
                    GetWindow().Size = resolution; await WaitSeconds(.2f);
                    screen.ShowTreatWounds("tharr"); SelectChoice(ui.Left, patient.Name); await WaitSeconds(.2f);
                    var viewport = GetViewport().GetVisibleRect();
                    Check($"Treatment panels fit at {resolution}", new[] { "%DetailLeft", "%DetailRight" }
                        .Select(path => ui.GetNode<Control>(path).GetGlobalRect()).All(viewport.Encloses));
                    Check($"Treatment labels fit their column at {resolution}", Descendants<Label>(ui.Right).Where(label => label.IsVisibleInTree())
                        .All(label => label.GetGlobalRect().End.X <= ui.Right.GetGlobalRect().End.X + 1));
                    SaveViewportCapture(ShotPath.PathJoin($"cleric_treatment_{resolution.X}x{resolution.Y}.png"));
                }
            screen.ShowTreatWounds("tharr"); SelectChoice(ui.Left, patient.Name);
            screen.Session.Exploration.Random.EnqueueD20(5); screen.Session.Exploration.Random.EnqueueDie(3, 3);
            Press(ui.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Treat · 10 min"));
            Check("The treatment control heals, advances the clock, and saves its result", screen.Session.Run.PreparationMinutes == 10
                && patient.Health.CurrentHP == 13 && store.Load().Run?.Resources["player"].Hp == 13);
        }
        finally
        {
            progress.Run = previousRun; GetWindow().Size = previousSize;
            if (previousRun == null) screen.Session.Heroes.Clear(); else screen.Session.Rebuild();
            store.Write(progress); screen.ShowCamp();
        }
    }
}
