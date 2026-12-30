using Godot;
using Ungilded.Autoload;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>The floor map of a walked dungeon: in the corner while the party walks or fights, and on the whole screen by its key.</summary>
public partial class FreeplayDirector
{
    /// <summary>A floor with fewer rooms needs no map.</summary>
    private const int FewestMappedRooms = 3;

    private DungeonCornerMap? _cornerMap;
    private DungeonMapScreen? _mapScreen;

    private DungeonRun? MappedRun => _loaded && Session.Progress.Run?.Dungeon is { } dungeon && dungeon.CurrentFloor.Rooms.Length >= FewestMappedRooms ? dungeon : null;

    private bool FightIsOn => _combat is { Session: not null, HudVisible: true, HudSliding: false } fight && fight.TurnBar.IsVisibleInTree()
        && !_combatFinished && !_ui.Visible && LoadingScreen.Current == null;

    private bool CanOpenFloorMap => FieldIsFree && MappedRun != null && !GetTree().Paused && ModalStack.Instance?.IsOpen != true;

    private void OpenFloorMap()
    {
        var run = MappedRun!;
        string place = Session.Place?.Name ?? run.CurrentFloor.ThemeId.Capitalize();
        _mapScreen!.Open(place, run, _rooms!, Session.HarvestIn);
    }

    private void TrackFloorMap(double delta)
    {
        var run = MappedRun;
        if (run != null && _cornerMap == null)
        {
            AddChild(_cornerMap = Dungeon!.CornerMapScene.Instantiate<DungeonCornerMap>());
            AddChild(_mapScreen = Dungeon.MapScreenScene.Instantiate<DungeonMapScreen>());
            _mapScreen.Asked += () => { if (CanOpenFloorMap) OpenFloorMap(); };
        }
        if (_cornerMap == null) return;
        _mapScreen!.HintShown = CanOpenFloorMap;
        _cornerMap.Track(run, () => _rooms ?? new DungeonRooms(run!, Dungeon!), Session.HarvestIn, FieldIsFree, FightIsOn, delta);
    }
}
