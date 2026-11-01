using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Data;

namespace Ungilded.UI;

/// <summary>Shared action and spell layout. Rules and relationships arrive as data. A spell shows its
/// rows, then its rulebook text in a panel that scrolls past <see cref="RulesMaxHeight"/>.</summary>
public partial class ActionDetailCard : VBoxContainer
{
    [Export] public PackedScene FieldScene { get; set; } = null!;
    [Export] public bool ShowIdentity { get; set; } = true;
    [Export] public StringName HeadingVariation { get; set; } = "DetailHeading";
    /// <summary>Tallest the rulebook text panel grows before it scrolls.</summary>
    [Export] public float RulesMaxHeight { get; set; }

    private ActionDetail? _detail;
    private bool _ready;
    private readonly Dictionary<ActionDetailGroup, DetailFieldGroup> _fieldGroups = new();
    private ScrollContainer _rulesScroll = null!;
    private Label _rulesText = null!;

    public ActionDetail? Detail => _detail;

    public override void _Ready()
    {
        _ready = true;
        _rulesScroll = GetNode<ScrollContainer>("%RulesTextScroll");
        _rulesText = GetNode<Label>("%RulesText");
        // A scroll container reports no height of its own, so the panel takes the text's height up to the cap.
        _rulesText.MinimumSizeChanged += FitRulesText;
        _rulesText.Resized += FitRulesText;
        if (_detail != null) Render(_detail);
    }

    public void Present(ActionDetail detail)
    {
        _detail = detail;
        if (_ready) Render(detail);
    }

    private void FitRulesText()
    {
        float contentHeight = _rulesText.GetCombinedMinimumSize().Y;
        float height = RulesMaxHeight > 0 ? Mathf.Min(contentHeight, RulesMaxHeight) : contentHeight;
        _rulesScroll.VerticalScrollMode = RulesMaxHeight > 0 ? ScrollContainer.ScrollMode.Auto : ScrollContainer.ScrollMode.Disabled;
        if (!Mathf.IsEqualApprox(_rulesScroll.CustomMinimumSize.Y, height))
            _rulesScroll.CustomMinimumSize = _rulesScroll.CustomMinimumSize with { Y = height };
    }

    private void Render(ActionDetail detail)
    {
        GetNode<Control>("%ActionIdentity").Visible = ShowIdentity;
        PresentIdentity(this, detail);
        GetNode<Label>("%ActionName").ThemeTypeVariation = HeadingVariation;
        var fields = GetNode<VBoxContainer>("%ActionFields");
        foreach (var kind in System.Enum.GetValues<ActionDetailGroup>())
        {
            if (!_fieldGroups.TryGetValue(kind, out var group))
            {
                group = FieldScene.Instantiate<DetailFieldGroup>();
                fields.AddChild(group);
                _fieldGroups.Add(kind, group);
            }
            group.Present(detail.Fields.Where(field => field.Group == kind)
                .Select(field => new DetailFieldValue(field.Label, field.Value)));
        }
        fields.Visible = _fieldGroups.Values.Any(group => group.Visible);
        bool hasRulesText = !string.IsNullOrWhiteSpace(detail.RulesText);
        var rules = GetNode<Label>("%ActionRules");
        rules.Text = detail.Description;
        rules.Visible = !hasRulesText && !string.IsNullOrWhiteSpace(detail.Description);
        GetNode<Control>("%IdentityDivider").Visible = ShowIdentity && (fields.Visible || rules.Visible || hasRulesText);
        GetNode<Control>("%RulesDivider").Visible = rules.Visible && fields.Visible;
        _rulesText.Text = detail.RulesText;
        _rulesScroll.Visible = hasRulesText;
        _rulesScroll.ScrollVertical = 0;
        GetNode<Control>("%DetailsDivider").Visible = hasRulesText && fields.Visible;
        FitRulesText();
    }

    public static void PresentIdentity(Node owner, ActionDetail detail)
    {
        owner.GetNode<Label>("%ActionName").Text = detail.Name;
        var use = owner.GetNode<Label>("%ActionUse");
        use.Text = detail.Use switch
        {
            ActionUseKind.Reaction => "Reaction",
            ActionUseKind.FreeAction => "Free action",
            ActionUseKind.Passive => "Passive",
            _ => detail.ActionCost is { } cost ? $"{cost} {(cost == 1 ? "action" : "actions")}" : "Action",
        };
        var pips = owner.GetNode<PipRow>("%ActionPips");
        int actionCost = detail.ActionCost.GetValueOrDefault();
        pips.Visible = detail.Use == ActionUseKind.Action && actionCost > 0;
        pips.SetCost(pips.Visible ? actionCost : 0, true);
        owner.GetNode<Control>("%ActionReaction").Visible = detail.Use == ActionUseKind.Reaction;
        owner.GetNode<TagList>("%ActionTraits").Present(detail.Traits);
    }
}
