using System;
using Godot;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The way from the yard to the setup screens and the trips.</summary>
public partial class HomesteadMode
{
    /// <summary>Open the setup screens, or the trip that is still under way. The player's own hero is made there too. When the scene does
    /// not open, the party can walk again.</summary>
    private async void GoOut()
    {
        _leaving = true;
        Field.Held = true;
        _store.Save();
        try
        {
            // The yard opens behind a loading screen, and a second one can't start until that is gone.
            if (!await LoadingScreen.Gone(this)) return;
            LoadingScreen.Change(LoadingScene, GetTree(), ExpeditionPath, SceneFilePath);
            // A change that works takes the yard out of the tree before its screen goes.
            if (!await LoadingScreen.Gone(this)) return;
            GD.PushError($"[Homestead] {ExpeditionPath} did not open.");
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the way out failed: {e}");
        }
        if (!IsInstanceValid(this) || !IsInsideTree()) return;
        // Off the road, or the next frame would send the party out again.
        if (Field.Party.Walker is { } leader && WestRoad.HasPoint(new(leader.GlobalPosition.X, leader.GlobalPosition.Z))) Stand(CampSpots);
        Field.Held = false;
        _leaving = false;
        Field.Say("Could not open the setup");
    }
}
