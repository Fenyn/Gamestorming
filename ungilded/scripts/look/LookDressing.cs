using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;

namespace Ungilded.Look;

/// <summary>What a dressing needs from a finished terrain build. <see cref="Skirt"/> is the board
/// plus its halo; <see cref="SkirtHeights"/> reads in skirt tile coordinates. <see cref="Cutaway"/>
/// hides a wall prop while its wall is cut (track it by its skirt tile), or is null when the biome
/// cuts nothing. <see cref="Field"/> marks a walkable field segment, which has no opening camera
/// view to favour. <see cref="Torches"/> are hand-placed torches; inside the board rects of
/// <see cref="AuthoredRooms"/> (the rooms whose screens place torches by hand) the dressing's own
/// torch rules are off.</summary>
public sealed record DressingContext(
    MapLayout Board, SkirtResult Skirt, TerrainHeightMap SkirtHeights, float HeightScale,
    TerrainCutaway? Cutaway = null, bool Field = false,
    System.Collections.Generic.IReadOnlyList<AuthoredTorch>? Torches = null,
    System.Collections.Generic.IReadOnlyList<Rect2I>? AuthoredRooms = null,
    System.Collections.Generic.IReadOnlyList<ClimbSite>? Climbs = null,
    System.Collections.Generic.IReadOnlyList<PropSite>? Props = null,
    System.Collections.Generic.IReadOnlySet<Vector2I>? Basins = null,
    TorchMode TorchMode = TorchMode.All);

/// <summary>Which fires a build burns.</summary>
public enum TorchMode
{
    /// <summary>The hand-placed torches, and the dressing's own where none are.</summary>
    All,

    /// <summary>Only the hand-placed torches: the party's lantern lights the rest.</summary>
    AuthoredOnly,

    /// <summary>No fire burns, and the rules still take each torch's light from its tile. A brazier
    /// stands as a cold bowl.</summary>
    RulesOnly,
}

/// <summary>An interactable a screen places by hand. The numbers are the text format's.</summary>
public enum PropKind
{
    Skeleton = 0,
    Sigil = 1,
    Sluice = 2,
    Grate = 3,
    Chest = 4,

    /// <summary>A fire bowl standing free on its tile, lighting the rules from that tile as a
    /// torch does. Battle boards place it (<see cref="Ungilded.Combat.CombatSetup.Braziers"/>).</summary>
    Brazier = 5,

    /// <summary>A save point's statue, which the field stands there itself. The dressing only keeps its tile clear.</summary>
    Statue = 6,

    /// <summary>A small arrangement the line names (<see cref="PropSite.Detail"/>), which nobody can use.</summary>
    Detail = 7,
}

/// <summary>An authored interactable: its floor <see cref="Tile"/> in board coordinates, its
/// <see cref="Kind"/>, and the <see cref="Side"/> of the tile its wall is on (as
/// <see cref="ClimbSite.WallSide"/>), or <see cref="ClimbSite.NoWall"/>. A sigil or sluice line names
/// its wall tile and the side that looks onto the floor, as <see cref="AuthoredTorch"/> does.
/// <paramref name="Detail"/> names the arrangement of a <see cref="PropKind.Detail"/>.</summary>
public readonly record struct PropSite(Vector2I Tile, PropKind Kind, int Side, string Detail = "")
{
    /// <summary>The step from the floor tile to its wall, or zero when it has none.</summary>
    public Vector2I ToWall => Side == ClimbSite.NoWall ? Vector2I.Zero : new AuthoredTorch(Tile, Side, 0f).Normal;
}

/// <summary>Which way a climb exit leads from its floor.</summary>
public enum ClimbKind
{
    Up,
    Down,

    /// <summary>Up and out of the field: the steps the party came down from the street.</summary>
    Street,

    /// <summary>A screen built alone cannot tell which way its jump exits lead: a ladder or stair
    /// mouth only, with no hole decal and no light shaft.</summary>
    Unknown,
}

/// <summary>A climb exit the dressing marks: its floor <see cref="Tile"/> in board coordinates,
/// <see cref="Kind"/>, and the <see cref="WallSide"/> its ladder or steps stand on (the side of the
/// tile the wall is on: <see cref="AuthoredTorch.North"/> 0, East 1, South 2, West 3), or
/// <see cref="NoWall"/>. <see cref="Stairs"/> is set where the exit line says <c>stairs</c>: stone
/// steps in the wall instead of a ladder. <see cref="Yaw"/> turns the ladder top of a hatch, degrees,
/// so its rungs face the view the screen opens on.</summary>
public readonly record struct ClimbSite(Vector2I Tile, ClimbKind Kind, int WallSide, bool Stairs = false, float Yaw = 0f)
{
    public const int NoWall = -1;

    /// <summary>The step from the floor tile to the wall it leans on, or zero for stairs.</summary>
    public Vector2I ToWall => WallSide == NoWall ? Vector2I.Zero : new AuthoredTorch(Tile, WallSide, 0f).Normal;
}

