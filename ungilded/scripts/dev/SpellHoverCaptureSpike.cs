using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Spellcasting.Catalog;
using Ungilded.Autoload;
using Ungilded.Data;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>
/// Draws the combat spell hover (the action bar's ActionHover scene) for a few catalog spells at their
/// base rank and checks that nothing clips. Rendered runs save spell_hover_&lt;id&gt;.png, plus a
/// _scrolled shot when the rulebook text scrolls.
/// </summary>
public partial class SpellHoverCaptureSpike : SpikeBase
{
    [Export] public PackedScene HoverScene { get; set; } = null!;
    [Export] public string ShotPath { get; set; } = "";
    [Export] public string[] SpellIds { get; set; } = [];
    [Export] public int Margin { get; set; } = 16;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        var layer = new CanvasLayer();
        AddChild(layer);
        var background = new ColorRect { Color = UiColors.Surface };
        layer.AddChild(background);
        background.SetAnchorsPreset(Control.LayoutPreset.FullRect);

        foreach (string id in SpellIds)
        {
            var hover = HoverScene.Instantiate<Control>();
            hover.Visible = true;
            hover.Position = new Vector2(Margin, Margin);
            layer.AddChild(hover);
            var card = hover.GetNode<ActionDetailCard>("%HoverCard");
            var detail = ActionDetails.ForSpell(SpellCatalog.Create(id));
            card.Present(detail);
            await WaitSeconds(.3f);
            hover.Size = hover.GetCombinedMinimumSize();
            await WaitSeconds(.2f);

            var scroll = card.GetNode<ScrollContainer>("%RulesTextScroll");
            var rules = card.GetNode<Label>("%RulesText");
            Check($"{id} hover shows at least four rows", detail.Fields.Count >= 4);
            Check($"{id} hover shows the rulebook text", rules.IsVisibleInTree() && rules.Text == detail.RulesText && rules.Text.Length > 0);
            Check($"{id} rulebook text panel stays within {card.RulesMaxHeight} px", scroll.Size.Y <= card.RulesMaxHeight + 1);
            var clipped = Descendants<Label>(card).Where(l => l != rules && l.IsVisibleInTree()
                && l.GetVisibleLineCount() < l.GetLineCount()).Select(l => l.Text).ToArray();
            Check($"{id} hover labels show all their lines", clipped.Length == 0);
            foreach (var text in clipped) GD.Print($"[clipped] {text}");
            var screen = GetViewport().GetVisibleRect();
            Check($"{id} hover fits the 1080 px screen", hover.GetGlobalRect().Size.Y <= screen.Size.Y);
            bool scrolls = scroll.GetVScrollBar().MaxValue > scroll.Size.Y + 1;
            GD.Print($"[hover] {id}: {hover.Size.X:0}x{hover.Size.Y:0}, rules text {rules.Size.Y:0} px in {scroll.Size.Y:0} px{(scrolls ? ", scrolls" : "")}");

            if (!Headless)
            {
                var rect = new Rect2I((Vector2I)hover.GetGlobalRect().Position - new Vector2I(Margin, Margin),
                    (Vector2I)hover.GetGlobalRect().Size + new Vector2I(2 * Margin, 2 * Margin));
                await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                SaveCrop(ShotPath.PathJoin($"spell_hover_{id}.png"), rect);
                if (scrolls)
                {
                    scroll.ScrollVertical = (int)scroll.GetVScrollBar().MaxValue;
                    await WaitSeconds(.2f);
                    await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                    SaveCrop(ShotPath.PathJoin($"spell_hover_{id}_scrolled.png"), rect);
                }
            }
            hover.QueueFree();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        layer.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private void SaveCrop(string path, Rect2I rect)
    {
        string dir = OS.GetEnvironment("UNGILDED_SHOT_DIRECTORY");
        if (!string.IsNullOrEmpty(dir)) path = dir.PathJoin(path.GetFile());
        DirAccess.MakeDirRecursiveAbsolute(ProjectSettings.GlobalizePath(path.GetBaseDir()));
        using var image = GetViewport().GetTexture().GetImage();
        image.Convert(Image.Format.Rgba8);
        if (GetViewport().UseHdr2D || ProjectSettings.GetSetting("rendering/viewport/hdr_2d").AsBool()) image.LinearToSrgb();
        using var crop = image.GetRegion(rect.Intersection(new Rect2I(Vector2I.Zero, image.GetSize())));
        Error error = crop.SavePng(path);
        GD.Print($"[capture] {path.GetFile()} {crop.GetWidth()}x{crop.GetHeight()}: {error} ({ProjectSettings.GlobalizePath(path)})");
    }

    private static IEnumerable<T> Descendants<T>(Node node) where T : Node
    {
        foreach (var child in node.GetChildren())
        {
            if (child is T match) yield return match;
            foreach (var deeper in Descendants<T>(child)) yield return deeper;
        }
    }
}
