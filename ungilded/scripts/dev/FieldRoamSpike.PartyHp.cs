using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// The field's party HP rows (sewer review round 3, item 16): hidden while the party walks, shown
/// when a roamer alerts with one row per hero (name, HP x/y) as the runner carries them, shown again
/// once the party is free after a fight and hidden <see cref="FieldPartyHp.HoldSeconds"/> later.
/// Rendered, it saves the rows on the alert.
/// </summary>
public partial class FieldRoamSpike
{
    [Export] public string FieldHpShotFile { get; set; } = "r3_field_hp.png";

    /// <summary>Seconds either side of the rows' hide time the two checks look.</summary>
    [Export] public float HpHideMarginSeconds { get; set; } = 0.3f;

    /// <summary>The rows the field should draw: the runner's heroes as "name HP x/y".</summary>
    private List<string> ExpectedHpRows() => (_director.PartyHealthNode as IPartyHealth)?.Heroes
        .Select(h => $"{h.Name} HP {h.Hp}/{h.MaxHp}").ToList() ?? new List<string>();

    /// <summary>Metres past the rows' preview distance the party stands for the hidden check.</summary>
    [Export] public float HpClearMarginMetres { get; set; } = 1f;

    /// <summary>The open tile (to <paramref name="roamer"/>) nearest its roamers' reach that stands at least
    /// <paramref name="metres"/> from every one of <paramref name="roamers"/>.</summary>
    private static Vector2? OpenTileClearOf(IReadOnlyList<FieldRoamer> roamers, FieldRoamer roamer, float metres)
    {
        var home = Ungilded.Terrain.GridSpace.WorldToGrid(roamer.GlobalPosition);
        int reach = Mathf.CeilToInt(metres * 2f);
        float Clearance(PF2e.Vector2Int t)
            => roamers.Min(r => new Vector2(t.x + 0.5f - r.GlobalPosition.X, t.y + 0.5f - r.GlobalPosition.Z).Length());
        var best = Enumerable.Range(-reach, reach * 2 + 1)
            .SelectMany(dy => Enumerable.Range(-reach, reach * 2 + 1).Select(dx => new PF2e.Vector2Int(home.x + dx, home.y + dy)))
            .Where(t => roamer.IsOpen?.Invoke(t) == true)
            .Select(t => (Tile: t, Clear: Clearance(t)))
            .Where(t => t.Clear >= metres)
            .OrderBy(t => t.Clear).ThenBy(t => t.Tile.y).ThenBy(t => t.Tile.x)
            .Select(t => (PF2e.Vector2Int?)t.Tile).FirstOrDefault();
        return best is { } tile ? new Vector2(tile.x + 0.5f, tile.y + 0.5f) : null;
    }

    private static float NearestRoamerMetres(FieldSegment field, PartyWalker walker)
        => field.Roamers.Standing.Where(r => r.ScreenId == field.Floor.ActiveScreen)
            .Select(r => Plane(r.GlobalPosition - walker.GlobalPosition).Length()).DefaultIfEmpty(float.PositiveInfinity).Min();

    private void CheckHpHidden(FieldSegment field, string when) =>
        Check($"party HP: the rows are hidden {when}", field.PartyHp is { Showing: false });

    private void CheckHpOnAlert(FieldSegment field)
    {
        var rows = field.PartyHp;
        var expected = ExpectedHpRows();
        var shown = rows?.Shown ?? new List<string>();
        Check($"party HP: a roamer's alert shows one row per hero ({string.Join("; ", shown)})",
            rows is { Showing: true } && expected.Count == 2 && shown.SequenceEqual(expected));
    }

    /// <summary>Right after a fight hands the party back: the rows show the HP the fight left, and
    /// hide <see cref="FieldPartyHp.HoldSeconds"/> later. The party is held so no roamer chases.</summary>
    private async Task CheckHpAfterFight(FieldSegment field)
    {
        if (field.PartyHp is not { } rows)
        {
            Check("party HP: the field has its rows", false);
            return;
        }
        var expected = ExpectedHpRows();
        float left = rows.SecondsLeft;
        Check($"party HP: after the fight the rows show ({string.Join("; ", rows.Shown)}) for {left:0.00} more s",
            rows.Showing && rows.Shown.SequenceEqual(expected) && left > rows.HoldSeconds - 0.5f);
        field.Held = true;
        await WaitSeconds(Mathf.Max(0f, left - HpHideMarginSeconds));
        bool before = rows.Showing;
        await WaitSeconds(HpHideMarginSeconds * 2f);
        bool after = rows.Showing;
        field.Held = false;
        Check($"party HP: the rows hide {rows.HoldSeconds:0.0} s after the fight (showing {HpHideMarginSeconds:0.0} s before: {before}, after: {after})",
            before && !after);
    }

