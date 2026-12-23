using System.Threading.Tasks;
using Ungilded.Fx;
using Ungilded.Terrain;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>How a lob outside an action flies: the least apex above the straight line (metres), the
/// least flight (seconds), and how far in front of the thrower toward the target it leaves the hand
/// (metres).</summary>
public readonly record struct LobShape(float MinApexMetres, float MinFlightSeconds, float HandForwardMetres);

/// <summary>Thrown flasks: a bomb's flight, and a flask lobbed with no attack behind it.</summary>
public sealed partial class GodotPresenter3D
{
    /// <summary>The thrower turns to the target and throws as for a bomb, then the flask flies on
    /// <paramref name="shape"/>; the task ends as it lands.</summary>
    public async Task Lob(ICharacter thrower, ICharacter target, LobShape shape)
    {
        CancellationToken.ThrowIfCancellationRequested();
        if (!TryGet(thrower, out var unit) || !GodotObject.IsInstanceValid(unit)) return;
        FaceToward(unit, thrower, target);
        if (unit.PlayThrow(out float release))
        {
            unit.FlashAttack(HeroLungeDistance, release, HeroLungeRecovery);
            await Delay(release, paced: false);
        }
        await ThrowFlask(unit, target, shape);
    }

    /// <summary>Lob a <see cref="FlaskThrow"/> from the thrower's hand to the target's impact point, the
    /// height the splash lands at, and hold for its flight at the effect's own speed. A missed throw
    /// flies to the target too. A <paramref name="shape"/> raises a short throw's arc and flight. The
    /// flask leaves the hand the throw clip draws; without a clip it leaves a set height, which the
    /// <paramref name="shape"/> moves out in front of the body.</summary>
    private async Task ThrowFlask(UnitVisual3D thrower, ICharacter? target, LobShape? shape = null)
    {
        if (!TryGet(target, out var struck) || !GodotObject.IsInstanceValid(struck)) return;
        var flask = FxLibrary.FlaskThrowScene.Instantiate<FlaskThrow>();
        flask.Aim(thrower.Position, struck.Position, thrower.GlowBodyHeight * HandHeightFraction,
            struck.HpBarHeight * ImpactHeightFraction);
        if (shape is { } lob)
        {
            var flat = new Vector3(struck.Position.X - thrower.Position.X, 0f, struck.Position.Z - thrower.Position.Z);
            if (flat.LengthSquared() > Mathf.Epsilon)
                flask.Start += flat.Normalized() * (lob.HandForwardMetres - flask.HandForward);
            flask.ApexHeight = Mathf.Max(flask.ApexHeight, lob.MinApexMetres);
            flask.FlightSeconds = Mathf.Max(flask.FlightSeconds, lob.MinFlightSeconds);
        }
        if (thrower.ThrowReleasePoint is { } hand && GodotObject.IsInstanceValid(_popupLayer) && _popupLayer.IsInsideTree())
            flask.Start = _popupLayer.ToLocal(hand);
        flask.BodyPixelSize = thrower.SpritePixelSize;
        flask.SurfaceHeight = SurfaceY;
        float flight = flask.FlightSeconds;
        SpawnFx(flask, thrower, thrower.Position);
        await Delay(flight, paced: false);
    }

    /// <summary>Send a clip's own projectile from the body to the target and hold for its flight.</summary>
    private async Task ThrowSprite(UnitVisual3D thrower, BattleEvent evt, PackedScene scene, Vector3 from)
    {
        if (!TryGet(evt.Target, out var struck) || !GodotObject.IsInstanceValid(struck)
            || !GodotObject.IsInstanceValid(_popupLayer) || !_popupLayer.IsInsideTree()) return;
        var shot = scene.Instantiate<SpriteThrow>();
        shot.Start = _popupLayer.ToLocal(from);
        shot.End = struck.Position + Vector3.Up * struck.HpBarHeight * ImpactHeightFraction;
        shot.BodyPixelSize = thrower.SpritePixelSize;
        shot.Hits = evt.Degree is not { } degree || degree >= PF2e.Data.DegreeOfSuccess.Success;
        float flight = shot.FlightSeconds;
        SpawnFx(shot, thrower, thrower.Position);
        await Delay(flight, paced: false);
    }

    /// <summary>Height of the drawn board surface at a board-space point: the terrain triangle there,
    /// or the top of the masonry where the wall cut takes it down this frame.</summary>
    private float SurfaceY(Vector3 at)
    {
        var tile = GridSpace.WorldToGrid(at);
        return Cutaway?.CutTopY(tile.x, tile.y) ?? _height.SampleY(tile, at.X - tile.x, at.Z - tile.y);
    }
}
