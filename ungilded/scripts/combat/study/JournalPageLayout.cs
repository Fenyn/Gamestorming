using System.Linq;
using Godot;
using PF2e.Data;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>One laid out journal page: the name, the count, a slot for each fact and an empty window for the creature. The ghost
/// page and the paper page are the same layout in their own inks.</summary>
public partial class JournalPageLayout : PanelContainer
{
    [ExportGroup("Scene")]
    [Export] public GhostPageSheet Sheet { get; set; } = null!;
    [Export] public MarginContainer Margins { get; set; } = null!;
    [Export] public Label CreatureName { get; set; } = null!;
    [Export] public Label Level { get; set; } = null!;
    [Export] public Label Count { get; set; } = null!;
    [Export] public Control Window { get; set; } = null!;
    [Export] public InkDrawing Drawing { get; set; } = null!;
    [Export] public WaxSeal Seal { get; set; } = null!;
    [Export] public Godot.Collections.Array<GhostPageFact> Facts { get; set; } = new();
    /// <summary>The least width of the window, and the seal's distance from the lower right corner.</summary>
    [Export] public float WindowLeast { get; set; } = 220f;
    [Export] public Vector2 SealInset { get; set; } = new(52f, 50f);

    [ExportGroup("Inks")]
    [Export] public Color NameInk { get; set; } = new(0.91f, 0.925f, 0.914f);
    [Export] public Color CountInk { get; set; } = new(0.66f, 0.8f, 0.86f);
    [Export] public Color LabelInk { get; set; } = new(0.639f, 0.69f, 0.714f);
    [Export] public Color ValueInk { get; set; } = new(0.745f, 0.86f, 0.91f);
    /// <summary>The ink of a weakness, or clear for the colour of its damage.</summary>
    [Export] public Color WeaknessInk { get; set; } = Colors.Transparent;

    public int Known { get; private set; }
    public bool Full => Known == Facts.Count;

    public override void _Ready()
    {
        CreatureName.AddThemeColorOverride("font_color", NameInk);
        Level.AddThemeColorOverride("font_color", CountInk);
        Count.AddThemeColorOverride("font_color", CountInk);
        foreach (var slot in Facts) slot.Ink(LabelInk, ValueInk, WeaknessInk);
        Seal.Visible = false;
    }

    public void Open(StudySubject subject)
    {
        foreach (var slot in Facts) slot.Fill(subject.Known.FirstOrDefault(fact => fact.Field == slot.Field));
        CreatureName.Text = subject.Name;
        Known = Facts.Count(slot => slot.Known);
        _level = subject.Level;
        ShowLevel(Full);
        Seal.Visible = false;
        Drawing.Clear();
        Tally(Full);
    }

    private const string Done = "Complete";
    private int _level;

    public void ShowLevel(bool known) => Level.Text = known ? $"Lv {_level}" : "Lv - - -";

    /// <summary>Set the page's size. A name too long for the room beside the level and the count is cut.</summary>
    public void Arrange(Vector2 size)
    {
        var head = CreatureName.GetParent<Control>();
        float room = size.X - Margins.GetThemeConstant("margin_left") - Margins.GetThemeConstant("margin_right")
            - Level.GetMinimumSize().X - Mathf.Max(Wide(Count, Done), Count.GetMinimumSize().X) - head.GetThemeConstant("separation") * (head.GetChildCount() - 1);
        CreatureName.CustomMinimumSize = new Vector2(Mathf.Min(Wide(CreatureName, CreatureName.Text), Mathf.Max(0f, room)), 0f);
        Size = size;
    }

    private static float Wide(Label label, string text)
        => Mathf.Ceil(label.GetThemeFont("font").GetStringSize(text, HorizontalAlignment.Left, -1, label.GetThemeFontSize("font_size")).X) + 2f;

    /// <param name="done">Say that the page is complete in place of the count.</param>
    public void Tally(bool done) => Count.Text = done ? Done : $"{Known} of {Facts.Count}";

    public GhostPageFact? Slot(CreatureKnowledgeField field) => Facts.FirstOrDefault(slot => slot.Field == field);

    public void Write(StudyFact fact, Color? ink, float written, float flash)
    {
        if (Slot(fact.Field) is not { } slot) return;
        if (!slot.Known) Known++;
        slot.Write(fact, ink ?? ValueInk, written, flash);
        Tally(false);
    }

    /// <summary>The seal coming down, at 1 when it rests.</summary>
    public void Press(float scale)
    {
        Seal.Visible = true;
        Seal.PivotOffset = Seal.Size * 0.5f;
        Seal.Position = (Size - SealInset - Seal.Size * 0.5f).Round();
        Seal.Scale = Vector2.One * scale;
    }

    /// <summary>The page's least size with an empty window, and the height of its middle part.</summary>
    public (Vector2 Frame, float Side) Measure()
    {
        Window.CustomMinimumSize = CreatureName.CustomMinimumSize = Vector2.Zero;
        var measured = (GetCombinedMinimumSize(), Window.GetParent<Control>().GetCombinedMinimumSize().Y);
        Window.CustomMinimumSize = new Vector2(WindowLeast, 0f);
        return measured;
    }

    /// <summary>Where the window lies on a page of this size, before the page is laid out.</summary>
    public Rect2 WindowIn(Vector2 size, Vector2 frame, float side)
    {
        float x = Margins.GetThemeConstant("margin_left") + Facts[0].GetParent<Control>().GetCombinedMinimumSize().X;
        float foot = Margins.GetThemeConstant("margin_bottom") + Sheet.Foot.GetCombinedMinimumSize().Y;
        float tall = side + size.Y - frame.Y;
        return new Rect2(x, size.Y - foot - tall, size.X - frame.X, tall);
    }
}
