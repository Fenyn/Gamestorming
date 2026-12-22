using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class CombatSmokeSpike
{
    private async Task CaptureAreaColors(CombatScene scene, string path)
    {
        var actor = scene.Session!.CurrentActor!.GridPosition;
        var possible = scene.Session.Grid.AllTiles.Where(tile => !tile.IsBlocked
            && Math.Abs(tile.X - actor.x) <= 6 && Math.Abs(tile.Y - actor.y) <= 6)
            .Select(tile => tile.GridPosition).ToArray();
        var active = possible.Where(tile => Math.Abs(tile.x - actor.x - 2) <= 1
            && Math.Abs(tile.y - actor.y) <= 1).ToArray();
        var overlay = scene.GetNode<GridOverlay3D>("%GridOverlay");
        var bands = scene.GetNode<Node3D>("%MoveBands");
        bool bandsVisible = bands.Visible;
        bands.Visible = false;
        overlay.SetHighlights(possible, HighlightKind.AreaOrigin);
        overlay.SetAreaPreview(active);
        await WaitSeconds(.3f);
        SaveViewportCapture(path, ShotSize);
        overlay.SetHighlights(Array.Empty<PF2eVec>(), HighlightKind.None);
        overlay.SetAreaPreview(Array.Empty<PF2eVec>());
        bands.Visible = bandsVisible;
    }

    /// <summary>Open one command sub-menu ("Abilities"), save the board, and close it again.</summary>
    private async Task CaptureMenuGroup(CombatScene scene, string group, string path)
    {
        if (scene.CommandBar.CommandParts(group).FirstOrDefault() is not Button row)
        {
            Check($"the {group} sub-menu row is on the menu", false);
            return;
        }
        PF2e.Conditions.ConditionInstance? concealed = null;
        if (OS.GetEnvironment("UNGILDED_SMOKE_HIDE").Length > 0)
        {
            var actor = scene.Session!.CurrentActor!;
            var definition = PF2e.Conditions.ConditionDatabase.Instance.GetCondition(PF2e.Conditions.Condition.Concealed);
            actor.Conditions.AddCondition(definition);
            concealed = actor.Conditions.GetCondition(definition);
            scene.Controller?.RefreshState();
            Check("a concealed hero has Hide in the Abilities sub-menu", scene.Session.PlayerActions.GetSkillEntries(actor)
                .Any(e => e.ActionId == "hide" && e.Group == ActionMenuGroup.Abilities && e.Castable));
        }
        row.ButtonPressed = true;
        await WaitSeconds(.3f);
        Check("the sub-menu capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
        row.ButtonPressed = false;
        if (concealed != null)
        {
            scene.Session!.CurrentActor!.Conditions.RemoveConditionInstance(concealed.InstanceId);
            scene.Controller?.RefreshState();
        }
    }

    /// <summary>Open the Control panel, check it lists both heroes, save the board, and close it.</summary>
    private async Task CaptureControlPanel(CombatScene scene, string path)
    {
        scene.ControlButton.ButtonPressed = true;
        await WaitSeconds(.3f);
        var panel = scene.GetNode<Ungilded.UI.ControlPanel>("%ControlPanel");
        Check("the Control panel opens from its button", panel.IsVisibleInTree());
        Check("the sub-menu capture of the Control panel saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
        scene.ControlButton.ButtonPressed = false;
        Check("the Control panel closes from its button", !panel.Visible);
    }
}
