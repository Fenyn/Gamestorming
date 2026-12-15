using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>The field's party HP rows (FieldPartyHp), or null in a field scene without them. Each
/// frame the party is free the segment tells them whether a roamer of the lit room stands within
/// their preview distance of the leader.</summary>
public partial class FieldSegment
{
    public FieldPartyHp? PartyHp => GetNodeOrNull<FieldPartyHp>("%PartyHp");

    private void ReportNearRoamer()
    {
        if (PartyHp is not { } rows || _leader == null) return;
        var at = _leader.GlobalPosition;
        float reach = rows.PreviewMetres;
        rows.SetNearRoamer(!Held && _roamers.Any(r => IsInstanceValid(r) && r.ScreenId == ActiveScreen
            && new Vector2(r.GlobalPosition.X - at.X, r.GlobalPosition.Z - at.Z).Length() <= reach));
    }
}
