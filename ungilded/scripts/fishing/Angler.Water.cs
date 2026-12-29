using System;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Fishing;

/// <summary>From the splash of the lure to the end of the fight.</summary>
public partial class Angler
{
    private Lure? _lure;
    private ShoalFish? _prey;
    private Fight? _fight;
    private float _marked;
    private bool _winds;

    private static bool Reels => Input.IsActionPressed(InputNames.FarmUse) || Input.IsActionPressed(InputNames.Interact);

    /// <summary>The lure lands.</summary>
    private void Drop()
    {
        _winds = false;
        (_part, _lure) = (Part.Lure, new(_kind, _data.LureMove, Flat(_spot.Square), _shoal.IsOpen));
        _tackle.Lie(_spot.Square);
        _tackle.Splash(1f);
        _tackle.Play(RodClip.Wait);
        Play(RodSound.Land);
    }

    private void Work(float delta)
    {
        var lure = _lure!;
        bool reels = Reels;
        if (!lure.Step(delta, Flat(_bank), reels, Flat(Across(Keys))))
        {
            PullIn();
            return;
        }
        if (reels != _winds) _tackle.Play((_winds = reels) ? RodClip.Reel : RodClip.Wait);
        _spot = _spot with { Square = new(lure.At.X, _spot.Square.Y, lure.At.Y) };
        _tackle.Sink(_spot.Square, lure.Depth, delta);
        _bars.ShowLure(_kind, Count(_kind.Id));
        if (_prey == null)
        {
            _prey = _shoal.Fish.Where(fish => fish.Wants(lure)).MinBy(fish => fish.At.DistanceTo(lure.At));
            _prey?.Come();
        }
        else if (_prey.Hunt(lure, delta)) Hook();
        else if (_prey.Mood == FishMood.Swims) _prey = null;
    }

    private void Hook()
    {
        (_part, _lure) = (Part.Fight, null);
        _fight = new(_data.Fight, _prey!.Kind.Pull, _rod, Flat(_spot.Square).DistanceTo(Flat(_bank)), Random.Shared);
        _marked = MarkSeconds;
        _mark.Show();
        _tackle.Lie(_spot.Square);
        _tackle.Splash(1.4f);
        _tackle.Play(RodClip.Reel);
        Play(RodSound.Bite);
    }

    private void Pull(float delta)
    {
        var (fight, fish) = (_fight!, _prey!);
        var end = fight.Step(delta, Input.GetAxis(InputNames.WalkLeft, InputNames.WalkRight), Reels);
        _bars.ShowFight(fight, fish.Kind);
        var line = Flat(_spot.Square) - Flat(_bank);
        var aside = line.Normalized().Orthogonal() * (0.5f - fight.Fish);
        var at = Flat(_bank) + line * Mathf.Min(1f, fight.Left / fight.Start) + aside;
        if (!_shoal.IsOpen(at)) at -= aside;
        fish.Pulled(at, line.Normalized() + aside * 2f, delta);
        _tackle.Lie(new(at.X, 0f, at.Y));
        if (end == FightEnd.Landed) Land();
        else if (end == FightEnd.Away) Lose();
    }

    private void Land()
    {
        var fish = _prey!;
        _shoal.Catch(fish);
        (_prey, _fight) = (null, null);
        _bars.Clear();
        _tackle.Splash(1.2f);
        Play(RodSound.Catch);
        // The catch is drawn from the front only.
        if (_tackle.Draws(RodClip.Catch) && GetViewport().GetCamera3D() is { } camera)
        {
            _leader!.Face(new(camera.GlobalBasis.Z.X, camera.GlobalBasis.Z.Z));
            _tackle.HoldUp(fish.Kind.Id);
            (_part, _left) = (Part.Catch, CatchSeconds);
        }
        else PullIn();
        Caught?.Invoke(fish.Kind, fish.Length);
    }

    private void Lose()
    {
        _tackle.Splash(1.4f);
        Play(RodSound.Lost);
        PullIn();
        Lost?.Invoke(_kind);
    }

    /// <summary>The line comes in without the fish that was at it.</summary>
    private void LetGo()
    {
        if (_prey?.Mood == FishMood.Hooked) _prey.Flee(Flat(_bank));
        else _prey?.Leave();
        (_lure, _prey, _fight) = (null, null, null);
    }
}
