using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Data;

/// <summary>What the player's own hero holds, as drawings: the motion they fight with, the main weapon and the thing in the other hand.</summary>
/// <param name="Off">Empty for an open hand. A lantern or a torch is not drawn here, <see cref="Ungilded.Combat.HandLantern"/> hangs it on the hand.</param>
/// <param name="Gone">Motion and drawing of the weapon that just left the empty hand. The throw still shows it until it flies.</param>
public sealed record OwnHeroHold(string Motion, string Drawing, string Off, string Gone = "")
{
    /// <summary>What the pictures show until the hero has gear.</summary>
    public const string StartWeapon = "longsword";
}

/// <summary>How one fight picture is put together: four pieces of the body from back to front, three cells for the place of the head, whether the
/// weapon is behind the head, and the pixel a light in the free hand hangs from.</summary>
public readonly record struct OwnHeroPose(int[] Pieces, int[] Head, bool WeaponBehind, int HandX, int HandY);

/// <summary>How long each picture of a clip stays up, in hundredths of a second, and the zero-based picture of its hit, throw or load.</summary>
public sealed record OwnHeroClip(int[] Times, int Contact);

/// <summary>The weapons of the player's own hero. weapons.json has the motion and the drawing of each weapon and can grow by hand,
/// arms.json has the pictures. tools/art/own_hero/export_arms.py packs them.</summary>
public sealed class OwnHeroArms
{
    public const string Shield = "shield";
    /// <summary>Starts the names of the throw pictures.</summary>
    public const string Throw = "throw_";
    private const string Empty = "-empty", RestFrame = "rest_1", ThrowFrame = Throw + "1", ReloadFrame = "reload_1", OneHand = "one", Closed = "_shield", Open = "_open", Behind = "shield/";

    private readonly Dictionary<string, string[]> _weapons, _groups;
    private readonly string[] _bare;
    private readonly Dictionary<string, string> _off, _stances;
    private readonly string _offOther;
    private readonly Dictionary<string, int> _order;
    private readonly Dictionary<string, Dictionary<string, OwnHeroPose>> _pictures;

    /// <summary>Attack pictures with the free hand behind the body.</summary>
    public int[] HandBehind { get; }
    private readonly Dictionary<string, int[]> _shots, _throws;
    /// <summary>Drawings that also exist without a bolt.</summary>
    private readonly string[] _empty;
    /// <summary>Clips of this hero that Aldric does not have, by name.</summary>
    public IReadOnlyDictionary<string, OwnHeroClip> Clips { get; }

    /// <summary>How long each casting picture stays up, in hundredths of a second, and the picture that lets the spell go.</summary>
    public int[] CastTimes { get; }
    public int CastRelease { get; }
    private readonly Dictionary<string, int[][]> _castHands;

    public OwnHeroArms(Godot.Collections.Dictionary table, Godot.Collections.Dictionary art)
    {
        (_weapons, _groups, _bare) = (Rows(table["weapons"]), Rows(table["groups"]), Words(table["bare"]));
        (_off, _offOther, _stances) = (Pairs(table["off"]), table["offOther"].AsString(), Pairs(art["stances"]));
        _order = Words(art["order"]).Select((frame, n) => (frame, n)).ToDictionary(pair => pair.frame, pair => pair.n);
        _pictures = art["pictures"].AsGodotDictionary().ToDictionary(set => set.Key.AsString(),
            set => set.Value.AsGodotDictionary().ToDictionary(pair => pair.Key.AsString(), pair => Pose(Numbers(pair.Value))));
        HandBehind = Numbers(art["behind"]);
        (_shots, _throws, _empty) = (Places(art["release"]), Places(art["thrown"]), Words(art["empty"]));
        Clips = art["clips"].AsGodotDictionary().ToDictionary(pair => pair.Key.AsString(), pair => pair.Value.AsGodotDictionary())
            .ToDictionary(pair => pair.Key, pair => new OwnHeroClip(Numbers(pair.Value["times"]), pair.Value["contact"].AsInt32()));
        var cast = art["cast"].AsGodotDictionary();
        (CastTimes, CastRelease) = (Numbers(cast["times"]), cast["release"].AsInt32());
        _castHands = cast["hands"].AsGodotDictionary().ToDictionary(pair => pair.Key.AsString(), pair => pair.Value.AsGodotArray().Select(Numbers).ToArray());

        static Dictionary<string, int[]> Places(Godot.Variant data) => data.AsGodotDictionary().ToDictionary(pair => pair.Key.AsString(), pair => Numbers(pair.Value));
        static OwnHeroPose Pose(int[] n) => new(n[..4], n[4..7], n[7] == 1, n[8], n[9]);
    }

