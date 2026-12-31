using Godot;

namespace Ungilded.Homestead;

/// <summary>What the leader's work costs, and what happens when they are too tired for it.</summary>
public partial class HomesteadMode
{
    [Export] public string TiredText { get; set; } = "";

    private void WireEnergy()
    {
        Hands.MaySwing = work => HasEnergy(State.CostOf(work));
        Hands.Spent += (work, did) => { if (did) Charge(State.CostOf(work)); };
        Hands.MayCast = () => HasEnergy(State.Data.Energy.Cast);
        Hands.Cast += () => Charge(State.Data.Energy.Cast);
    }

    private bool HasEnergy(int cost)
    {
        if (State.HasEnergy(cost)) return true;
        Field.Say(TiredText);
        Hud.Energy.Shake();
        return false;
    }

    private void Charge(int cost)
    {
        if (cost == 0) return;
        State.Spend(cost);
        Hud.Energy.Show(State);
    }
}
