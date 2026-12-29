using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Ungilded.Fishing;

public enum FishWater { Shallow, Deep, River }

/// <param name="Reach">Metres a full cast goes.</param>
/// <param name="BarWidth">The bar of the fight, as a share of the track, and <paramref name="BarSpeed"/> the shares a second it moves.</param>
/// <param name="Strength">How fast it tires a fish. 1 is the plain rod.</param>
public sealed record RodData(string Id, float Reach, float BarWidth, float BarSpeed, float Strength);

/// <param name="Endless">It never runs out.</param>
/// <param name="Idle">How it sinks a second while left alone, from 0 at the surface to 1 at the bottom, and <paramref name="Reeled"/> while it
/// comes in. It is only seen: no fish minds the depth.</param>
/// <param name="LikedBy">The fish that take it.</param>
public sealed record LureData(string Id, string Name, float Idle, float Reeled, string[] LikedBy, bool Endless = false);

/// <param name="BankReach">Metres to where the water has to begin.</param>
/// <param name="Nearest">Metres a cast goes at the least.</param>
/// <param name="BarSeconds">How long the power bar takes to fill, and again to empty.</param>
/// <param name="Steer">Metres a second the lure goes to the side in the air.</param>
public sealed record CastData(float BankReach, float Nearest, float BarSeconds, float FlySeconds, float Steer);

/// <param name="Speed">Metres a second the lure comes in, and <paramref name="Steer"/> it goes to the side.</param>
/// <param name="Bank">Metres from the leader's bank at which it is in.</param>
public sealed record LureMove(float Speed, float Steer, float Bank);

/// <summary>The fish that swim near the party.</summary>
/// <param name="Near">Metres from the leader at which they come up, and <paramref name="Gone"/> at which they are taken away.</param>
/// <param name="EmptySeconds">How long the place of a fish that was caught stays empty.</param>
/// <param name="Stays">Seconds one stays, least and most.</param>
/// <param name="Comes">Metres a second it swims to a lure, and <paramref name="Takes"/> the metres at which it is there.</param>
/// <param name="BodyLength">Metres a shadow is long at the least, and <paramref name="BodyPerMetre"/> more for each metre of the fish.</param>
public sealed record ShoalData(int Count, float Near, float Gone, float EverySeconds, float EmptySeconds, float[] Stays, float Swim, float Comes, float Takes,
    float Flee, float FleeSeconds, float Turn, float BodyLength, float BodyPerMetre);

/// <param name="Near">What draws the fish there: dock, reeds, lilies, mouth or deep.</param>
/// <param name="Reach">Metres round it they swim in.</param>
public sealed record HomeData(string Near, float X, float Y, float Reach);

/// <param name="River">Where the water of the map runs, as x, y, width and depth in its squares.</param>
/// <param name="Closed">Water no cast lands on, such as where a boat lies.</param>
/// <param name="Homes">Where the fish swim. Without any they swim wherever there is water.</param>
public sealed record WatersData(IReadOnlyList<float[]>? River = null, IReadOnlyList<float[]>? Closed = null, IReadOnlyList<HomeData>? Homes = null);

/// <param name="Hours">When it swims, as pairs of minutes of the day.</param>
/// <param name="Common">How often it comes, beside the others of the same water.</param>
/// <param name="Pull">How hard it pulls, from 1.</param>
/// <param name="Length">Centimetres, least and most.</param>
/// <param name="Notice">Metres at which it notices a lure it likes.</param>
/// <param name="Bite">Seconds beside the lure before it takes it.</param>
/// <param name="Near">What it stays near, if it can.</param>
/// <param name="Shade">How dark its shadow is.</param>
/// <param name="Girth">Half the width of its shadow, as a share of the length.</param>
public sealed record FishData(string Id, string Name, FishWater[] Where, int[][] Hours, int Common, int Pull, int[] Length, float Notice, float Bite, string[] Near, float Shade, float Girth)
{
    public bool Swims(FishWater water, int minute) => Where.Contains(water) && Hours.Any(span => minute >= span[0] && minute < span[1]);
}

/// <summary>Every number of fishing, read from one JSON file.</summary>
/// <param name="DeepFrom">Water at least this many squares from any land is deep.</param>
/// <param name="Waters">What is known of the water of a map, by screen.</param>
public sealed record FishingData(IReadOnlyList<RodData> Rods, IReadOnlyList<LureData> Lures, CastData Cast, LureMove LureMove, ShoalData Shoal, FightData Fight,
    int DeepFrom, IReadOnlyDictionary<string, WatersData> Waters, IReadOnlyList<FishData> Fish)
{
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase, Converters = { new JsonStringEnumConverter(JsonNamingPolicy.CamelCase) } };

    public static T Read<T>(string json) where T : class => JsonSerializer.Deserialize<T>(json, Json) ?? throw new JsonException($"The {typeof(T).Name} is empty.");

    public RodData? Rod(string? item) => Rods.FirstOrDefault(rod => rod.Id == item);

    public bool IsRiver(string screen, float x, float y) => Waters.GetValueOrDefault(screen)?.River is { } parts && Covers(parts, x, y);

    public bool IsClosed(string screen, float x, float y) => Waters.GetValueOrDefault(screen)?.Closed is { } parts && Covers(parts, x, y);

    /// <summary>How many times as common a fish is at a thing it stays near.</summary>
    private const int AtHome = 4;

    /// <summary>A fish that swims there at that minute, or null when none does.</summary>
    /// <param name="near">What is there, if anything.</param>
    public FishData? Pick(FishWater water, int minute, Random random, string near = "")
    {
        var there = Fish.Where(f => f.Swims(water, minute)).ToArray();
        int left = random.Next(Math.Max(1, there.Sum(Share)));
        return there.FirstOrDefault(f => (left -= Share(f)) < 0);

        int Share(FishData fish) => fish.Common * (fish.Near.Contains(near) ? AtHome : 1);
    }

    public static float Between(float[] span, Random random) => span[0] + (span[1] - span[0]) * random.NextSingle();

    private static bool Covers(IReadOnlyList<float[]> parts, float x, float y)
    {
        foreach (var part in parts)
            if (x >= part[0] && y >= part[1] && x < part[0] + part[2] && y < part[1] + part[3]) return true;
        return false;
    }
}
