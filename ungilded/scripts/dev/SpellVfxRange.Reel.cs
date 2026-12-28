using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.MapGen;
using PF2e.Spellcasting.Catalog;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Fx;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Films one staged beat of a fight on a generated map, for a highlight reel or to compare two versions of an effect.
/// --hd-vfx-test --spell=none --reel=folder --map= --map-seed= --party=id@x,y;.. --foes=slug@x,y;.. --act=cast:id|skill:id|strike|bomb:id|foe|clash
/// positions are offsets inside an open area of --room=WxH squares.</summary>
public partial class SpellVfxRange
{
    private static float Num(string name, float otherwise) => Option(name) is { } text ? float.Parse(text, CultureInfo.InvariantCulture) : otherwise;
    private static (string Id, PF2eVec At)[] Places(string text) => text.Split(';').Select(item =>
    {
        var halves = item.Split('@'); var at = halves[1].Split(',');
        return (halves[0], new PF2eVec(int.Parse(at[0]), int.Parse(at[1])));
    }).ToArray();

    private static string Act => Option("act") ?? "clash";
    private static string ActId => Act.Contains(':') ? Act[(Act.IndexOf(':') + 1)..] : "";

    private static PF2eCharacter ReelHero(string id, int level)
    {
        var hero = id switch
        {
            "player" => level > 1 ? PresetCharacters.BuildPlayer(level) : PrologueCast.BuildPlayer(),
            "friend" => PrologueCast.BuildFriend(),
            "flick" => PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = id, Bloodline = "elemental", BloodlineChoice = FreeplayBloodlines.Choice("elemental", Option("element")) }, level),
            _ when BulwarkWayfarers.Find(id) is { } spec => PresetCharacters.BuildWayfarer(spec, Math.Min(level, 3)),
            _ => PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = id }, level),
        };
        if (Act.StartsWith("cast:") && hero.Spellcasting is { } casting)
        {
            foreach (var source in casting.Sources) source.CastingType = SpellcastingType.Spontaneous;
            var spell = RangeSpell(ActId);
            if (spell.Spell.IsCantrip) { casting.Cantrips.Clear(); casting.Cantrips.Add(spell); }
            else { casting.LearnSpell(spell); casting.LeveledSpells.Add(spell); }
            casting.IncrementMaxFocusPoints(1);
            casting.RefillSlots();
        }
        if (Act.StartsWith("skill:")) GrantTested(hero, ActId);
        return hero;
    }

    private static ICharacter ReelFoe(DataManager data, string slug)
    {
        if (PrologueBestiary.Find(slug) != null) return PrologueBestiary.Create(slug);
        foreach (string pack in new[] { "pathfinder-monster-core", "pathfinder-bestiary", "pathfinder-monster-core-2", "pathfinder-bestiary-2", "pathfinder-bestiary-3" })
        {
            PF2e.Core.ICharacter? made = null;
            try
            {
                var definition = data.ResolveCreature(new CreatureRef { DisplayName = slug.Replace('-', ' ').Capitalize(), Slug = slug, Pack = pack });
                if (definition != null) made = CreatureFactory.Create(definition, teamId: 2);
            }
            catch (Exception) { }
            if (made != null) return made;
        }
        throw new ArgumentException("no creature " + slug);
    }

    private CombatSetup ReelSetup(DataManager data)
    {
        int level = (int)Num("level", 6);
        var party = Places(Option("party")!).Select(p => ((ICharacter)ReelHero(p.Id, level), p.At)).ToList();
        var foes = Places(Option("foes")!).Select(p => (ReelFoe(data, p.Id), p.At)).ToList();
        var origin = new PF2eVec(2, 2);
        CombatSetup setup;
        if (Option("map") is { } biome)
        {
            var map = HarnessEncounter.Build(data, 2, true, biome, (int)Num("map-seed", 16), 8081)!;
            var room = (Option("room") ?? "9x6").Split('x').Select(int.Parse).ToArray();
            var layout = map.Layout!;
            var open = Enumerable.Range(0, Math.Max(0, layout.Width - room[0] + 1)).SelectMany(x => Enumerable.Range(0, Math.Max(0, layout.Height - room[1] + 1)).Select(y => new PF2eVec(x, y)))
                .Where(o => Enumerable.Range(0, room[0]).All(dx => Enumerable.Range(0, room[1]).All(dy => layout.IsWalkable(o.x + dx, o.y + dy))))
                .OrderBy(o => Math.Abs(o.x + room[0] / 2f - layout.Width / 2f) + Math.Abs(o.y + room[1] / 2f - layout.Height / 2f)).ToList();
            GD.Print($"REEL open areas {open.Count} on {layout.Width}x{layout.Height}");
            if (open.Count == 0) throw new InvalidOperationException("no open area");
            origin = open[0];
            // --patch=Sand@x,y,w,h;Wood@.. lays another floor inside the room.
            foreach (string patch in Option("patch")?.Split(';') ?? Array.Empty<string>())
            {
                var (floor, box) = (Enum.Parse<SurfaceType>(patch.Split('@')[0]), patch.Split('@')[1].Split(',').Select(int.Parse).ToArray());
                for (int x = 0; x < box[2]; x++)
                    for (int y = 0; y < box[3]; y++) layout.SetSurface(origin.x + box[0] + x, origin.y + box[1] + y, floor);
            }
            setup = map with { AmbientLight = Option("ambient") is { } a ? Enum.Parse<LightLevel>(a) : map.AmbientLight, RngSeed = (int)Num("seed", 8081), FixedInitiative = !Flag("rolled") };
            setup.Party.Clear(); setup.Enemies.Clear();
        }
        else setup = new CombatSetup { GridWidth = 14, GridHeight = 11, FixedInitiative = !Flag("rolled"), AmbientLight = LightLevel.BrightLight, RngSeed = (int)Num("seed", 8081), BiomeId = "sewer" };
        PF2eVec At(PF2eVec p) => new(origin.x + p.x, origin.y + p.y);
        foreach (var (hero, at) in party)
        {
            if (!Flag("mortal")) { hero.Health.OverrideMaxHP(Math.Max(300, hero.Health.MaxHP * 4)); hero.Health.SetCurrentHP(hero.Health.MaxHP); }
            if (Act == "foe" && !Flag("awake")) hero.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Stunned), 999);
            setup.Party.Add((hero, At(at)));
        }
        foreach (var (foe, at) in foes)
        {
            if (Flag("fell")) foe.Health.SetCurrentHP(1); else { foe.Health.OverrideMaxHP(Math.Max(200, foe.Health.MaxHP * 3)); foe.Health.SetCurrentHP(foe.Health.MaxHP); }
            if (Act is not ("foe" or "clash")) foe.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Stunned), 999);
            setup.Enemies.Add((foe, At(at)));
        }
        return setup;
    }

    /// <summary>Plays one effect scene by itself where the fight would place it, on a floor cleared of the last one.</summary>
    private void ShowAlone(string family, Node3D popup, UnitVisual3D user, UnitVisual3D struck)
    {
        foreach (var old in popup.GetChildren())
        {
            if (old is StockSpellFx) old.QueueFree();
            else if (old is ThreeMarks marks) foreach (var left in marks.GetChildren()) left.QueueFree();
        }
        foreach (var unit in _combat!.Session!.Team1.Concat(_combat.Session.Team2)) _combat.UnitVisual(unit)?.EndMark();
        var entry = ThreeMarkTable.Entries.GetValueOrDefault(family) ?? new MarkEntry("", MarkSize.Small, MarkShape.One, 0, 0, "", false, false);
        var way = ((struck.Position - user.Position) * new Vector3(1, 0, 1)).Normalized();
        var fx = GD.Load<PackedScene>($"res://scenes/fx/spells/hd/{family}.tscn").Instantiate<StockSpellFx>();
        fx.CastYaw = Mathf.Atan2(way.X, way.Z);
        fx.Position = entry.Shape switch
        {
            MarkShape.Cone or MarkShape.Line => user.Position + way * (entry.Behind + (entry.Behind == 0 ? 0.5f : 0)),
            MarkShape.Disc when entry.FromCreature => user.Position,
            _ => struck.Position,
        };
        fx.GroundPosition = fx.Position;
        fx.User = user.Character.UniqueId;
        popup.AddChild(fx);
        if (fx.Flash.A > 0 && entry.Shape == MarkShape.One) struck.TakeSpell(fx.Flash, fx.FlashSeconds, way * fx.Shove, fx.HoldSeconds, hurt: false);
    }

    private async Task RunReel(string folder)
    {
        Start("fenwick");
        var session = _combat!.Session!;
        session.ReactionPromptHandler = view => { view.Choice.Index = 0; return Task.FromResult(true); };
        BeginCaptureCamera();
        GetNode<CanvasLayer>("Controls").Hide();
        _combat.GetNode<CanvasLayer>("%HUD").Hide();
        if (Act is "foe" or "clash")
            foreach (var hero in session.Team1) { session.SetAutoReactions(hero, true); session.SetAiToggle(hero, true); }
        // Frame the fight.
        var all = session.Team1.Concat(session.Team2).ToArray();
        var centre = all.Aggregate(Vector3.Zero, (sum, who) => sum + _combat.UnitVisual(who)!.GlobalPosition) / all.Length;
        centre += new Vector3(Num("dx", 0), 0.7f + Num("dy", 0), Num("dz", 0));
        float yaw = Mathf.DegToRad(Num("yaw", 43)), pitch = Mathf.DegToRad(Num("pitch", 38)), dist = Num("dist", 15);
        float push = Num("push", 0.94f);
        Vector3 Eye(float far) => centre + new Vector3(Mathf.Sin(yaw) * Mathf.Cos(pitch), Mathf.Sin(pitch), Mathf.Cos(yaw) * Mathf.Cos(pitch)) * far;
        RangeCamera.GlobalPosition = Eye(dist); RangeCamera.LookAt(centre); RangeCamera.Fov = Num("fov", 24);
        RangeCamera.Attributes = new CameraAttributesPractical { DofBlurNearEnabled = false, DofBlurFarEnabled = true, DofBlurFarDistance = dist + 5, DofBlurFarTransition = 5, DofBlurAmount = 0.06f };
        _combat.GetNode<Ungilded.UI.DiceRollPanel>("%DiceRoll").AnimationsEnabled = false;
        _combat.AiActionDelaySeconds = 0.15f;
        _shakeSource = _combat.FindChildren("*", nameof(ShakePivot), true, false).OfType<ShakePivot>().FirstOrDefault();
        DirAccess.MakeDirRecursiveAbsolute(folder);
        int saved = 0;
        var popup = _combat.GetNode<Node3D>("%PopupLayer");
        popup.ChildEnteredTree += node => { if (node is DamagePopup3D && Flag("nopop")) ((Node3D)node).Visible = false; };
        // The same sparks fly every time, so two takes can be laid side by side.
        popup.ChildEnteredTree += node =>
        {
            if (node is not StockSpellFx seeded) return;
            uint seed = 4100;
            foreach (var path in seeded.Emitters.Concat(seeded.TimelineEmitters))
            {
                var emitter = seeded.GetNode<GpuParticles3D>(path);
                emitter.UseFixedSeed = true; emitter.Seed = seed++;
            }
        };
        List<double> gpu = new(), with = new(), without = new();
        var viewport = GetViewport().GetViewportRid();
        RenderingServer.ViewportSetMeasureRenderTime(viewport, true);
        popup.ChildEnteredTree += node => GD.Print($"REEL {saved} {node.GetType().Name} {(node is StockSpellFx fx ? fx.Family : node is DamagePopup3D label ? label.Text : "")}");
        Task<ActionExecutionResult>? run = null;
        var shown = Act.StartsWith("show:") ? ActId.Split(',') : Array.Empty<string>();
        int each = (int)(Num("each", 2.6f) * 60);
        int limit = shown.Length > 0 ? each * shown.Length : (int)(Num("secs", 5) * 60), wait = 0, tick = 0;
        while (Act is not ("foe" or "clash") && !_combat.IsPlayerTurn && wait++ < 600) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        for (int i = 0; i < 40; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        var caster = session.Team1[0];
        var target = Flag("on-ally") ? session.Team1[1] : session.Team2[(int)Num("target", 0)];
        GD.Print($"REEL turn {_combat.IsPlayerTurn} {string.Join(", ", all.Select(who => who.Name + who.GridPosition))}");
        int lead = (int)(Num("lead", 0.3f) * 60);
        var user = Flag("by-foe") ? _combat.UnitVisual(target)! : _combat.UnitVisual(caster)!;
        var struck = Flag("by-foe") ? _combat.UnitVisual(caster)! : _combat.UnitVisual(target)!;
        for (; tick < limit; tick++)
        {
            if (shown.Length > 0 && tick % each == 0) ShowAlone(shown[tick / each], popup, user, struck);
            if (!Flag("plates")) foreach (var node in _combat.FindChildren("*", "", true, false)) if (node is ActiveCrystal or NamePlate3D or WorldHpBar) ((Node3D)node).Visible = false;
            if (tick == lead && shown.Length == 0 && Act is not ("foe" or "clash"))
            {
                using (session.Runtime!.Enter()) for (int roll = 0; roll < 16; roll++) session.Runtime.Random.EnqueueD20((int)Num("d20", Act.StartsWith("cast") ? 5 : 19));
                var actions = session.PlayerActions;
                run = Act.Split(':')[0] switch
                {
                    "cast" when Flag("all") => actions.ExecuteCastTargets(caster, RangeSpell(ActId).SpellId, (int)Num("variant", -1), session.Team2.ToArray()),
                    "cast" => actions.ExecuteCast(caster, RangeSpell(ActId).SpellId, (int)Num("variant", -1), target.GridPosition),
                    "skill" => PlayerActionExecutor.IsSelfSkill(ActId) ? actions.ExecuteSelfSkill(caster, ActId) : actions.ExecuteSkillAction(caster, ActId, target.GridPosition),
                    "bomb" => actions.ExecuteBombThrow(caster, BombActions.IdFor(PF2e.Equipment.AlchemicalItems.AcidFlaskLesser()), target),
                    "charge" => actions.ExecuteSuddenCharge(caster, target),
                    _ => actions.ExecuteStrike(caster, target),
                };
            }
            await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
            RangeCamera.GlobalPosition = Eye(dist * Mathf.Lerp(1f, push, tick / (float)limit)) + (_shakeSource?.Position ?? Vector3.Zero);
            gpu.Add(RenderingServer.ViewportGetMeasuredRenderTimeGpu(viewport));
            // --cost: the marks go on and off every 6 frames, so both halves meet the same load from other programs.
            if (Flag("cost"))
            {
                if (tick % 6 >= 3) (tick / 6 % 2 == 0 ? with : without).Add(gpu[^1]);
                foreach (var marks in popup.GetChildren().OfType<ThreeMarks>()) marks.Visible = (tick + 1) / 6 % 2 == 0;
                continue;
            }
            if (tick % 3 != 0) continue;
            if (shown.Length > 0 && tick % each == 0) { GD.Print($"REEL gpu {gpu.Average():0.00}"); gpu.Clear(); }
            using var frame = GetViewport().GetTexture().GetImage();
            frame.Convert(Image.Format.Rgba8);
            if (ProjectSettings.GetSetting("rendering/viewport/hdr_2d", false).AsBool()) frame.LinearToSrgb();
            frame.Convert(Image.Format.Rgb8);
            frame.SaveJpg(folder.PathJoin($"{saved++:0000}.jpg"), 0.95f);
        }
        if (Flag("cost")) GD.Print($"REEL cost with marks {with.Average():0.00} ms, without {without.Average():0.00} ms, middle frames {with.Order().ElementAt(with.Count / 2):0.00} and {without.Order().ElementAt(without.Count / 2):0.00}");
        GD.Print("REEL gpu ms each 12 ticks: " + string.Join(" ", gpu.Chunk(12).Select(part => part.Average().ToString("0.00", CultureInfo.InvariantCulture))));
        GD.Print("REEL hp " + string.Join(", ", all.Select(who => $"{who.Name} {who.Health.CurrentHP}/{who.Health.MaxHP}")));
        if (run is { IsCompleted: true }) GD.Print($"REEL result {run.Result}");
        ReleaseCaptureCamera();
    }
}
