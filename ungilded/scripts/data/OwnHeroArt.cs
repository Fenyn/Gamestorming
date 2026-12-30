using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;

namespace Ungilded.Data;

/// <summary>The sprites of the hero the player makes, joined from drawn parts in the colors they chose. A new look repaints the same textures, so
/// everything that shows the hero changes with it and nothing is painted while the hero moves. tools/art/own_hero/export_parts.py packs the parts.</summary>
public static class OwnHeroArt
{
    private const string Heroes = "res://assets/sprites/heroes/", Parts = Heroes + "own/";
    /// <summary>The clips, timings and sizes come from Aldric's, whose body the parts are drawn on.</summary>
    private const string Model = Heroes + "player_v3", FarmModel = Heroes + "player_farm";

    public const string Folder = Heroes + "own", FarmFolder = Heroes + "own_farm";

    private static readonly Dictionary<string, EnemySpriteDefinition> Definitions = new();
    private static readonly Dictionary<string, SlotSheet> Sheets = new();
    private static OwnHeroParts? _parts;
    /// <summary>In what they wear out on trips, at work on the farm, and walking on the homestead in their outfit.</summary>
    private static OwnHeroPages? _body, _farm, _yard;
    private static OwnHeroArmors? _armors;
    private static OwnHeroArmor _armor = OwnHeroArmor.None;
    private static IReadOnlyDictionary<string, string> _look = OwnHeroLook.Default;
    private static OwnHeroArms? _arms;
    private static OwnHeroHold? _hold;
    private static (string Weapon, string Group, string Off, bool Busy, bool Loaded) _held;
    /// <summary>The hold is the one from before the hero has gear.</summary>
    private static bool _early;
    /// <summary>The clip of a spell, and the start of the names of its pictures. Aldric has none.</summary>
    private const string CastClip = "cast", KickClip = "kick", ThrowClip = "throw", ReloadClip = "reload", RunClip = "run_ready", ModelRun = "run_side", Punch = "punch";
    private const double HundredthsPerSecond = 100;
    /// <summary>The names of sheets start with these.</summary>
    public const string BodySheet = "body_", ArmsSheet = "arms_", ArmsAt = ArmsSheet + "at";
    private const string Arrow = "res://scenes/fx/thrown_arrow.tscn", Thrown = "res://scenes/fx/own/thrown_", Bolt = Thrown + "bolt.tscn", BowMotion = "shoot";

    public static bool Owns(string folder) => folder is Folder or FarmFolder;

    /// <summary>Start to load what <see cref="Definition"/> needs.</summary>
    public static void Request(string folder) => EnemySpriteMap.Request(folder == FarmFolder ? FarmModel : Model);
    public static bool IsReady(string folder) => EnemySpriteMap.IsReady(folder == FarmFolder ? FarmModel : Model);

    /// <summary>Put a look on the hero, by part and option. A part that is not there has its default.</summary>
    public static void Wear(IReadOnlyDictionary<string, string> look)
    {
        _look = OwnHeroLook.Complete(look);
        _body?.Paint(_look, _hold, _armor);
        _farm?.Paint(_look);
        _yard?.Paint(_look);
        Forget();
    }

    /// <summary>Put armor on the hero for fights and expeditions, over their outfit. The homestead shows the outfit.</summary>
    /// <param name="armor">Armor id, empty for none.</param>
    /// <param name="baseArmor">The id of the plain armor it is made from, or its shown name, for one the table does not have.</param>
    /// <param name="category">Its category, for an armor with neither.</param>
    public static void Armor(string armor, string baseArmor, string category)
    {
        _armors ??= new OwnHeroArmors(Data("armors"));
        var worn = _armors.Of(armor, baseArmor, category);
        if (worn == _armor) return;
        _armor = worn;
        _body?.Paint(_look, _hold, _armor);
        Forget();
    }

