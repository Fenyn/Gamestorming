using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public partial class CombatScene
{
    /// <summary>The lantern on a board it lights alone, as in the story sewer (scenes/world/field.tscn), with a little more reach, and
    /// lighter shadows so that a creature in one still reads.</summary>
    private static readonly HandLantern.FigureLight StoryLantern = new(3.6f, 1.0f, 0.5f, 0.6f);

    /// <summary>The blur past the board's sharp ground there.</summary>
    private const float StoryBlur = 0.02f;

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
                // For the eye alone: the rules read the lantern's own radii.
                if (LanternOnly) lantern.ThrowFigures(StoryLantern);
                if (look != null && look.OpenLantern != Godot.Colors.Black) lantern.BurnInOpen(look);
            }
        if (LanternOnly && look?.Environment.CameraAttributes is Godot.CameraAttributesPractical lens) lens.DofBlurAmount = StoryBlur;
        _session.DrawsPackLights = !LanternOnly;
        _session.InstallLighting(ambient, placed, carried);
        GetNode<BoardLightView>("%BoardLights").SetDrawnElsewhere(placed.Select(light => light.Item2).Concat(carried.Select(light => light.Item2)));
    }
}
