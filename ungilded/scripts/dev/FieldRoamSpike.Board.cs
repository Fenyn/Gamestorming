using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Props;
using Ungilded.Terrain;
using Ungilded.UI;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// The roamer fights' presentation (sewer review round 3, items 5 to 7). Each board's brazier stands
/// free on its own floor tile between the groups and lights the rules from that tile at a torch's
/// 20/40 ft. Through the title's hold the intro camera orbits the pack's centre at
/// <see cref="OrbitCameraRig.IntroOrbitDistanceShare"/> of the tactical distance, looking at it. The
/// title is in the Victory banner's face at 40 px with its top at <see cref="IntroTitleTop"/>, and the
/// New tag is gold text with no pill. The short Victory banner's frame top sits at
/// <see cref="VictoryBanner.FlashFrameTop"/> over a 0.35 dim and shows for its fade, hold and fade.
/// </summary>
public partial class FieldRoamSpike
{
    [Export] public float IntroTitleTop { get; set; } = 190f;
    [Export] public int IntroTitleSize { get; set; } = 40;
    [Export] public Color IntroTagColor { get; set; } = new(0.898039f, 0.768627f, 0.486275f);
    [Export] public float VictoryDim { get; set; } = 0.35f;

    private const string BrazierWhat = "brazier";

    /// <summary>What one fight's board, intro and banner looked like.</summary>
    private sealed class Presentation
    {
        public string Brazier = "";
        public bool BrazierLit, BrazierOnTile, BrazierBetween, BrazierBlocks, BrazierSeenAcross;
        public float Tactical;
        public float? OrbitShare, OrbitAim;
        public bool TitleFace, TagGold;
        public int TitleSize;
        public float? TitleTop;
        public float? FrameTop;
        public float Dim = -1f;
        public ulong FlashFrom, FlashTo;
        public int FlashFrames;
        public int IntroMarkerFrames, FinishMarkerFrames, MarkerLeaks;
        public bool PokedIntro, PokedFinish;
        public string Leak = "";
    }

    private int _popupsChecked;
    private readonly System.Collections.Generic.List<string> _popupOverlaps = new();

    /// <summary>Through the intro and after the result: no turn crystal, no hover frame and no tile
    /// readout, though the spike points at a foe's tile once in each phase as a pointer would.</summary>
    private void NoteMarkers(CombatScene scene, FightWatch watch)
    {
        var look = watch.Look;
        bool intro = scene.IntroPlaying, finished = scene.GetNode<HudSelection>("%HudSelection").Finished;
        if (!intro && !finished) return;
        var session = scene.Session!;
        if (intro ? !look.PokedIntro : !look.PokedFinish)
        {
            if (intro) look.PokedIntro = true;
            else look.PokedFinish = true;
            var tile = session.Team2.Concat(session.Team1).First().GridPosition;
            scene.GetNode<TargetingPresenter>("%TargetingPresenter").Hover(tile);
            scene.GetNode<HudProjector>("%HudProjector").RefreshAfterHover(tile);
        }
        if (intro) look.IntroMarkerFrames++;
        else look.FinishMarkerFrames++;
        bool crystal = session.Team1.Concat(session.Team2).Any(u => scene.UnitVisual(u)?.TurnMarkerShown == true);
        bool hover = scene.GetNode<MoveBandOverlay3D>("%MoveBands").HoverShown;
        bool readout = scene.GetNode<Control>("%TileReadout").Visible;
        if (!crystal && !hover && !readout) return;
        look.MarkerLeaks++;
        look.Leak = $"{(intro ? "intro" : "after the result")}: crystal {crystal}, hover {hover}, readout {readout}";
    }