    /// <summary>Let go of the sheets of every outfit and armor but the ones shown.</summary>
    private static void Forget()
    {
        string outfit = _look[OwnHeroLook.Outfit], shown = _armor.Look.Length > 0 ? _armor.Look : outfit;
        string[] keep = [$"{BodySheet}{outfit}", $"{BodySheet}{shown}", $"{ArmsSheet}{shown}", ArmsAt];
        foreach (string name in Sheets.Keys.Where(name => (name.StartsWith(BodySheet) || name.StartsWith(ArmsSheet)) && !keep.Contains(name)).ToArray()) Sheets.Remove(name);
    }

    /// <summary>Put things in the hero's hands, by weapon id. The fight pictures are painted again when that changes what they show.</summary>
    /// <param name="group">The weapon's group, for a weapon with no drawing of its own.</param>
    /// <param name="off">A weapon id, <see cref="OwnHeroArms.Shield"/> or empty.</param>
    /// <param name="busy">The other hand holds something, a light too.</param>
    /// <param name="loaded">False while the weapon waits for a bolt.</param>
    public static void Hold(string weapon, string group, string off, bool busy, bool loaded = true)
    {
        var held = (weapon, group, off, busy, loaded);
        if (_hold != null && held == _held) return;
        _held = held;
        _arms ??= new OwnHeroArms(Data("weapons"), Data("arms"));
        var hold = _arms.Hold(weapon, group, off, busy, loaded);
        // The rules take a thrown weapon out of the hand before the throw is on screen.
        if (weapon.Length == 0 && _hold != null && !_early) hold = hold with { Gone = _hold.Gone.Length > 0 ? _hold.Gone : _hold.Motion == Punch ? "" : $"{_hold.Motion}_{_hold.Drawing}" };
        _early = false;
        if (hold == _hold) return;
        _hold = hold;
        _body?.Paint(_look, _hold, _armor);
        foreach (var art in Definitions.Values) Grip(art);
    }

    private static Godot.Collections.Dictionary Data(string name) => GD.Load<Json>($"{Parts}{name}.json").Data.AsGodotDictionary();

    /// <summary>Where the free hand is in every fight picture, and the arrow of a bow.</summary>
    private static void Grip(EnemySpriteDefinition art)
    {
        if (_arms == null || _hold == null || _body == null || art.Frames is not { } frames) return;
        var hands = art.HandPixels.Duplicate();
        foreach (string clip in frames.GetAnimationNames())
        {
            var names = Enumerable.Range(0, frames.GetFrameCount(clip)).Select(n => _body.FrameOf(frames.GetFrameTexture(clip, n))).ToArray();
            if (names.All(name => name != null && _arms.Shows(name)))
                hands[clip] = names.Select(name => _arms.Pose(_hold, name!)).Select(pose => new Vector2(pose.HandX, pose.HandY)).ToArray();
        }
        art.HandPixels = hands;
        art.HandBehindPictures = new() { [art.AttackAnimation] = _arms.Release(_hold) != null ? [] : _arms.HandBehind };
        var (gather, leave) = _arms.CastHand(_hold);
        var clips = new Godot.Collections.Array<EnemyActionClip>
        {
            new() { Keys = [EnemyActionClip.Cast], Animation = CastClip, ImpactFrame = _arms.CastRelease, GatherPixel = new(gather[0], gather[1]), ReleasePixel = new(leave[0], leave[1]) },
        };
        var hurl = _arms.ThrowRelease(_hold) is { } hand ? new Vector2I(hand[0], hand[1]) : (Vector2I?)null;
        int release = _arms.Clips[ThrowClip].Contact;
        if (_arms.Release(_hold) is { } shot)
            clips.Add(new()
            {
                Keys = [EnemyActionClip.AnyRanged], Animation = art.AttackAnimation, ImpactFrame = art.AttackImpactFrame,
                Projectile = GD.Load<PackedScene>(_hold.Motion == BowMotion ? Arrow : Bolt), ReleasePixel = new(shot[0], shot[1]),
            });
        else if (hurl is { } from && new[] { _hold.Drawing, _hold.Gone.Split('_')[^1] }.Select(drawing => $"{Thrown}{drawing}.tscn").FirstOrDefault(path => ResourceLoader.Exists(path)) is { } flies)
            clips.Add(new() { Keys = [EnemyActionClip.AnyRanged], Animation = ThrowClip, ImpactFrame = release, Projectile = GD.Load<PackedScene>(flies), ReleasePixel = from });
        if (_hold.Motion == Punch)
            clips.Add(new() { Keys = [EnemyActionClip.AnyMelee], Animation = art.AttackAnimation, Alternate = KickClip, ImpactFrame = art.AttackImpactFrame });
        if (_arms.Reloads(_hold))
            clips.Add(new() { Keys = [EnemyActionClip.Reload], Animation = ReloadClip, ImpactFrame = _arms.Clips[ReloadClip].Contact });
        art.ActionClips = clips;
        (art.ThrowAnimation, art.ThrowReleaseFrame, art.ThrowReleasePixel) = _hold.Motion == Punch && _hold.Gone.Length == 0 && hurl is { } bomb ? (ThrowClip, release, bomb) : ("", 0, Vector2I.Zero);
    }

