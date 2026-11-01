using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Dev;

public partial class SpellVfxRange
{
    // Spell requirements stay in Core. The range supplies the relevant subjects and terrain.
    private string PrepareFixture(string id)
    {
        var session = _combat!.Session!;
        using var entered = session.Runtime!.Enter();
        var ally = _casters[1];
        switch (id)
        {
            case "stabilize":
                ally.Health.SetCurrentHP(0);
                ally.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Dying), 1);
                return "Dying ally";
            case "liberating-command":
                ally.Conditions.AddCondition(ConditionDatabase.Instance.Grabbed, 0, 0, session.Team2[0]);
                return "Grabbed ally";
            case "hippocampus-retreat":
            case "spout":
                var origin = _casters[0].GridPosition;
                for (int x = origin.x - 4; x <= origin.x + 4; x++)
                for (int y = origin.y - 4; y <= origin.y + 4; y++)
                    if (session.Grid.GetTile(new PF2e.Vector2Int(x, y)) is { } tile)
                    {
                        tile.Water = true;
                        tile.BodyOfWater = true;
                    }
                return "Wet terrain";
            case "slashing-gust":
                _casters[0].Equipment.StowMainHand();
                _casters[0].Equipment.StowOffHand();
                return "Both hands free";
            case "vitality-lash":
                return "Undead target";
            default:
                return "";
        }
    }
}