    /// <summary>Once a floating number has landed, it overlaps no other unit's numbered plate.</summary>
    private async Task CheckPopupClear(DamagePopup3D popup)
    {
        await ToSignal(GetTree().CreateTimer(popup.LandSeconds * popup.Pace + 0.05f), SceneTreeTimer.SignalName.Timeout);
        if (!IsInstanceValid(popup) || _opened?.Scene is not { Session: { } session } scene) return;
        var camera = scene.GetNode<OrbitCameraRig>("%CameraRig").Camera;
        var units = session.Team1.Concat(session.Team2).Select(u => scene.UnitVisual(u)).Where(v => v != null).Select(v => v!).ToList();
        if (units.Count == 0) return;
        var at = popup.GlobalPosition;
        var own = units.OrderBy(u => new Vector2(u.GlobalPosition.X - at.X, u.GlobalPosition.Z - at.Z).Length()).First();
        var rect = PopupPlacement.ScreenRect(popup, at, camera);
        _popupsChecked++;
        if (PopupPlacement.OtherPlates(units, own, camera).Any(p => p.Intersects(rect))) _popupOverlaps.Add($"\"{popup.Text}\" at {rect.Position}");
    }

    /// <summary>The board's brazier: its rule light on its tile at 20/40 ft, its model standing on that
    /// tile, and the tile between the two groups.</summary>
    private void NoteBrazier(FightWatch watch, PrologueBattle battle, CombatScene scene)
    {
        var look = watch.Look;
        var session = scene.Session!;
        look.Tactical = scene.GetNode<OrbitCameraRig>("%CameraRig").ViewDistance;
        if (battle.Braziers.Count == 0) return;
        var tile = battle.Braziers[0];
        var party = session.Team1.Select(u => u.GridPosition).ToList();
        var pack = session.Team2.Select(u => u.GridPosition).ToList();
        float mx = (float)(party.Average(t => t.x) + pack.Average(t => t.x)) / 2f;
        float my = (float)(party.Average(t => t.y) + pack.Average(t => t.y)) / 2f;
        float fromMiddle = new Vector2(tile.x + 0.5f - mx, tile.y + 0.5f - my).Length();
        float between = new Vector2((float)(party.Average(t => t.x) - pack.Average(t => t.x)), (float)(party.Average(t => t.y) - pack.Average(t => t.y))).Length() / 2f;
        look.BrazierBetween = fromMiddle <= Mathf.Max(2.5f, between);

        var dressing = scene.GetNode<TerrainStage>("%TerrainStage").Look?.Dressing as SewerDressing;
        var placed = dressing?.Interactables.FirstOrDefault(i => i.What == BrazierWhat);
        var model = placed?.Node.GetChildren().OfType<Node3D>().FirstOrDefault();
        var stands = model != null ? GridSpace.WorldToGrid(model.GlobalPosition) : new PF2eVec(-1, -1);
        look.BrazierOnTile = placed is { } p && p.Tile == new Vector2I(tile.x, tile.y) && stands == tile;

        // The rules agree with the board data: the tile blocks movement, and a line between its
        // two open neighbours passes over it for sight and effect.
        var square = session.Grid.GetTile(tile);
        look.BrazierBlocks = square is { IsBlocked: true, ProvidesCover: false };
        var rules = new PF2e.Grid.GridSpatialRules(session.Grid);
        look.BrazierSeenAcross = Across(battle.Layout, tile, battle.Braziers) is { } across
            && rules.HasLineOfEffect(across.From, across.To);

        if (session.Lighting is not { } lighting) return;
        session.Run(() =>
        {
            var light = lighting.Sources.FirstOrDefault(s => s.Carrier == null && s.Tile == tile);
            look.BrazierLit = light is { BrightRadiusFeet: 20, DimRadiusFeet: 40 };
            look.Brazier = $"brazier at {tile} ({fromMiddle:0.0} tiles from the middle, model on {stands}, blocks {look.BrazierBlocks}, seen across {look.BrazierSeenAcross}), "
                + (light == null ? "no rule light there" : $"rule light {light.BrightRadiusFeet}/{light.DimRadiusFeet} ft, {Short(lighting.LevelAt(tile))} on its tile");
        });
    }