    public static EnemySpriteDefinition? Definition(string folder)
    {
        if (Definitions.TryGetValue(folder, out var made)) return made;
        if (EnemySpriteMap.Definition(Model) is not { Frames: { } } model) return null;
        _parts ??= new OwnHeroParts(Data("art"));
        if (_hold == null)
        {
            Hold(OwnHeroHold.StartWeapon, "", OwnHeroArms.Shield, true);
            _early = true;
        }
        _body ??= new OwnHeroPages(_parts, _parts.Body, Folder) { Arms = _arms };
        _body.Paint(_look, _hold, _armor);
        var farm = folder == FarmFolder ? EnemySpriteMap.Definition(FarmModel) : null;
        if (farm != null)
        {
            _farm ??= new OwnHeroPages(_parts, _parts.Farm, FarmFolder);
            _farm.Paint(_look);
            _yard ??= new OwnHeroPages(_parts, _parts.Body.Without(_arms!.Shows), FarmFolder + "/walk");
            _yard.Paint(_look);
        }
        var art = (EnemySpriteDefinition)(farm ?? model).Duplicate();
        art.Frames = Clips(model.Frames, farm?.Frames);
        art.PortraitRect = _parts.Figure;
        Grip(art);
        art.TakeOverPath(EnemySpriteMap.DefinitionPath(folder));
        return Definitions[folder] = art;
    }

    /// <summary>The model's clips and those only <paramref name="more"/> has, with this hero's pictures.</summary>
    private static SpriteFrames Clips(SpriteFrames model, SpriteFrames? more)
    {
        var frames = new SpriteFrames();
        frames.RemoveAnimation("default");
        foreach (var source in new[] { model, more }.OfType<SpriteFrames>())
            foreach (string clip in source.GetAnimationNames())
            {
                if (frames.HasAnimation(clip)) continue;
                frames.AddAnimation(clip);
                frames.SetAnimationLoop(clip, source.GetAnimationLoop(clip));
                frames.SetAnimationSpeed(clip, source.GetAnimationSpeed(clip));
                for (int n = 0; n < source.GetFrameCount(clip); n++)
                {
                    string file = source.GetFrameTexture(clip, n).ResourcePath.GetFile().GetBaseName();
                    frames.AddFrame(clip, (source != model ? _farm! : more != null && !_arms!.Shows(file) ? _yard! : _body!).Texture(file), source.GetFrameDuration(clip, n));
                }
            }
        foreach (var (clip, times) in _arms!.Clips.Select(pair => (pair.Key, pair.Value.Times)).Append((CastClip, _arms.CastTimes)))
        {
            frames.AddAnimation(clip);
            frames.SetAnimationLoop(clip, false);
            frames.SetAnimationSpeed(clip, HundredthsPerSecond);
            for (int n = 0; n < times.Length; n++) frames.AddFrame(clip, _body!.Texture($"{clip}_{n + 1}"), times[n]);
        }
        // The legs are those of the model's run, so the pictures change with it.
        frames.AddAnimation(RunClip);
        frames.SetAnimationLoop(RunClip, true);
        frames.SetAnimationSpeed(RunClip, model.GetAnimationSpeed(ModelRun));
        for (int n = 0; n < model.GetFrameCount(ModelRun); n++) frames.AddFrame(RunClip, _body!.Texture($"{RunClip}_{n + 1}"), model.GetFrameDuration(ModelRun, n));
        return frames;
    }

