using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class VictoryLayoutSpike : SpikeBase
{
    [Export] public PackedScene ResultScene { get; set; } = null!;
    [Export] public string ShotPath { get; set; } = "";

    protected override async Task RunSpikeAsync(DataManager data)
    {
        var layer = new CanvasLayer(); AddChild(layer);
        var banner = ResultScene.Instantiate<VictoryBanner>(); layer.AddChild(banner);
        var rich = new CombatResultsView
        {
            Summary = [new("Rounds", "4"), new("Foes defeated", "3") { Max = "3" }],
            Figures = [new("Party XP", "+160"), new("Roster XP", "+100"), new("Unlock points", "+4"), new("Gold", "+45")],
            LevelChanges = [new("Party level", "4") { Before = "3" }, new("Starting level", "2") { Before = "1" }],
            Progress = .375, ProgressLabel = "Next level     120 / 320 XP",
            Unlocks = [new("Blueprint", "Reinforced Stockade Shield"), new("Achievement", "Iron boss"),
                new("Reward", "Quick Shield Block"), new("Reward", "Opportune Backstab")]
        };
        foreach (var resolution in new[] { new Vector2I(1280, 720), new Vector2I(1280, 960), new Vector2I(1920, 1080) })
        {
            GetWindow().Size = resolution;
            banner.ShowResult("Victory", UiColors.Victory, rich);
            await WaitSeconds(.2f);
            var grid = banner.GetNode<GridContainer>("%Figures");
            var rows = banner.FigureLabels.ToArray();
            Check($"rewards use aligned columns at {resolution}", grid.Columns == 2 && rows.Length == 4
                && Mathf.IsEqualApprox(rows[0].GlobalPosition.X, rows[2].GlobalPosition.X)
                && Mathf.IsEqualApprox(rows[1].GlobalPosition.X, rows[3].GlobalPosition.X)
                && Mathf.IsEqualApprox(rows[0].GetNode<Label>("%Value").GetGlobalRect().End.X,
                    rows[2].GetNode<Label>("%Value").GetGlobalRect().End.X));
            var sections = new[] { "%RewardsSection", "%ProgressSection", "%UnlocksSection" }
                .Select(name => banner.GetNode<Control>(name)).ToArray();
            Check($"result sections are ordered and separate at {resolution}", sections.All(section => section.IsVisibleInTree())
                && sections.Zip(sections.Skip(1)).All(pair => pair.First.GetGlobalRect().End.Y <= pair.Second.GlobalPosition.Y));
            var frame = banner.GetNode<Control>("%Frame").GetGlobalRect().Grow(1);
            var viewport = GetViewport().GetVisibleRect();
            Check($"rich results fit without clipping at {resolution}", viewport.Encloses(frame.Grow(-1))
                && rows.All(row => frame.Encloses(row.GetGlobalRect()))
                && frame.Encloses(banner.GetNode<Control>("%ContinueButton").GetGlobalRect())
                && banner.GetNode<Label>("%Notes").GetVisibleLineCount() == banner.GetNode<Label>("%Notes").GetLineCount());
            var unlocks = banner.GetNode<DetailFieldGroup>("%UnlockFields").GetChildren().OfType<DetailFieldRow>().ToArray();
            Check($"unlock labels and values stay aligned and complete at {resolution}", unlocks.Length == rich.Unlocks.Count
                && unlocks.Select(row => row.GetNode<Label>("%FieldValue").GlobalPosition.X).Distinct().Count() == 1
                && unlocks.All(row => frame.Encloses(row.GetGlobalRect())
                    && frame.Encloses(row.GetNode<Label>("%FieldLabel").GetGlobalRect())
                    && frame.Encloses(row.GetNode<Label>("%FieldValue").GetGlobalRect())
                    && row.GetNode<Label>("%FieldValue").GetVisibleLineCount() == row.GetNode<Label>("%FieldValue").GetLineCount()));
            if (!Headless)
            {
                await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                SaveViewportCapture(ShotPath.PathJoin($"result_structured_boss_{resolution.X}x{resolution.Y}.png"));
            }
            banner.ShowResult("Defeat", UiColors.Defeat, new CombatResultsView { Summary = rich.Summary });
            Check($"empty result sections hide their headings and dividers at {resolution}", sections.All(section => !section.Visible)
                && !banner.GetNode<Control>("%MembersSection").Visible && banner.FigureLabels.Count == 0);
            banner.HideResult();
        }
        banner.QueueFree(); layer.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
}
