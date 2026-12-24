using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.RuleEvents.Features;
using PF2e.RuleEvents.Features.Spells.Auras;
using PF2e.Spellcasting.Zones;
using PF2e.Conditions;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Films a lasting aura on the board: standing, walking with its creature, and going when the creature falls.
/// Args: --hd-vfx-test --monster=slug --spell=name --aura=kind (the look's id in aura_looks.tres), optional --cast=spell,feet for a
/// spell's aura on the first hero, --ally=slug for a second monster, --start for an aura the monster has to start, --use=ability for one that an ability lights, --gap, --day, --map=biome for a generated map's
/// ground, --unseen for a monster no hero has noticed.</summary>
public partial class SpellVfxRange
{
    private const int AuraStands = 150, AuraWalks = 60, AuraFades = 70;

    /// <summary>Put the same creatures on a generated map, at its own starting squares.</summary>
    private static CombatSetup GroundFrom(CombatSetup setup, DataManager data)
    {
        if (Option("map") is not { } biome) return setup;
        var map = HarnessEncounter.Build(data, 2, true, biome, int.Parse(Option("map-seed") ?? "16"), 8081)!;
        return setup with
        {
            Layout = map.Layout, Halo = map.Halo, BiomeId = map.BiomeId, MapKey = map.MapKey, AmbientLight = map.AmbientLight,
            Party = setup.Party.Zip(map.Party, (mine, there) => (mine.Unit, there.Pos)).ToList(),
            Enemies = setup.Enemies.Zip(map.Enemies, (mine, there) => (mine.Unit, Flag("near") ? Near(map, map.Party[0].Pos) : there.Pos)).ToList(),
        };
    }

    /// <summary>Open floor three squares from the party, in its sight on the maps used here.</summary>
    private static PF2eVec Near(CombatSetup map, PF2eVec party)
        => Enumerable.Range(0, map.GridWidth).SelectMany(x => Enumerable.Range(0, map.GridHeight).Select(y => new PF2eVec(x, y)))
            .Where(tile => map.Layout!.IsWalkable(tile.x, tile.y) && map.Party.All(hero => hero.Pos != tile))
            .OrderBy(tile => System.Math.Abs(new Vector2(tile.x - party.x, tile.y - party.y).Length() - 3f)).First();