    public static SlotSheet Sheet(string name, int cellWidth, int cellHeight)
    {
        if (Sheets.TryGetValue(name, out var sheet)) return sheet;
        var image = GD.Load<Image>($"{Parts}{name}.png");
        return Sheets[name] = new(image.GetData(), image.GetWidth(), cellWidth, cellHeight);
    }
}

/// <summary>Textures for one set of the hero's pictures, painted in a look.</summary>
public sealed class OwnHeroPages
{
    private readonly OwnHeroParts _parts;
    private readonly OwnHeroSet _set;
    private readonly (ImageTexture Color, ImageTexture Normal)[] _pages;
    private readonly string?[] _fightFrames;
    private string _painted = "";
    private OwnHeroHold? _held;

    /// <summary>Fight pictures are put together from these, so that the hero shows what they hold. Null for pictures with tools drawn in.</summary>
    public OwnHeroArms? Arms { get; init; }

    public OwnHeroPages(OwnHeroParts parts, OwnHeroSet set, string folder)
    {
        (_parts, _set) = (parts, set);
        _pages = set.Pictures.Select((picture, n) => (Page(picture, $"{folder}/{n}.png"), Page(picture, $"{folder}/{n}{SpriteNormalPages.Suffix}.png"))).ToArray();
        foreach (var (color, normal) in _pages) SpriteNormalPages.Hold(color, normal);
        _fightFrames = new string?[_pages.Length];
        foreach (var (frame, n) in set.Frames) _fightFrames[n] = frame;
    }

    /// <summary>The frame a texture of these pages is, or null.</summary>
    public string? FrameOf(Texture2D texture)
    {
        int n = Array.FindIndex(_pages, page => page.Color == texture);
        return n < 0 ? null : _fightFrames[n];
    }

    public ImageTexture Texture(string frame) => _pages[_set.Frames[frame]].Color;

    /// <param name="armor">Worn over the outfit. Null shows the outfit.</param>
    public void Paint(IReadOnlyDictionary<string, string> look, OwnHeroHold? hold = null, OwnHeroArmor? armor = null)
    {
        armor ??= OwnHeroArmor.None;
        string clothes = armor.Look.Length > 0 ? armor.Look : look[OwnHeroLook.Outfit];
        string wanted = string.Join(',', OwnHeroLook.Default.Keys.Select(part => part == OwnHeroLook.Outfit ? clothes : look[part]).Append(armor.Material));
        bool everything = wanted != _painted;
        if (!everything && (Arms == null || hold == _held)) return;
        (_painted, _held) = (wanted, hold);
        var (body, at, heads) = (OwnHeroArt.Sheet($"{_set.Name}_{clothes}", _parts.Width, _set.Height), OwnHeroArt.Sheet(_set.HeadAt, _parts.Width, _set.Height),
            OwnHeroArt.Sheet($"heads_{look[OwnHeroLook.Hair]}", _parts.HeadWidth, _parts.HeadHeight));
        var colors = _parts.Colors(look, armor.Colors);
        bool hat = look[OwnHeroLook.Headwear].Length > 0;
        var painter = new OwnHeroPainter(_parts.Width, _parts.Hangs, _parts.SideView);
        var fight = Arms != null && hold != null ? new FightSheets(this, clothes, hold) : null;
        int[] pages = Enumerable.Range(0, _pages.Length).Where(n => everything || Fights(n)).ToArray();
        var painted = new (byte[] Color, byte[] Normal)[pages.Length];
        Parallel.For(0, pages.Length, i =>
        {
            int n = pages[i];
            var picture = _set.Pictures[n];
            int head = _parts.Head(picture, look);
            painted[i] = fight != null && Fights(n) ? fight.Paint(painter, picture, _fightFrames[n]!, heads, head, hat, colors)
                : painter.Paint(picture, body, at, heads, head, hat, colors);
        });
        for (int i = 0; i < pages.Length; i++)
        {
            Put(_pages[pages[i]].Color, _set.Pictures[pages[i]], painted[i].Color);
            Put(_pages[pages[i]].Normal, _set.Pictures[pages[i]], painted[i].Normal);
        }
    }