    /// <summary>Two open tiles on opposite sides of <paramref name="tile"/> (across, down or
    /// diagonal), or null when it has no such pair.</summary>
    private static (PF2eVec From, PF2eVec To)? Across(PF2e.MapGen.MapLayout layout, PF2eVec tile, System.Collections.Generic.IReadOnlyList<PF2eVec> blocked)
    {
        foreach (var (dx, dy) in new[] { (1, 0), (0, 1), (1, 1), (1, -1) })
        {
            var a = new PF2eVec(tile.x - dx, tile.y - dy);
            var b = new PF2eVec(tile.x + dx, tile.y + dy);
            bool open(PF2eVec t) => layout.IsInBounds(t.x, t.y) && layout.IsWalkable(t.x, t.y) && !blocked.Contains(t);
            if (open(a) && open(b)) return (a, b);
        }
        return null;
    }

    /// <summary>One intro frame: the title's face, size, top and tag, and at the shot time in the
    /// title's hold the camera's distance from the pack's centre and its aim.</summary>
    private void NoteIntro(CombatScene scene, FightWatch watch)
    {
        var look = watch.Look;
        var list = scene.GetNode<Container>("%FoeTitle");
        if (look.TitleTop == null && list.GetChildren().OfType<IntroFoeView>().FirstOrDefault() is { } first)
        {
            var name = first.GetNode<Label>("%Name");
            var tag = first.GetNode<Label>("%NewText");
            var banner = scene.GetNode<Control>("%VictoryBanner").GetNode<Label>("%ResultLabel");
            look.TitleTop = list.GetGlobalRect().Position.Y;
            look.TitleSize = name.GetThemeFontSize("font_size");
            look.TitleFace = name.GetThemeFont("font") == banner.GetThemeFont("font");
            look.TagGold = tag.GetThemeColor("font_color").IsEqualApprox(IntroTagColor) && tag.GetParent() is not PanelContainer;
        }
        if (look.OrbitShare != null || _introClock < IntroShotSeconds) return;
        var rig = scene.GetNode<OrbitCameraRig>("%CameraRig");
        var foes = scene.Session!.Team2.Select(u => scene.UnitVisual(u)).Where(v => v != null).Select(v => v!.GlobalPosition).ToList();
        if (foes.Count == 0 || look.Tactical <= 0f) return;
        var centre = foes.Aggregate(Vector3.Zero, (sum, at) => sum + at) / foes.Count + Vector3.Up * rig.IntroOrbitHeight;
        var camera = rig.Camera.GlobalTransform;
        look.OrbitShare = camera.Origin.DistanceTo(centre) / look.Tactical;
        look.OrbitAim = Mathf.RadToDeg((-camera.Basis.Z).AngleTo(centre - camera.Origin));
    }

    /// <summary>One frame of the short Victory banner: its frame's top once laid out, the dim, and how
    /// long it shows.</summary>
    private void NoteVictory(CombatScene scene, FightWatch watch)
    {
        var look = watch.Look;
        if (!scene.VictoryFlashShowing)
        {
            if (look.FlashFrames > 0 && look.FlashTo == 0) look.FlashTo = Time.GetTicksMsec();
            return;
        }
        if (look.FlashFrames++ == 0) look.FlashFrom = Time.GetTicksMsec();
        if (look.FlashFrames == 3)
        {
            var banner = scene.GetNode<Control>("%VictoryBanner");
            look.FrameTop = banner.GetNode<Control>("%Frame").GetGlobalRect().Position.Y;
            look.Dim = (ThemeDB.GetProjectTheme()?.GetStylebox("panel", "ResultDim") as StyleBoxFlat)?.BgColor.A ?? -1f;
        }
    }

