using System.Collections.Generic;
using System.Linq;
using PF2e.Grid;
using PF2e.MapGen;
using PF2e.MapGen.Biomes;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Content;

/// <summary>
/// A fight the heroes are not meant to win: enemies keep coming until a hero drops or one of them bites or grabs the
/// Friend, and the story goes on from there. Which spot starts it is the beat's own Trigger, so the fight can move to another place whole.
/// Plain data, no Godot types.
/// </summary>
public sealed record WaveFight
{
    public required string Id { get; init; }

    /// <summary>The number an Encounter beat calls it by.</summary>
    public required int Encounter { get; init; }

    public required string CreatureId { get; init; }

    /// <summary>Makes one of them for a team.</summary>
    public required System.Func<string, int, PF2e.Core.PF2eCharacter> Maker { get; init; }

    /// <summary>The Strike a <see cref="Biter"/> uses on the Friend. The fight ends as one hits, before any damage.</summary>
    public string BiteStrike { get; init; } = "";

    /// <summary>The Strike the others use on the Friend.</summary>
    public string OtherStrike { get; init; } = "";

    /// <summary>The music of the fight, a score of the sound bank.</summary>
    public string Music { get; init; } = "battle";

    /// <summary>Where the enemies stand at the start.</summary>
    public required IReadOnlyList<PF2eVec> Start { get; init; }

    /// <summary>Where new ones come in, taken in turn; a taken tile gives the nearest open one.</summary>
    public required IReadOnlyList<PF2eVec> Entries { get; init; }

    /// <summary>How many come in as each round after the first starts.</summary>
    public int EachRound { get; init; } = 2;

    /// <summary>With fewer than this standing as any turn starts, more come in at once, so the fight can't be won.</summary>
    public int KeepStanding { get; init; } = 3;

    /// <summary>No more come in while this many stand.</summary>
    public int MostStanding { get; init; } = 9;

    /// <summary>What stops the fight, the moment it happens.</summary>
    public bool EndsWhenPlayerFalls { get; init; } = true;
    public bool EndsWhenFriendFalls { get; init; } = true;
    public bool EndsWhenFriendGrabbed { get; init; } = true;

    /// <summary>The share of the enemies that go for the Friend. Each one draws anew every round, and otherwise goes for the Player.</summary>
    public float FriendPull { get; init; } = 0.35f;

    /// <summary>What is added for one that is nearer to the Friend than to the Player, and for a <see cref="Biter"/>.</summary>
    public float NearerPull { get; init; } = 0.2f;
    public float BiterPull { get; init; } = 0.6f;

    /// <summary>For this many rounds the enemies leave the Friend alone and go for the Player. 0 lets them at him from the start.</summary>
    public int FriendSafeRounds { get; init; }

    /// <summary>At most this many go for the Friend at once.</summary>
    public int RoundFriend { get; init; } = 3;

    /// <summary>The creature whose sprite an enemy of <see cref="Start"/> wears instead of its own, by its place in that list.</summary>
    public IReadOnlyDictionary<int, string> StartArt { get; init; } = new Dictionary<int, string>();

    /// <summary>The creatures whose sprites the later enemies wear. Empty: each wears its own.</summary>
    public IReadOnlyList<string> Looks { get; init; } = System.Array.Empty<string>();

    /// <summary>The one sprite whose wearers may bite the Friend. One of them always stands. Empty: anyone may.</summary>
    public string Biter { get; init; } = "";

    /// <summary>The sprite of the one who starts at number <paramref name="n"/>, from 0. Empty: its own.</summary>
    public string ArtOf(int n) => StartArt.GetValueOrDefault(n, "");