    private bool Fights(int page) => _fightFrames[page] is { } frame && Arms?.Shows(frame) == true;

    /// <summary>The sheets of one outfit or armor and what the hands hold.</summary>
    private sealed class FightSheets(OwnHeroPages pages, string clothes, OwnHeroHold hold)
    {
        private readonly SlotSheet _body = pages.Sheet(OwnHeroArt.ArmsSheet + clothes), _at = pages.Sheet(OwnHeroArt.ArmsAt), _main = pages.Sheet($"hold_{hold.Motion}_{hold.Drawing}");
        private readonly SlotSheet? _gone = hold.Gone.Length > 0 ? pages.Sheet($"hold_{hold.Gone}") : null;
        private readonly SlotSheet? _off = hold.Off.Length > 0 ? pages.Sheet($"off_{hold.Motion}_{hold.Off}") : null;

        public (byte[] Color, byte[] Normal) Paint(OwnHeroPainter painter, OwnHeroPicture picture, string frame, SlotSheet heads, int head, bool hat, byte[] colors)
        {
            var pose = pages.Arms!.Pose(hold, frame);
            int cell = pages.Arms.Cell(hold, frame);
            var main = _gone != null && frame.StartsWith(OwnHeroArms.Throw) ? _gone : _main;
            var layers = new List<(SlotSheet, int)> { (_body, pose.Pieces[0]) };
            if (_off != null) layers.Add((_off, cell));
            layers.Add((_body, pose.Pieces[1]));
            if (pose.WeaponBehind) layers.Add((main, cell));
            int headAfter = layers.Count;
            layers.Add((_body, pose.Pieces[2]));
            if (!pose.WeaponBehind) layers.Add((main, cell));
            layers.Add((_body, pose.Pieces[3]));
            return painter.Paint(picture, layers, headAfter, _at, pose.Head, heads, head, hat, colors);
        }
    }

    private SlotSheet Sheet(string name) => OwnHeroArt.Sheet(name, _parts.Width, _set.Height);

    private ImageTexture Page(OwnHeroPicture picture, string path)
    {
        var page = ImageTexture.CreateFromImage(Image.CreateEmpty(_parts.Width, picture.Rows, false, Image.Format.Rgba8));
        page.TakeOverPath(path);
        return page;
    }

    private void Put(ImageTexture page, OwnHeroPicture picture, byte[] pixels)
        => page.Update(Image.CreateFromData(_parts.Width, picture.Rows, false, Image.Format.Rgba8, pixels));
}

/// <summary>Pictures whose bodies are on the sheets <paramref name="Name"/>_outfit, in cells of <paramref name="Height"/> rows.</summary>
/// <param name="Frames">The picture each frame of the model's clips becomes, by the name of its file.</param>
public sealed record OwnHeroSet(string Name, string HeadAt, int Height, OwnHeroPicture[] Pictures, Dictionary<string, int> Frames)
{
    /// <summary>The same set with the pictures of some frames left out.</summary>
    public OwnHeroSet Without(Func<string, bool> leftOut)
    {
        var frames = Frames.Where(frame => !leftOut(frame.Key)).ToArray();
        int[] kept = frames.Select(frame => frame.Value).Distinct().ToArray();
        return this with { Pictures = kept.Select(n => Pictures[n]).ToArray(), Frames = frames.ToDictionary(frame => frame.Key, frame => Array.IndexOf(kept, frame.Value)) };
    }
}

