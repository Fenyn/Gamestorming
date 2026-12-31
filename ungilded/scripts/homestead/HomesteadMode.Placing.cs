using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Audio;
using Ungilded.Autoload;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>Putting things on the farm, from the farm itself or from the planning board in the camp, and using what stands there.</summary>
public partial class HomesteadMode
{
    [Export] public FarmPlacing Placing { get; set; } = null!;
    [Export] public FarmPieces Pieces { get; set; } = null!;

    /// <summary>Where the square starts when the party comes from the planning board.</summary>
    [Export] public Node3D PlacingStart { get; set; } = null!;
    [Export] public string GateOpenSound { get; set; } = "";
    [Export] public string GateShutSound { get; set; } = "";
    [Export] public string ChestSound { get; set; } = "";

    /// <summary>Where the party stood in the camp, to go back there from the farm.</summary>
    private Vector3[]? _campSpots;

    private void WirePlacing()
    {
        Pieces.Draw(State);
        Pieces.Changing += () => Hands.SetPlaces(Array.Empty<FarmPlace>());
        Pieces.Changed += () =>
        {
            Hands.SetPlaces(AllPlaces);
            if (Pieces.RoofsChanged) Field.Overhead.WireOverhead();
            Rounds.ChangeGround();
        };
        Hud.Books.LayoutAsked += () => Hud.Offers.Leave(OpenLayout);
        Hud.Books.Placing += kind => Hud.Offers.Leave(() => _ = StartPlacing(kind));
        Placing.Shown += ShowPlacing;
        Placing.Ended += () => _ = FinishPlacing();
        Hud.Placing.Clicked += Placing.Press;
        Hud.BuildKey.Clicked += _ => AskLayout();
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (!e.IsActionPressed(InputNames.FarmBuild) || !AskLayout()) return;
        GetViewport().SetInputAsHandled();
    }

    /// <summary>Open the list of things for the farm, when the party stands on it with free hands.</summary>
    private bool AskLayout()
    {
        if (_map != FarmMap || !IsFree) return false;
        OpenLayout();
        return true;
    }

    private void OpenLayout() => Hud.Offers.Open(Hud.Books.Layout);

    private void ShowPlacing()
    {
        Hud.Placing.Show(Placing.Kind?.Name ?? "", Placing.Kind is { } kind && !Placing.Moving ? Hud.Books.PriceOf(kind) : [], Placing.Hints);
        Hud.Show(State);
    }

    private async Task StartPlacing(PlaceableData? kind)
    {
        if (_map == null) return;
        if (_map == FarmMap)
        {
            Hud.SetPlacing(true);
            Placing.Begin(State, kind, Field.Party.Walker!.GlobalPosition + new Vector3(Field.Party.Walker.Facing.X, 0f, Field.Party.Walker.Facing.Y));
            return;
        }
        _asleep = true;
        Field.Held = true;
        await Dark(() =>
        {
            _campSpots = Field.Party.Followers.Select(one => one.GlobalPosition).Prepend(Field.Party.Walker!.GlobalPosition).ToArray();
            GoToFarm();
            Hud.SetPlacing(true);
            Placing.Begin(State, kind, PlacingStart.GlobalPosition);
        });
        _asleep = false;
    }

    private async Task FinishPlacing()
    {
        if (!IsInsideTree()) return;
        Hud.SetPlacing(false);
        _store.Save();
        if (_campSpots is not { } spots) return;
        _campSpots = null;
        _asleep = true;
        Field.Held = true;
        await Dark(() =>
        {
            GoTo(CampMap, CampExit);
            Field.Party.Walker!.Teleport(spots[0]);
            foreach (var (follower, spot) in Field.Party.Followers.Zip(spots.Skip(1))) follower.Teleport(spot);
            Field.Camera.SnapToFollowTarget();
        });
        Field.Held = false;
        _asleep = false;
    }

    /// <summary>Do something behind a dark screen.</summary>
    private async Task Dark(Action change)
    {
        try
        {
            await Fade.FadeIn(FellFadeSeconds);
            if (!IsInsideTree()) return;
            change();
            await Fade.FadeOut(FellFadeSeconds);
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the change of map failed: {e}");
            if (IsInstanceValid(this) && IsInsideTree()) Fade.SetOpaque(false);
        }
    }

    /// <summary>Open or shut a gate. It stays open while someone stands in it.</summary>
    private void Swing(FarmPlace place)
    {
        if (Pieces.ThingOf(place) is not { } gate) return;
        if (gate.Open && Placing.Feet.Any(foot => InSquare(foot, gate))) return;
        SoundBoard.Instance?.Play(gate.Open ? GateShutSound : GateOpenSound);
        State.Farm.Layout.SetOpen(gate, !gate.Open);
    }

    private bool InSquare(Vector3 at, PlacedThing thing)
    {
        const float body = 0.3f;
        var here = Pieces.ToLocal(at);
        return new Rect2(thing.X, thing.Y, 1f, 1f).Grow(body).HasPoint(new(here.X, here.Z));
    }

    private void OpenChest(FarmPlace place)
    {
        if (Pieces.ThingOf(place)?.Holds is not { } slots) return;
        SoundBoard.Instance?.Play(ChestSound);
        OpenStorage(() => Hud.Page.Open(slots));
    }

    private void OpenStorage(Action? arrange = null) => Hud.Storage.Open(State, _store.Rules.ItemName, null, arrange);
}
