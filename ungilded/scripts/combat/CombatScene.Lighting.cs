using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public partial class CombatScene
{
    /// <summary>Give the rules the board's lights: the look's ambient level, the torches its
    /// dressing hung, and each carried lantern bound to its carrier. Runs after the terrain build
    /// and the unit spawn, so the lights match what the player sees.</summary>
    private void InstallLighting(CombatSetup setup, bool lookActive)
    {
        if (_session == null) return;
        var look = lookActive ? _terrain.Look : null;
        var ambient = CombatLightSources.Ambient(setup.AmbientLight, look?.AmbientLight);
        var placed = (look?.Dressing?.PlacedLights ?? System.Array.Empty<Ungilded.Look.PlacedLight>())
            .Select(light => (light.Tile, light.Light.ToSource())).ToList();
        var carried = new List<(ICharacter, LightSource)>();
        foreach (var unit in _session.Team1.Concat(_session.Team2))
            if (UnitVisual(unit)?.GetNodeOrNull<HandLantern>("%Lantern") is { IsCarried: true, Rule: { } rule } lantern)
            {
                carried.Add((unit, rule.ToSource()));
                lantern.LightsRoom = LanternOnly;
                if (look != null && look.OpenLantern != Godot.Colors.Black) lantern.BurnInOpen(look);
            }
        _session.DrawsPackLights = !LanternOnly;
        _session.InstallLighting(ambient, placed, carried);
        GetNode<BoardLightView>("%BoardLights").SetDrawnElsewhere(placed.Select(light => light.Item2).Concat(carried.Select(light => light.Item2)));
    }
}