/// <summary>What art.json says: the pictures, the order of the heads and the colors.</summary>
public sealed class OwnHeroParts
{
    private const int Slots = 256;

    private readonly Godot.Collections.Dictionary _data;
    private readonly string[] _faces, _beards, _hats;

    public int Width { get; }
    public int HeadWidth { get; }
    public int HeadHeight { get; }
    /// <summary>The first row of a head whose hair hangs in front of the arm.</summary>
    public int Hangs { get; }
    public int SideView { get; }
    public Rect2I Figure { get; }
    /// <summary>Standing, walking and fighting.</summary>
    public OwnHeroSet Body { get; }
    /// <summary>Farm tools and fishing.</summary>
    public OwnHeroSet Farm { get; }

    public OwnHeroParts(Godot.Collections.Dictionary data)
    {
        _data = data;
        int[] size = Numbers(data["size"]), head = Numbers(data["head"]), figure = Numbers(data["figure"]);
        (Width, HeadWidth, HeadHeight, Hangs) = (size[0], head[0], head[1], data["hangs"].AsInt32());
        SideView = Array.IndexOf(Words(data["views"]), "side");
        Figure = new(figure[0], figure[1], figure[2], figure[3]);
        (_faces, _beards, _hats) = (Words(data["faces"]), Words(data["beards"]), Words(data["hats"]));
        Body = Set("body", "head_at", size[1], "pictures", "frames");
        Farm = Set("farm", "farm_at", data["farmHeight"].AsInt32(), "farmPictures", "farmFrames");

        OwnHeroSet Set(string name, string headAt, int height, string pictures, string frames)
            => new(name, headAt, height, data[pictures].AsGodotArray().Select(Numbers).Select(p => new OwnHeroPicture(p[0], p[1], p[2] == 1, p[3])).ToArray(),
                data[frames].AsGodotDictionary().ToDictionary(pair => pair.Key.AsString(), pair => pair.Value.AsInt32()));
    }

    /// <summary>The cell of a head on the sheet of its hair.</summary>
    public int Head(OwnHeroPicture picture, IReadOnlyDictionary<string, string> look)
    {
        int face = Array.IndexOf(_faces, look[OwnHeroLook.Face]), beard = Array.IndexOf(_beards, look[OwnHeroLook.Beard]), hat = Array.IndexOf(_hats, look[OwnHeroLook.Headwear]);
        return (((picture.View * _faces.Length + face) * _beards.Length + beard) * _hats.Length + hat) * 2 + (picture.Shut ? 1 : 0);
    }

    /// <summary>Red, green and blue for each slot.</summary>
    /// <param name="material">The colors of an armor with no drawing of its own, by first slot.</param>
    public byte[] Colors(IReadOnlyDictionary<string, string> look, Godot.Collections.Dictionary? material = null)
    {
        var colors = new byte[Slots * 3];
        Put(_data["fixed"]);
        foreach (string part in OwnHeroLook.Colors) Put(_data[part].AsGodotDictionary()[look[part]]);
        if (material != null) Put(material);
        return colors;

        void Put(Variant ramps)
        {
            foreach (var (at, ramp) in ramps.AsGodotDictionary())
            {
                int slot = at.AsString().ToInt();
                foreach (string hex in Words(ramp)) Convert.FromHexString(hex).CopyTo(colors, slot++ * 3);
            }
        }
    }

    private static int[] Numbers(Variant list) => list.AsGodotArray().Select(n => n.AsInt32()).ToArray();
    private static string[] Words(Variant list) => list.AsGodotArray().Select(word => word.AsString()).ToArray();
}
