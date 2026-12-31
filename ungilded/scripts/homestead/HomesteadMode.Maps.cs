using System;
using System.Linq;
using Godot;
using Ungilded.Gathering;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>The maps of the homestead: what stands on the one the party is on.</summary>
public partial class HomesteadMode
{
    /// <summary>The party came to another map, or the same one was built again.</summary>
    private void Arrive()
    {
        Hands.Finish();
        _screen = Field.Floor.ActiveScreen;
        ShowDrops();
        _map = null;
        foreach (var map in Maps)
            if (map.Follow(Field)) _map = map;
        ShowSpots();
        Hud.BuildKey.Visible = _map == FarmMap;
        Hands.SetMap(_map?.Gathering ?? Array.Empty<GatherSpot>(), _map == FarmMap ? FarmMap : null);
        Sites.Forget();
        if (_map == FarmMap) Plots.TakeOver(Field, Sites.Parts);
        else Plots.LetGo();
        if (_map == CampMap) Woods.Clear(State.Felled);
        foreach (string hero in Rounds.Scheduled) Field.People.Leave(SettlerPrefix + hero, 0f);
        Rounds.Arrive();
        Raise();
    }

    private void ShowSpots() => _map?.Spots?.Show(State.Gathered, State.Clock.Day);

    /// <summary>Put up what was ordered or finished since the last call.</summary>
    private void Raise()
    {
        if (_map == null) return;
        if (Sites.NeedsDraw(State.Buildings)) Hands.SetPlaces(Array.Empty<FarmPlace>());
        Sites.Draw(State.Buildings);
        Pieces.Redraw();
        Hands.SetPlaces(AllPlaces);
        Rounds.ChangeGround();
        if (_map != FarmMap) return;
        if (Sites.Covers(Bedroll.GlobalPosition)) Bedroll.GlobalPosition = CampBed.GlobalPosition;
        Bedroll.Visible = Sites.Beds.Length == 0;
    }

    /// <summary>Where they get up. Only the farm has a bed.</summary>
    private Node3D[] BedSpots => Sites.Beds.Length > 0 ? Sites.Beds : Beds;

    private FarmPlace[] AllPlaces => Sites.Places.Concat(Woods.Places).Concat(_map == FarmMap ? Pieces.Places : []).Concat(_cart?.Places ?? Array.Empty<FarmPlace>()).Concat(_map?.Places ?? Array.Empty<FarmPlace>()).ToArray();

    private void ShowCart()
    {
        if (State.CartIsHere == (_cart != null)) return;
        if (_cart != null)
        {
            if (Hud.Offers.Visible) return;
            Hands.SetPlaces(Array.Empty<FarmPlace>());
            _cart.QueueFree();
            _cart = null;
        }
        else CartSpot.AddChild(_cart = CartScene.Instantiate<BuildingStage>());
        Hands.SetPlaces(AllPlaces);
    }

    /// <summary>A new day: they get up on the farm, and every map is as the night left it. Those who came back from a trip go their own ways again.</summary>
    private void Wake()
    {
        if (Field.Party.Followers.Count > 0) Field.People.PartWays();
        GoToFarm();
        if (!_bridged && BridgeStands)
        {
            _bridged = true;
            Field.ReplaceScreen(WholeCamp);
        }
        Raise();
        ShowSpots();
        Stand(BedSpots);
    }

    private bool BridgeStands => State.Buildings[BridgeProject].Stage > 0;

    /// <summary>Build a map in place of the map the party is on, behind the dark screen.</summary>
    private void GoToFarm() => GoTo(FarmMap, FarmExit);

    private void GoTo(HomesteadMap map, string exit)
    {
        if (_map == map) return;
        Field.SwapFloor(map.Screen);
        Field.LandAt(map.Screen, exit, turn: true);
        Arrive();
        Light.Show(State.Clock.Exact);
    }
}