    /// <summary>Films a light coming on in the dark and checks that its lamp reaches as far as the rules' light.
    /// Args: --hd-vfx-test --spell=name --light=light (a Light cantrip), torch (the hero's own) , wings (Angelic Wings), field (Radiant Field), aura (Reaper's Lantern) or monster (with --monster and, to start it, --use=ability), --no-torch (the party puts its torches out first), --no-lamps (for a before picture).</summary>
    private async Task RunLight(string name, string kind)
    {
        Start("fenwick");
        var session = _combat!.Session!;
        BeginCaptureCamera();
        GetNode<CanvasLayer>("Controls").Hide();
        _combat.GetNode<CanvasLayer>("%HUD").Hide();
        for (int frame = 0; frame < 600 && !_combat.IsPlayerTurn && session.RoundNumber == 0; frame++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        var who = kind == "monster" ? session.Team2[0] : session.Team1[0];
        var token = _combat.UnitVisual(who)!;
        RangeCamera.GlobalPosition = token.Position + (CaptureEye - CaptureLookAt);
        RangeCamera.LookAt(token.Position);
        RangeCamera.Fov = 44;
        var lamps = _combat.RuleViews!.Lights!;
        if (Flag("no-lamps")) lamps.Hide();
        if (Flag("no-torch")) session.Run(() => { foreach (var hero in session.Team1) foreach (var item in CarriedLights.Held(hero).ToList()) item.Light.SetLit(false); });
        await Film(name, 0, 30);
        int lampsBefore = lamps.LampCount;
        double before = await FrameCost();
        var beside = new PF2eVec(who.GridPosition.x + 1, who.GridPosition.y);
        var unlit = session.LightAt(beside);
        foreach (var light in session.Lighting!.AllSources())
            GD.Print($"  before: {light.Name} {light.BrightRadiusFeet}/{light.DimRadiusFeet} ft at {light.Position}, carried by {light.Carrier?.Name}, lit {light.Lit}");
        GD.Print($"  {who.Name} at {who.GridPosition}, held lights {string.Join(", ", session.Lighting.Bearers.Select(bearer => bearer.Name))}");
        if (kind == "light") session.Run(() => PF2e.Spellcasting.Zones.Light.SpellLights.Create(who, "light", "Light", 1, 20, new PF2eVec(who.GridPosition.x, who.GridPosition.y), who));
        else if (kind == "wings") session.Run(() => { if (PF2e.Spellcasting.Effects.SpellEffectCatalog.TryCreate("angelic-wings", 3, out var wings)) PF2e.Spellcasting.Effects.SpellEffects.Apply(wings, who, who, 3); });
        else if (kind == "field") session.Run(() => session.SpellZones!.Registry.Create(PF2e.Spellcasting.Zones.Light.LightZones.RadiantField(),
            new SpellZonePlacement { Shape = SpellZoneShapeKind.Burst, Origin = new PF2eVec(who.GridPosition.x + 2, who.GridPosition.y), SizeFeet = 20 }, who));
        else if (kind == "aura") session.Run(() => SpellAuras.Create(new SpellAuraRequest
        {
            Definition = new SpellAuraDefinition { Key = "reapers-lantern", Name = "Reaper's Lantern", SizeFeet = 10, Light = SpellZoneLightKind.Bright, DimLightRadiusMultiple = 2, Disposition = SpellZoneDisposition.Harmful },
            Caster = who, Registry = session.SpellZones!.Registry, Rank = 2, DC = 15, UseSpellDuration = false, SaveOnStart = false,
        }));
        else if (Option("stand-in") is { } feet) session.Run(() => session.Lighting!.Add(new LightSource
            { Name = "Baleful Glow", BrightRadiusFeet = int.Parse(feet), DimRadiusFeet = 2 * int.Parse(feet), Carrier = who, Tile = who.GridPosition, Lit = true }));
        if (Option("use") is { } use) await session.Run(() => who.Features!.GetAllGrantedActions().First(action => action.ActionId == use).ExecuteWithResultAsync(who));
        await Film(name, 30, 150);
        GD.Print($"  {name}: the frame costs {before:0.00} ms before the light and {await FrameCost():0.00} ms with it");
        var lit = lamps.Lamps.ToList();
        var sources = (kind == "torch" ? session.Lighting!.AllSources() : session.Lighting!.Sources).Where(source => source.Carrier == who && source.Lit).ToList();
        GD.Print($"  {name}: ambient {session.Lighting.Ambient}, beside {unlit} to {session.LightAt(beside)}; {lampsBefore} lamps before, {lit.Count} after; rules {string.Join(", ", sources.Select(s => $"{s.Name} {s.BrightRadiusFeet}/{s.DimRadiusFeet} ft"))}; lamps {string.Join(", ", lit.Select(l => $"{l.Bright:0.0}/{l.Reach:0.0} m"))}");
        if (kind is "field" or "aura")
        {
            Check($"{name} lights the squares in the rules", unlit == LightLevel.Darkness && session.LightAt(beside) == LightLevel.BrightLight);
            Check($"{name} has one lamp as wide as its squares", lit.Count == 1 && Mathf.Abs(lit[0].Reach - 4.5f) < 1f);
            session.Run(() => { foreach (var zone in session.SpellZones!.Registry.Zones.ToList()) session.SpellZones.Registry.End(zone); });
            await Film(name, 180, 60);
            Check($"{name}'s lamp goes out with it", lamps.LampCount == 0);
            ReleaseCaptureCamera();
            return;
        }
        Check($"{name} lights the squares in the rules", sources.Count > 0 && session.Lighting.Ambient == LightLevel.Darkness
            && session.LightAt(beside) == (sources[0].BrightRadiusFeet > 0 ? LightLevel.BrightLight : LightLevel.DimLight));
        Check($"{name} has a lamp for each light", sources.Count > 0 && lit.Count >= sources.Count
            && sources.All(source => lit.Any(lamp => Mathf.IsEqualApprox(lamp.Reach, BoardLightView.Metres(source.DimRadiusFeet, who.TileWidth)))));
        session.Run(() =>
        {
            if (kind == "torch") foreach (var item in CarriedLights.Held(who).ToList()) item.Light.SetLit(false);
            foreach (var light in PF2e.Spellcasting.Zones.Light.SpellLights.Of(who).ToList()) PF2e.Spellcasting.Zones.Light.SpellLights.End(light);
            if (kind == "monster") foreach (var foe in session.Team2) { foe.Health.ClearTempHP(); foe.Health.SetCurrentHP(0); }
        });
        await Film(name, 180, 60);
        Check($"{name}'s lamp goes out with it", lamps.LampCount == lit.Count - sources.Count);
        ReleaseCaptureCamera();
    }

    /// <summary>The middle time of 40 frames on the processor and the graphics card, milliseconds.</summary>
    private async Task<double> FrameCost()
    {
        var viewport = GetViewport().GetViewportRid();
        RenderingServer.ViewportSetMeasureRenderTime(viewport, true);
        var costs = new System.Collections.Generic.List<double>();
        for (int frame = 0; frame < 45; frame++)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            if (frame >= 5) costs.Add(RenderingServer.ViewportGetMeasuredRenderTimeGpu(viewport) + RenderingServer.ViewportGetMeasuredRenderTimeCpu(viewport));
        }
        costs.Sort();
        return costs[costs.Count / 2];
    }

