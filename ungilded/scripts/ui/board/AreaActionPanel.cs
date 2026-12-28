using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>The action the tags belong to: its name, the roll it calls for, its damage and type.</summary>
public partial class AreaActionPanel : PanelContainer
{
    [Export] public Label Action { get; set; } = null!;
    [Export] public Label Roll { get; set; } = null!;
    [Export] public Label Outcome { get; set; } = null!;
    [Export] public Label Type { get; set; } = null!;

    public void Render(Forecast forecast)
    {
        Action.Text = forecast.Action;
        Roll.Text = ForecastSummary.RollLine(forecast);
        Outcome.Text = ForecastSummary.Outcome(forecast);
        Type.Text = forecast.Result?.Type ?? "";
    }
}