    [Export] public string FieldHpPreviewShotFile { get; set; } = "r4_field_hp_preview.png";

    /// <summary>Metres from the lit room's roamer the party stands for the preview, inside
    /// <see cref="FieldPartyHp.PreviewMetres"/> and outside the roamer's notice.</summary>
    [Export] public float HpPreviewStandMetres { get; set; } = 6f;

    /// <summary>The centre of a tile the roamer may stand on, as near <paramref name="metres"/> from it
    /// as the room allows (within a metre), or null.</summary>
    private static Vector2? OpenTileAround(FieldRoamer roamer, float metres)
    {
        var home = Ungilded.Terrain.GridSpace.WorldToGrid(roamer.GlobalPosition);
        int reach = Mathf.CeilToInt(metres) + 1;
        var best = Enumerable.Range(-reach, reach * 2 + 1)
            .SelectMany(dy => Enumerable.Range(-reach, reach * 2 + 1).Select(dx => new PF2e.Vector2Int(home.x + dx, home.y + dy)))
            .Where(t => roamer.IsOpen?.Invoke(t) == true)
            .Select(t => (Tile: t, Off: Mathf.Abs(new Vector2(t.x - home.x, t.y - home.y).Length() - metres)))
            .Where(t => t.Off <= 1f)
            .OrderBy(t => t.Off).ThenBy(t => t.Tile.y).ThenBy(t => t.Tile.x)
            .Select(t => (PF2e.Vector2Int?)t.Tile).FirstOrDefault();
        return best is { } tile ? new Vector2(tile.x + 0.5f, tile.y + 0.5f) : null;
    }

    /// <summary>With a hero below max HP, the rows show while a lit-room roamer stands within
    /// <see cref="FieldPartyHp.PreviewMetres"/>, with no alert (the roamer is held still), and hide
    /// <see cref="FieldPartyHp.HoldSeconds"/> after the party moves away. A party at full HP shows nothing.</summary>
    private async Task CheckHpPreview(FieldSegment field, PartyWalker walker, Follower follower)
    {
        var rows = field.PartyHp;
        var roamer = field.Roamers.Standing.FirstOrDefault(r => r.ScreenId == StartleScreen);
        var stand = roamer == null ? null : OpenTileAround(roamer, HpPreviewStandMetres);
        if (rows == null || roamer == null || stand == null)
        {
            Check($"party HP: a lit-room roamer with open floor {HpPreviewStandMetres:0} m from it", false);
            return;
        }
        await Until(() => !rows.Showing);
        int alerts = roamer.Alerts;
        roamer.Frozen = true;
        Stand(walker, follower, stand.Value, roamer.GlobalPosition);
        await WaitSeconds(0.2f);
        bool near = rows.Showing;
        if (near && !Headless) await Shot(FieldHpPreviewShotFile);
        var far = field.Party.Arrival(StartleScreen, field.Floor.Plan.Screens[StartleScreen].StartExit).At;
        Stand(walker, follower, new Vector2(far.X, far.Z), roamer.GlobalPosition);
        float away = NearestRoamerMetres(field, walker);
        await WaitSeconds(rows.HoldSeconds + HpHideMarginSeconds);
        bool gone = !rows.Showing;
        roamer.Frozen = false;
        Check($"party HP: hurt ({rows.Hurt}), the rows show with a lit-room roamer {HpPreviewStandMetres:0} m off and no alert ({near}, alerts {roamer.Alerts - alerts}), and hide once the nearest is {away:0.0} m off ({gone})",
            rows.Hurt ? near && gone && away > rows.PreviewMetres && roamer.Alerts == alerts : !near);
    }
}