    /// <summary>The sprite of a newcomer: the biter's if none of those stands, or else the one the fewest wear, and of
    /// those one that nobody within two squares of <paramref name="at"/> wears.</summary>
    public string NextLook(IReadOnlyCollection<(string Art, PF2eVec At)> standing, PF2eVec at)
    {
        if (Biter.Length > 0 && standing.All(s => s.Art != Biter)) return Biter;
        return Looks.Count == 0 ? "" : Looks.MinBy(look => 2 * standing.Count(s => s.Art == look)
            + (standing.Any(s => s.Art == look && System.Math.Abs(s.At.x - at.x) <= 2 && System.Math.Abs(s.At.y - at.y) <= 2) ? 1 : 0))!;
    }

    /// <summary>The tile of the walked map that the board's tile (0, 0) lies on.</summary>
    public PF2eVec MapOffset { get; init; }

    /// <summary>The middle of a board tile on that map, in metres.</summary>
    public (float X, float Z) OnMap(PF2eVec tile) => (tile.x + MapOffset.x + 0.5f, tile.y + MapOffset.y + 0.5f);

    /// <summary>The board: "#" a tree, "." grass, "," a path.</summary>
    public required IReadOnlyList<string> Ground { get; init; }
    public required PF2eVec Player { get; init; }
    public required PF2eVec Friend { get; init; }
    public string BiomeId { get; init; } = "forest";
    public string LookId { get; init; } = "";
    public int Seed { get; init; } = 1;

    /// <summary>The same fight with the first enemies where the talk before it left them, by their place in <see cref="Start"/>: metres on
    /// the map. Each takes the nearest open tile.</summary>
    public WaveFight From(IReadOnlyDictionary<int, (float X, float Z)> places)
    {
        if (places.Count == 0) return this;
        var taken = new HashSet<PF2eVec> { Player, Friend };
        var start = new List<PF2eVec>();
        for (int i = 0; i < Start.Count; i++)
        {
            var (x, z) = places.TryGetValue(i, out var at) ? at : OnMap(Start[i]);
            var tile = Open().Where(t => !taken.Contains(t)).MinBy(t => { var (tx, tz) = OnMap(t); return (tx - x) * (tx - x) + (tz - z) * (tz - z); });
            taken.Add(tile);
            start.Add(tile);
        }
        return this with { Start = start };
    }

    private IEnumerable<PF2eVec> Open() =>
        from y in Enumerable.Range(0, Ground.Count) from x in Enumerable.Range(0, Ground[y].Length) where Ground[y][x] != '#' select new PF2eVec(x, y);

    /// <summary>A fresh board with the first enemies on it.</summary>
    public PrologueBattle Battle()
    {
        var anchors = new Dictionary<string, PF2eVec> { [PrologueBattle.PlayerAnchor] = Player, [PrologueBattle.FriendAnchor] = Friend };
        for (int i = 0; i < Start.Count; i++) anchors[Anchor(i)] = Start[i];
        return new PrologueBattle
        {
            Id = Id,
            Layout = Layout(),
            BiomeId = BiomeId,
            LookId = LookId,
            Anchors = anchors,
            Maker = Maker,
            Enemies = Start.Select((_, i) => new PrologueSpawn(Anchor(i), CreatureId, ArtName: ArtOf(i))).ToList(),
        };
    }

    private static string Anchor(int n) => $"first_{n + 1}";

    private MapLayout Layout()
    {
        var biome = MapGenRegistry.GetBiome(BiomeId);
        var layout = new MapLayout { Name = Id, Seed = Seed, DeploymentZones = System.Array.Empty<DeploymentZoneData>() };
        layout.Initialize(Ground[0].Length, Ground.Count);
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                bool tree = Ground[y][x] == '#';
                layout.SetTile(x, y, tree ? TileRole.Wall : TileRole.Ground);
                layout.SetSurface(x, y, tree ? biome.DefaultWallSurface : Ground[y][x] == ',' ? SurfaceType.Dirt : biome.DefaultGroundSurface);
                layout.SetCornerHeights(x, y, TileCornerHeights.Flat(tree ? biome.WallHeight : 0));
            }
        return layout;
    }
}
