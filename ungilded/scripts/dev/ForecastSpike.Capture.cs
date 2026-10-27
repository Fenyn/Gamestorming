using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.Combat;

namespace Ungilded.Dev;

public partial class ForecastSpike
{
    /// <summary>The card at rest, with the row hover, the result hover and the held details panel. The card's top
    /// edge stays where the first case put it, and no popup moves it. Rendered runs save each frame.</summary>
    private async Task CheckPopups(CombatScene scene, ICharacter actor, ICharacter target, string id, Forecast forecast)
    {
        var card = scene.CommandBar.Decision.Forecast;
        await WaitSeconds(Capturing ? SettleSeconds : PopupSettleSeconds);
        var rest = card.CardPanel.GetGlobalRect();
        _cardHome ??= rest;
        Check($"{id}: the card's top edge stays put ({rest.Position} vs {_cardHome.Value.Position})",
            rest.Position.IsEqualApprox(_cardHome.Value.Position));
        CheckClear(scene, id, rest);
        if (Capturing)
        {
            Save(id, "live", rest);
            if (scene.TargetCard.IsVisibleInTree()) Save(id, "target", scene.TargetCard.GetGlobalRect(), full: false);
        }

        if (forecast.Rolls.Count > 0)
        {
            card.ShowRowLedger(forecast.Rolls.Count - 1);
            await Popup(scene, actor, target, id, "hover_row", rest, card.HoverPanel, above: true);
        }
        if (forecast.Result != null)
        {
            card.ShowResultLedger();
            await Popup(scene, actor, target, id, "hover_result", rest, card.HoverPanel, above: true);
        }
        card.HideHover();
        card.ForceDetails(true);
        await Popup(scene, actor, target, id, "details", rest, card.DetailsPanel, above: false);
        Check($"{id}: the details list every roll and the result ({string.Join(", ", card.DetailTitles)})",
            card.DetailTitles.Count() == forecast.Rolls.Count + (forecast.Result != null ? 1 : 0));
        card.ForceDetails(false);
        Check($"{id}: the popups left the card where it was ({card.CardPanel.GetGlobalRect()})", card.CardPanel.GetGlobalRect() == rest);
    }

    private async Task Popup(CombatScene scene, ICharacter actor, ICharacter target, string id, string variant, Rect2 card, Control panel, bool above)
    {
        await WaitSeconds(PopupSettleSeconds);
        var rect = panel.GetGlobalRect();
        var screen = GetViewport().GetVisibleRect().Size;
        Check($"{id} {variant}: the popup sits on screen ({rect})",
            panel.Visible && rect.Position.Y >= 0 && rect.Position.X >= 0 && rect.End.X <= screen.X && rect.End.Y <= screen.Y);
        if (above) Check($"{id} {variant}: the popup sits above the card", rect.End.Y <= card.Position.Y);
        else Check($"{id} {variant}: the popup keeps off the card", !rect.Intersects(card));
        Check($"{id} {variant}: the popup keeps off the target card and the hero card",
            (!scene.TargetCard.IsVisibleInTree() || !rect.Intersects(scene.TargetCard.GetGlobalRect()))
            && (!scene.InspectPanel.IsVisibleInTree() || !rect.Intersects(scene.InspectPanel.GetGlobalRect())));
        if (!above)
        {
            Check($"{id} {variant}: the details keep off the timeline ({scene.TurnBar.ContentRect})",
                !scene.TurnBar.IsVisibleInTree() || !rect.Intersects(scene.TurnBar.ContentRect));
            var actorRect = scene.UnitScreenRect(actor);
            var targetRect = scene.UnitScreenRect(target);
            Check($"{id} {variant}: the details keep off the acting hero ({actorRect}) and the target ({targetRect})",
                !(actorRect is { } a && rect.Intersects(a)) && !(targetRect is { } t && rect.Intersects(t)));
        }
        if (Capturing) Save(id, variant, card.Merge(rect));
    }

    /// <summary>The card keeps clear of the hero card on its left and the target card on its right.</summary>
    private void CheckClear(CombatScene scene, string id, Rect2 card)
    {
        var hero = scene.InspectPanel.GetGlobalRect();
        var target = scene.TargetCard.GetGlobalRect();
        float left = card.Position.X - hero.End.X, right = target.Position.X - card.End.X;
        Check($"{id}: the card clears the hero card ({left:0} px) and the target card ({right:0} px)",
            (!scene.InspectPanel.IsVisibleInTree() || left >= MinGap) && (!scene.TargetCard.IsVisibleInTree() || right >= MinGap));
    }

    private void Save(string id, string variant, Rect2 crop, bool full = true)
    {
        using var image = GetViewport().GetTexture().GetImage();
        image.Convert(Image.Format.Rgba8);
        if (GetViewport().UseHdr2D || ProjectSettings.GetSetting("rendering/viewport/hdr_2d").AsBool()) image.LinearToSrgb();
        string name = $"{id}__{variant}";
        if (full) Check($"{name}: the frame saved", image.SavePng(_directory.PathJoin(name + ".png")) == Error.Ok);
        float scale = image.GetWidth() / GetViewport().GetVisibleRect().Size.X;
        var pixels = new Rect2I((Vector2I)((crop.Position - Vector2.One * CropMargin) * scale).Floor(),
            (Vector2I)((crop.Size + Vector2.One * CropMargin * 2) * scale).Ceil()).Intersection(new Rect2I(Vector2I.Zero, image.GetSize()));
        if (pixels.Size.X <= 0 || pixels.Size.Y <= 0) return;
        using var region = image.GetRegion(pixels);
        region.Resize(pixels.Size.X * CropScale, pixels.Size.Y * CropScale, Image.Interpolation.Nearest);
        region.SavePng(_directory.PathJoin(name + "_crop.png"));
    }
}
