using System.Linq;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Hazards;

/// <summary>A hazard that lies over several squares. Its parts on squares it does not take in are left out.</summary>
public partial class PatchHazard : HazardModel
{
    /// <summary>The nodes whose children are laid out over the patch.</summary>
    [Export] public Godot.Collections.Array<Node3D> Spread { get; set; } = new();

    /// <summary>One blast on every square, which rolls out from the middle at this many seconds for each metre.</summary>
    [Export] public float RollSeconds { get; set; } = 0.13f;
    /// <summary>Metres a square's blast can stand off its middle.</summary>
    [Export] public float Stray { get; set; } = 0.28f;

    protected override void Strike()
    {
        Land();
        foreach (var at in Site.Hazard.Tiles)
        {
            // A square's flame always stands off its middle the same way.
            var off = new Vector3(Mathf.Sin(at.x * 12.9f + at.y * 78.2f), 0f, Mathf.Sin(at.x * 39.3f + at.y * 11.1f)) * Stray;
            var way = new Vector3(at.x - Site.Hazard.At.x, 0f, at.y - Site.Hazard.At.y);
            var wait = CreateTween();
            wait.TweenInterval(way.Length() * RollSeconds);
            wait.TweenCallback(Callable.From(() => Blast(way + off)));
        }
    }

    protected override void Lay()
    {
        foreach (var part in Spread.SelectMany(node => node.GetChildren()).OfType<Node3D>())
            part.Visible = Site.Hazard.Tiles.Contains(Site.Hazard.At + new PF2eVec(Mathf.FloorToInt(part.Position.X + 0.5f), Mathf.FloorToInt(part.Position.Z + 0.5f)));
    }
}
