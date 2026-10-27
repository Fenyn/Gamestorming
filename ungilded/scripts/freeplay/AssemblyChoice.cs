using Godot;

namespace Ungilded.Freeplay;

/// <summary>A browse row keeps the preview marker separate from its saved state.</summary>
public partial class AssemblyChoice : Button
{
    [Export] public Vector2 ContentInset { get; set; }
    [Export] public float SingleLineHeight { get; set; }
    [Export] public float TwoLineHeight { get; set; }
    private bool _acquired;
    private bool _unavailable;
    public string Title => GetNode<Label>("%ChoiceName").Text;
    public override void _Ready()
    {
        Toggled += _ => RefreshColors();
        GetNode<Container>("%ChoiceContent").MinimumSizeChanged += SyncMinimumSize;
    }
    private void SyncMinimumSize()
    {
        float floor = GetNode<Label>("%ChoiceContext").Visible ? TwoLineHeight : SingleLineHeight;
        float contentHeight = GetNode<Container>("%ChoiceContent").GetCombinedMinimumSize().Y + ContentInset.Y * 2;
        CustomMinimumSize = new(0, Mathf.Max(floor, contentHeight));
    }
    public void Present(string title, string context, string state, bool selected, bool acquired = false)
    {
        _acquired = acquired;
        _unavailable = state is "Locked" or "Requires" or "Unavailable" or "In progress" or "Shortfall";
        BrowseRowStyle.Apply(this, _unavailable);
        GetNode<Label>("%ChoiceName").Text = title;
        var meta = GetNode<Label>("%ChoiceContext"); meta.Text = context; meta.Visible = context.Length > 0;
        var badge = GetNode<Label>("%ChoiceState"); badge.Text = state; badge.Visible = state.Length > 0;
        ButtonPressed = selected; RefreshColors(); SyncMinimumSize();
    }
    private void RefreshColors()
    {
        var color = BrowseRowStyle.TextColor(this, _unavailable);
        GetNode<Label>("%ChoiceName").AddThemeColorOverride("font_color", color);
        GetNode<Label>("%ChoiceState").AddThemeColorOverride("font_color",
            _unavailable ? color : _acquired ? GetThemeColor("accent", "Palette") : GetThemeColor("font_color", "DetailContext"));
        GetNode<Label>("%ChoiceContext").AddThemeColorOverride("font_color",
            _unavailable || ButtonPressed ? color : GetThemeColor("font_color", "DetailContext"));
        var marker = GetNode<Label>("%ChoiceMarker"); marker.Visible = ButtonPressed;
        marker.AddThemeColorOverride("font_color", _unavailable ? color : GetThemeColor("accent", "Palette"));
    }
}
