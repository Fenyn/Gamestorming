using Godot;
using Ungilded.Gathering;

namespace Ungilded.Homestead;

/// <summary>What tools strike loose falls to the ground first. The stash gets it when the leader takes it. It lies there
/// until the next day or the next trip, on whichever map it is.</summary>
public partial class HomesteadMode
{
    [Export] public GroundDrops Drops { get; set; } = null!;

    private void WireDrops()
    {
        Drops.NameOf = _store.Rules.ItemName;
        Drops.RiseAt = Hands.RiseAt;
        Drops.Taken += (item, count) =>
        {
            State.Add(item, count);
            Hud.Show(State);
        };
        Hands.WhyFull = () => State.WhyFull;
    }

    private void ShowDrops() => Drops.Show(_screen, State.Ground.Of(_screen), Field.Floor.Screens[_screen].GlobalPosition);

    /// <summary>A spot gave what it holds. What the bare hand picks goes to the stash at once.</summary>
    private void Gather(GatherSpot spot, string item, int count)
    {
        if (spot.Data.WorkedWith.Count == 0) Take(item, count);
        else Drops.Drop(spot, item, count, spot.SecondsToGround);
    }
}
