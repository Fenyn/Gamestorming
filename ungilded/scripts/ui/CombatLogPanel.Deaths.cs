namespace Ungilded.UI;

public partial class CombatLogPanel
{
    /// <summary>A hero's death stands in an entry of its own. The lines that follow stay with the action before it.</summary>
    public void AppendDeath(string message)
    {
        var action = _action;
        var row = AppendEntry(message, 0, false).Row;
        row.Heavy = true;
        row.Render(_format, Expanded);
        RefreshRows();
        if (action != null) _action = action;
    }
}