    private async Task RunAura(string name, string kind)
    {
        Start("fenwick");
        var session = _combat!.Session!;
        BeginCaptureCamera();
        GetNode<CanvasLayer>("Controls").Hide();
        _combat.GetNode<CanvasLayer>("%HUD").Hide();
        bool onHero = Option("cast") != null;
        var centre = onHero ? new Vector3(5.2f, 0.2f, 4.4f) : new Vector3(7.4f, 0.2f, 5.0f);
        RangeCamera.GlobalPosition = centre + (CaptureEye - CaptureLookAt);
        RangeCamera.LookAt(centre);
        RangeCamera.Fov = 40;
        SpellAura? cast = null;
        if (Option("cast")?.Split(',') is { } spell)
            session.Run(() => cast = SpellAuras.Create(new SpellAuraRequest
            {
                Definition = new SpellAuraDefinition { Key = spell[0], Name = spell[0], SizeFeet = int.Parse(spell[1]), Disposition = SpellZoneDisposition.Helpful },
                Caster = session.Team1[0], Registry = session.SpellZones!.Registry, Rank = 1, DC = 15, UseSpellDuration = false, SaveOnStart = false,
            }));
        // An aura the monster has to start, such as Piteous Moan.
        if (Flag("start")) await session.Run(() => session.Team2[0].Features!.ActiveFeatures.OfType<StartedAuraFeature>().First().GrantedActions[0].ExecuteWithResultAsync(session.Team2[0]));
        if (Option("use") is { } use) await session.Run(() => session.Team2[0].Features!.GetAllGrantedActions().First(action => action.ActionId == use).ExecuteWithResultAsync(session.Team2[0]));
        var auras = _combat.RuleViews!.Auras!;
        var who = cast == null ? session.Team2[0] : session.Team1[0];
        var token = _combat.UnitVisual(who)!;
        if (Option("map") != null)
        {
            RangeCamera.GlobalPosition = token.Position + (CaptureEye - CaptureLookAt);
            RangeCamera.LookAt(token.Position);
        }
        if (Flag("unseen"))
        {
            session.Run(() => who.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Undetected)));
            await Film(name, 0, AuraStands);
            Check($"{name} gives nothing away while unseen", auras.FieldCount == 0);
            ReleaseCaptureCamera();
            return;
        }
        await Film(name, 0, AuraStands);
        int before = auras.TilesOf(kind).Count;
        var home = auras.TilesOf(kind).ToHashSet();
        Check($"{name} shows its aura ({before} squares)", before > 0);
        GetTree().CreateTween().TweenProperty(token, "position", token.Position + new Vector3(-2, 0, 1), 0.8);
        await Film(name, AuraStands, AuraWalks);
        Check($"{name}'s aura walks with it", before >= session.Grid!.AllTiles.Count() || !home.SetEquals(auras.TilesOf(kind)));
        session.Run(() =>
        {
            if (cast != null) cast.End();
            // An area laid on the ground outlives the one that laid it.
            else if (kind.StartsWith(Ungilded.Fx.AuraLooks.Zone)) foreach (var zone in session.SpellZones!.Registry.Zones.ToList()) session.SpellZones.Registry.End(zone);
            else foreach (var foe in session.Team2) { foe.Health.ClearTempHP(); foe.Health.SetCurrentHP(0); }
        });
        await Film(name, AuraStands + AuraWalks, AuraFades);
        Check($"{name}'s aura goes when it ends", auras.TilesOf(kind).Count == 0);
        ReleaseCaptureCamera();
    }

    private async Task Film(string name, int from, int ticks)
    {
        bool headless = DisplayServer.GetName().Equals("headless");
        string folder = ProjectSettings.GlobalizePath("res://.godot/hd_live").PathJoin(name);
        DirAccess.MakeDirRecursiveAbsolute(folder);
        for (int tick = from; tick < from + ticks; tick++)
        {
            if (headless) { await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame); continue; }
            await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
            if (tick % 3 != 0) continue;
            var frame = GetViewport().GetTexture().GetImage();
            frame.Convert(Image.Format.Rgba8);
            if (ProjectSettings.GetSetting("rendering/viewport/hdr_2d", false).AsBool()) frame.LinearToSrgb();
            frame.Convert(Image.Format.Rgb8);
            frame.SaveJpg(folder.PathJoin($"{tick / 3:000}.jpg"), 0.94f);
        }
    }
}