/// <summary>A torch a screen places by hand: its wall <see cref="Tile"/> in board coordinates, the
/// <see cref="Face"/> it hangs on (the side that looks onto floor: 0 north, 1 east, 2 south, 3 west;
/// north is -y on the board, -z in the world) and its <see cref="Height"/> in metres above that
/// floor, or 0 for the dressing's default.</summary>
public readonly record struct AuthoredTorch(Vector2I Tile, int Face, float Height)
{
    public const int North = 0, East = 1, South = 2, West = 3;

    /// <summary>The face's outward step on the board: from the wall tile to the floor it looks onto.</summary>
    public Vector2I Normal => Face switch
    {
        North => new Vector2I(0, -1),
        East => new Vector2I(1, 0),
        South => new Vector2I(0, 1),
        _ => new Vector2I(-1, 0),
    };
}

/// <summary>
/// Props and effects a look places on each board it lights (wall torches, drips, wall fixtures).
/// A child of the look scene, so a biome's dressing travels with its lighting and goes away with
/// it. <see cref="TerrainStage"/> calls <see cref="Dress"/> after every terrain build and
/// <see cref="Clear"/> before the next.
/// </summary>
[Tool]
public abstract partial class LookDressing : Node3D
{
    /// <summary>Place this board's props. <paramref name="haloShade"/> is the look's brightness
    /// for scenery a number of metres outside the board.</summary>
    public abstract void Dress(DressingContext context, System.Func<float, float> haloShade);

    /// <summary><see cref="Dress"/> in steps (<see cref="Ungilded.Terrain.StagedWork"/>), for a dressing with enough
    /// props to be worth spreading over frames.</summary>
    public virtual System.Collections.Generic.IEnumerable<System.Func<bool>?> DressSteps(DressingContext context, System.Func<float, float> haloShade)
    {
        Dress(context, haloShade);
        yield break;
    }

    /// <summary>Remove every prop the last <see cref="Dress"/> placed.</summary>
    public abstract void Clear();

    /// <summary>The lights the last <see cref="Dress"/> placed, each with the board tile it lights
    /// from. The combat rules take the board's light levels from these.</summary>
    public virtual System.Collections.Generic.IReadOnlyList<PlacedLight> PlacedLights => System.Array.Empty<PlacedLight>();

    /// <summary>The flickering torch lights the last <see cref="Dress"/> placed, each with the board
    /// tile in front of its wall. A field host dims those outside the active room.</summary>
    public virtual System.Collections.Generic.IReadOnlyList<Ungilded.Props.PlacedTorch> TorchLights
        => System.Array.Empty<Ungilded.Props.PlacedTorch>();

    /// <summary>Turn the lever on or beside board tile <paramref name="tile"/> to its pulled pose over
    /// <paramref name="seconds"/>, or at once at 0. A tile with no lever does nothing.</summary>
    public virtual void PullLever(Vector2I tile, float seconds) { }

    /// <summary>Show the chest on board tile <paramref name="tile"/> open and empty. A tile with no
    /// chest does nothing.</summary>
    public virtual void OpenChest(Vector2I tile) { }

    /// <summary>Where the authored dead body leans on its wall, facing the room, or null.</summary>
    public virtual Transform3D? BodyAt => null;

    /// <summary>The items still lying by a body.</summary>
    public virtual System.Collections.Generic.IReadOnlyList<StringName> BodyItemIds => System.Array.Empty<StringName>();

    /// <summary>The items still lying by a body that the story spot beat <paramref name="beat"/> takes.</summary>
    public virtual System.Collections.Generic.IReadOnlyList<StringName> BodyItemsTakenBy(string beat) => System.Array.Empty<StringName>();

    /// <summary>Where the item the story spot beat <paramref name="beat"/> takes lies, or null.</summary>
    public virtual Vector3? BodyItemAt(string beat) => null;

    /// <summary>Show the glint on the items the story spot beats <paramref name="beats"/> take, and on no others.</summary>
    public virtual void SetGlints(System.Collections.Generic.IReadOnlyCollection<string> beats) { }

    /// <summary>Take what the beat <paramref name="beat"/> takes with no lines, and return its label, or "".</summary>
    public virtual string PickUp(string beat) => "";

    /// <summary>Take the item <paramref name="id"/> lying by a body away. False when none lies there.</summary>
    public virtual bool TakeBodyItem(StringName id) => false;

    /// <summary>The lever or sigil on the wall beside board tile <paramref name="tile"/>, or null.</summary>
    public virtual Node3D? WallPropBy(Vector2I tile) => null;

    /// <summary>The chest on board tile <paramref name="tile"/>, or the lever, sigil or body by it, or null.</summary>
    public virtual Node3D? ThingAt(Vector2I tile) => null;

    /// <summary>The room detail a screen names on board tile <paramref name="tile"/>, or null.</summary>
    public virtual Node3D? DetailAt(Vector2I tile) => null;

    /// <summary>The ladder, steps or hatch on board tile <paramref name="tile"/>, or null.</summary>
    public virtual Node3D? ClimbAt(Vector2I tile) => null;

    /// <summary>The item the story spot beat <paramref name="beat"/> takes, or null.</summary>
    public virtual Sprite3D? BodyItemBy(string beat) => null;
}

/// <summary>A light a dressing placed: the board tile (board coordinates; a halo tile may lie
/// outside the board) it sheds light from, and its rule radii.</summary>
public readonly record struct PlacedLight(PF2e.Vector2Int Tile, Ungilded.Props.RuleLight Light);
