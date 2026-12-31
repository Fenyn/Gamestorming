using Godot;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>The large map of the homestead. It shows the maps the party has been on and what stands on them now.</summary>
public partial class HomesteadMapScreen : MapScreen
{
    [Export(PropertyHint.File, "*.json")] public string MarksFile { get; set; } = "";
    [Export] public HomesteadMap[] Maps { get; set; } = System.Array.Empty<HomesteadMap>();
    [Export] public HomesteadMap FarmMap { get; set; } = null!;
    [Export] public HomesteadLandmark[] Landmarks { get; set; } = System.Array.Empty<HomesteadLandmark>();
    [Export] public BuildingSites Sites { get; set; } = null!;

    /// <summary>The trees over the north path, and the map they lie on.</summary>
    [Export] public Hardwoods Woods { get; set; } = null!;
    [Export] public HomesteadMap WoodsMap { get; set; } = null!;

    private HomesteadMapView _view = null!;
    private MapMarks _marks = null!;

    public override void _Ready()
    {
        base._Ready();
        _view = GetNode<HomesteadMapView>("%View");
        _marks = MapMarks.Parse(FileAccess.GetFileAsString(MarksFile));
    }

    public void Open(FieldSegment field, HomesteadState state)
    {
        if (IsOpen || field.Party.Walker is not { } walker) return;
        if (state.HomeName is { } name) GetNode<Label>("%Title").Text = name;
        _view.Middle = Seen(field, state).GetCenter();
        var sheet = new HomesteadSheet(_view.Area, field, state, Maps, Sites, Landmarks, Woods.Places, WoodsMap, FarmMap, _marks);
        _view.Show(sheet, _marks, field, walker);
        Reveal();
    }

    /// <summary>The bounds of the maps the party has been on.</summary>
    private Rect2I Seen(FieldSegment field, HomesteadState state)
    {
        Rect2I? seen = null;
        foreach (var map in Maps)
        {
            if (!state.World.Explored.ContainsKey(map.Screen)) continue;
            var plan = field.World.PlanOf(map.Screen);
            var (at, layout) = (plan.Offsets[map.Screen], plan.Screens[map.Screen].Layout);
            var bounds = new Rect2I(at.x, at.y, layout.Width, layout.Height);
            seen = seen?.Merge(bounds) ?? bounds;
        }
        return seen ?? default;
    }
}