    private void CheckPresentation()
    {
        foreach (var w in _fightWatches)
            GD.Print($"[FieldRoam] presentation {w.Fight}#{w.Attempt}: {w.Look.Brazier}; orbit {w.Look.OrbitShare:0.00} of {w.Look.Tactical:0.0} m, aim {w.Look.OrbitAim:0.0} deg; "
                + $"title top {w.Look.TitleTop}, {w.Look.TitleSize} px, face {w.Look.TitleFace}, tag {w.Look.TagGold}; banner top {w.Look.FrameTop}, dim {w.Look.Dim:0.00}, {(w.Look.FlashTo - w.Look.FlashFrom) / 1000f:0.00} s");
        var roamers = _fightWatches.Where(w => w.Look.Tactical > 0f).ToList();
        Check($"roamer board: each brazier stands on its own tile between the groups and lights the rules there at 20/40 ft ({roamers.Count} boards)",
            roamers.Count >= 3 && roamers.All(w => w.Look.BrazierLit && w.Look.BrazierOnTile && w.Look.BrazierBetween));
        Check($"roamer board: each brazier's tile blocks movement, and sight and effect pass over it ({roamers.Count} boards)",
            roamers.All(w => w.Look.BrazierBlocks && w.Look.BrazierSeenAcross));
        var leaks = _fightWatches.Where(w => w.Look.MarkerLeaks > 0).Select(w => $"{w.Fight}#{w.Attempt} {w.Look.MarkerLeaks} frames, {w.Look.Leak}");
        Check($"markers: no turn crystal, active ring, unit outline, hover frame or tile readout through the intro and after the result ({_fightWatches.Sum(w => w.Look.IntroMarkerFrames)} intro and {_fightWatches.Sum(w => w.Look.FinishMarkerFrames)} after-result frames; {string.Join("; ", leaks)})",
            _fightWatches.All(w => w.Look.IntroMarkerFrames > 0 && w.Look.MarkerLeaks == 0) && _fightWatches.Any(w => w.Look.FinishMarkerFrames > 0));
        Check($"floating numbers: none of {_popupsChecked} overlaps another unit's numbered plate ({string.Join(", ", _popupOverlaps)})",
            _popupsChecked > 0 && _popupOverlaps.Count == 0);
        Check($"intro: through the title's hold the camera orbits the pack's centre at {OrbitShareText(roamers)} of the tactical distance and looks at it",
            roamers.All(w => w.Look.OrbitShare is { } share && Mathf.Abs(share - IntroOrbitShare(w)) <= 0.03f && w.Look.OrbitAim is < 1.5f));
        Check($"intro: the title is in the Victory banner's face at {IntroTitleSize} px with its top at y {IntroTitleTop:0}, the New tag gold text with no pill",
            roamers.All(w => w.Look.TitleFace && w.Look.TitleSize == IntroTitleSize && w.Look.TitleTop is { } top && Mathf.Abs(top - IntroTitleTop) <= 1f && w.Look.TagGold));
        var flashes = _fightWatches.Where(w => w.Look.FrameTop != null).ToList();
        var banner = _opened?.Scene?.GetNode<VictoryBanner>("%VictoryBanner");
        double shown = banner == null ? 0 : banner.RevealSeconds + banner.FlashHoldSeconds + banner.FlashFadeSeconds;
        // A rendered run saves the banner's shot while it shows, and the stall stretches its time.
        Check($"victory: the short banner's frame top is at y {banner?.FlashFrameTop} over a {VictoryDim:0.00} dim and shows {shown:0.0} s{(Headless ? "" : " (time checked headless)")} ({string.Join(", ", flashes.Select(w => $"{w.Look.FrameTop:0} px, {w.Look.Dim:0.00}, {(w.Look.FlashTo - w.Look.FlashFrom) / 1000f:0.00} s"))})",
            banner != null && flashes.Count >= 1 && flashes.All(w => Mathf.Abs(w.Look.FrameTop!.Value - banner.FlashFrameTop) <= 1f
                && Mathf.IsEqualApprox(w.Look.Dim, VictoryDim)
                && (!Headless || Mathf.Abs((w.Look.FlashTo - w.Look.FlashFrom) / 1000f - (float)shown) <= 0.15f)));
    }

    private float IntroOrbitShare(FightWatch _) => _opened?.Scene?.GetNode<OrbitCameraRig>("%CameraRig").IntroOrbitDistanceShare ?? -1f;

    private static string OrbitShareText(System.Collections.Generic.IEnumerable<FightWatch> watches)
        => string.Join(", ", watches.Select(w => $"{w.Look.OrbitShare:0.00}"));
}