    public bool Shows(string frame) => _order.ContainsKey(frame);
    /// <summary>The cell of what the hands hold. With a shield the weapon hand casts, so those pictures have cells of their own.</summary>
    public int Cell(OwnHeroHold hold, string frame) => hold.Off == Shield && _order.TryGetValue(Behind + frame, out int cell) ? cell : _order[frame];
    /// <summary>The pixels where a spell's light gathers and where the spell leaves.</summary>
    public (int[] Gather, int[] Leave) CastHand(OwnHeroHold hold) => (_castHands[Stance(hold)][0], _castHands[Stance(hold)][1]);
    /// <summary>The pixel an arrow or a bolt leaves from, or null for a weapon that does not shoot.</summary>
    public int[]? Release(OwnHeroHold hold) => _shots.GetValueOrDefault(hold.Motion);
    /// <summary>The pixel a thrown weapon leaves from, or null when both hands are on the weapon.</summary>
    public int[]? ThrowRelease(OwnHeroHold hold) => Has(hold, ThrowFrame) ? _throws[Stance(hold)] : null;
    public bool Reloads(OwnHeroHold hold) => Has(hold, ReloadFrame);

    private bool Has(OwnHeroHold hold, string frame) => _pictures[hold.Motion + Side(hold)].ContainsKey(frame) || _pictures[Stance(hold)].ContainsKey(frame);

    /// <param name="weapon">Weapon id, empty for none.</param>
    /// <param name="group">Its weapon group, for a weapon the table does not have.</param>
    /// <param name="off">Weapon id in the other hand, <see cref="Shield"/> or empty.</param>
    /// <param name="busy">The other hand holds anything, a light too.</param>
    /// <param name="loaded">False while the weapon waits for a bolt.</param>
    public OwnHeroHold Hold(string weapon, string group, string off, bool busy, bool loaded)
    {
        string[] row = weapon.Length == 0 ? _bare : _weapons.GetValueOrDefault(weapon) ?? _groups.GetValueOrDefault(group) ?? _bare;
        string motion = busy && row.Length > 2 ? row[2] : row[0];
        bool free = _stances[motion] == OneHand;
        string drawing = loaded || !_empty.Contains(row[1]) ? row[1] : row[1] + Empty;
        return new(motion, drawing, !free || off.Length == 0 ? "" : off == Shield ? Shield : _off.GetValueOrDefault(off, _offOther));
    }

    public OwnHeroPose Pose(OwnHeroHold hold, string frame)
        => _pictures[hold.Motion + Side(hold)].TryGetValue(frame, out var strike) || _pictures[Stance(hold)].TryGetValue(frame, out strike) ? strike : _pictures[Stance(hold)][RestFrame];

    private string Side(OwnHeroHold hold) => _stances[hold.Motion] != OneHand ? "" : hold.Off == Shield ? Closed : Open;
    private string Stance(OwnHeroHold hold) => _stances[hold.Motion] + Side(hold);

    private static Dictionary<string, string[]> Rows(Godot.Variant data) => data.AsGodotDictionary().ToDictionary(pair => pair.Key.AsString(), pair => Words(pair.Value));
    private static Dictionary<string, string> Pairs(Godot.Variant data) => data.AsGodotDictionary().ToDictionary(pair => pair.Key.AsString(), pair => pair.Value.AsString());
    private static int[] Numbers(Godot.Variant list) => list.AsGodotArray().Select(n => n.AsInt32()).ToArray();
    private static string[] Words(Godot.Variant list) => list.AsGodotArray().Select(word => word.AsString()).ToArray();
}
