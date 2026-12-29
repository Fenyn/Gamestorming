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
        _screen = Field.ActiveScreen;
        _map = null;
        foreach (var map in Maps)
            if (map.Follow(Field)) _map = map;
        ShowSpots();
        Hud.BuildKey.Visible = _map == FarmMap;
        Hands.SetMap(_map?.Gathering ?? Array.Empty<GatherSpot>(), _map == FarmMap ? FarmMap : null);
        Sites.Forget();
        if (_map == FarmMap) Plots.TakeOver(Field, Sites.Parts);
        else Plots.LetGo();
        if (_map == CampMap) Settle();
        if (_map == QuarryMap && !(SmithyStands && State.Roster.Heroes.Contains(Smith) && Field.HeroIds.All(hero => hero != Smith))) Field.Leave(SettlerPrefix + Smith, 0f);
        Raise();
    }

    /// <summary>The camp's trunk and people as they are now. Someone who walks with the party is not by the fire too.</summary>
    private void Settle()
    {
        Woods.Clear(State.Felled);
        foreach (var hero in Field.HeroIds) Field.Leave(SettlerPrefix + hero, 0f);
        foreach (string id in Latecomers.Where(id => !State.Roster.Heroes.Contains(id))) Field.Leave(SettlerPrefix + id, 0f);
        if (SmithyStands) Field.Leave(SettlerPrefix + Smith, 0f);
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

    /// <summary>A new day: they get up on the farm, and every map is as the night left it.</summary>
    private void Wake()
    {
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

    private bool SmithyStands => State.Buildings[SmithyProject].Stage > 0;

    private bool BridgeStands => State.Buildings[BridgeProject].Stage > 0;

    /// <summary>Build a map in place of the map the party is on, behind the dark screen.</summary>
    private void GoToFarm() => GoTo(FarmMap, FarmExit);

    private void GoTo(HomesteadMap map, string exit)
    {
        if (_map == map) return;
        Field.TearDownFloor();
        Field.BuildFloor(Field.World.FloorOf[map.Screen]);
        Field.LandAt(map.Screen, exit, turn: true);
        Arrive();
        Light.Show(State.Clock.Exact);
    }
}
