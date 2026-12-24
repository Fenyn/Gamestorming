using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Carried light check (UNGILDED_SMOKE_TORCH): the second hero is the Friend holding a torch in her
/// off hand instead of her scripted lantern. The encounter start lights the torch, the token shows the
/// torch sprite, and the rules light her space from it. On her turn she walks next to a rat with the Move
/// command, picks "Strike (Torch)" from the Attack menu and hovers the rat, so the forecast is the one the
/// menu shows. A magical darkness on the rat's square then gives the honest flat check case. Rendered runs
/// save each forecast, the board and a close crop.
/// </summary>
public partial class CombatSmokeSpike
{
    private static bool TorchRun => OS.GetEnvironment("UNGILDED_SMOKE_TORCH").Length > 0;

    /// <summary>Swap the second hero for the Friend with a torch in her free hand.</summary>
    private void PrepareTorch(CombatSetup setup)
    {
        if (!TorchRun || setup.Party.Count < 2) return;
        var friend = PrologueCast.BuildFriend();
        var torch = LightItems.Create(LightItems.TorchId);
        Check("the Friend takes a torch in her free hand", CarriedLights.PlaceInHand(friend, torch));
        setup.Party[1] = (friend, setup.Party[1].Item2);
    }

    private async Task CheckTorch(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var friend = session.Team1.FirstOrDefault(c => c.Id == PrologueCast.FriendId);
        Check("the torch bearer is on the board", friend != null);
        if (friend == null) return;
        var torch = CarriedLights.HeldLights(friend).FirstOrDefault();
        Check("the encounter start lit the held torch", torch?.Light.Shedding == true);
        var token = scene.UnitVisual(friend);
        var lantern = token?.GetNodeOrNull<HandLantern>("%Lantern");
        Check("the token shows the torch sprite", lantern?.Shown == "torch");
        Check("the scripted lantern stays off while she holds a light item", lantern?.IsCarried == false);
        Check("the torch lights her space", session.LightAt(friend.GridPosition) == PF2e.Data.LightLevel.BrightLight);

        string directory = OS.GetEnvironment("UNGILDED_SHOT_DIRECTORY");
        bool capture = !Headless && path.Length > 0;
        if (directory.Length > 0 && path.Length > 0) path = directory.PathJoin(path.GetFile());
        string Shot(string suffix) => path.GetBaseDir().PathJoin(path.GetFile().GetBaseName() + suffix + ".png");

        // The first hero's opening-Strike forecast (Sudden Charge, Vicious Swing...), through the menu.
        if (!ReferenceEquals(session.CurrentActor, friend))
        {
            var first = session.CurrentActor!;
            await WaitFor(() => ReferenceEquals(scene.Controller?.ActingCreature, first) && scene.Controller?.Busy == false);
            await CaptureChargeFlank(scene, capture ? Shot("_charge_flank") : "");
            await CaptureOpeningStrike(scene, capture ? Shot("_opening") : "");
            await CaptureSkirmishSquare(scene, capture ? Shot("_skirmish") : "");
        }

        if (!await ReachTurnOf(scene, friend)) return;
        var rat = await WalkNextToRat(scene, friend);
        if (rat == null || torch is not WeaponInstance) return;

        var controller = scene.Controller!;
        var entry = session.PlayerActions.GetSkillEntries(friend)
            .FirstOrDefault(e => PlayerActionExecutor.IsWeaponStrike(e.ActionId) && e.Name == "Strike (Torch)");
        Check("the Attack menu offers a Strike with the off-hand torch", entry != null);
        if (entry == null) return;

        var torchPreview = await AimAndHover(scene, entry.ActionId, rat);
        Check($"picking Strike (Torch) aims a Strike ({controller.Mode})", controller.Mode == PlayerTurnMode.SelectingStrike);
        Check($"hovering {rat.Name} shows the torch forecast ({ForecastProbe.Describe(torchPreview)})",
            torchPreview != null && torchPreview.Action == "Torch" && torchPreview.TargetId == rat.UniqueId);
        if (torchPreview == null) return;
        var torchMods = ForecastProbe.Mods(torchPreview);
        Check($"the torch forecast's ledger lists the improvised penalty ({string.Join(", ", ForecastProbe.ModTexts(torchMods))})",
            torchMods.Any(m => m.Label == "Improvised" && m.Value == LightItems.ImprovisedAttackPenalty));
        var torchParts = ForecastProbe.PartTexts(torchPreview);
        Check($"the torch forecast's damage parts list the lit torch's fire ({string.Join(", ", torchParts)})",
            torchParts.Contains("Torch +1 fire"));
        Check($"the lit rat needs no flat check ({session.LightAt(rat.GridPosition)})",
            torchPreview.Warnings.All(w => w.Kind != WarningKind.FlatCheck));
        if (capture) await SaveForecast(Shot("_preview"), "torch");

        // Magical darkness on the rat's square: the torch cannot light it, so the Friend cannot see the rat.
        var lighting = session.Lighting;
        Check("the encounter has lighting", lighting != null);
        if (lighting != null)
        {
            var darkness = lighting.Add(new DarknessArea { Name = "Darkness", RadiusFeet = 0, Center = rat.GridPosition });
            scene.ClearHover();
            scene.HoverTile(rat.GridPosition);
            var dark = _lastForecast;
            var (dc, reason) = session.Query(() => (StrikeResolver.GetTargetingFlatCheckDC(friend, rat, out string why), why));
            Check($"the darkened rat stands in darkness while the Friend stays lit ({session.LightAt(rat.GridPosition)}, {session.LightAt(friend.GridPosition)})",
                session.LightAt(rat.GridPosition) == PF2e.Data.LightLevel.Darkness && session.LightAt(friend.GridPosition) == PF2e.Data.LightLevel.BrightLight);
            var flat = dark?.Warnings.FirstOrDefault(w => w.Kind == WarningKind.FlatCheck);
            Check($"the forecast adds the flat check the Strike rolls ({flat?.Text}; DC {dc} {reason})",
                dc > 0 && flat != null && flat.Text.Contains($"DC {dc}") && flat.Hover.Length > 0
                && dark!.Deciding?.Ledger.FlatCheck?.Tag == flat.Text);
            CheckHoverAgrees(scene, rat, dark);
            await CheckHiddenTag(scene, rat);
            if (capture) await SaveForecast(Shot("_concealed"), "darkness");
            lighting.Remove(darkness);
        }
        controller.Cancel();

        if (capture && SkillActions.ResolveOwnedAction(friend, "demoralize") != null)
        {
            var skill = await AimAndHover(scene, "demoralize", rat);
            Check($"the Friend's Demoralize forecast's ledger lists its modifiers ({string.Join(", ", ForecastProbe.ModTexts(ForecastProbe.Mods(skill)))})",
                ForecastProbe.Mods(skill).Count > 0);
            if (skill != null) await SaveForecast(Shot("_skill"), "demoralize");
            controller.Cancel();
        }
        scene.ClearHover();

        // Finish the order the forecast was for: the click Strikes the rat with the torch.
        int before = friend.Actions?.TotalActionsRemaining ?? 0;
        controller.BeginSkill(entry.ActionId);
        controller.TileClicked(rat.GridPosition);
        await WaitFor(() => !controller.Busy && (friend.Actions?.TotalActionsRemaining ?? 0) < before);
        Check($"clicking the rat Strikes it with the torch ({before} -> {friend.Actions?.TotalActionsRemaining} actions)",
            (friend.Actions?.TotalActionsRemaining ?? 0) == before - 1);
        GD.Print($"[CombatSmoke] {rat.Name} after the torch Strikes: HP {rat.Health?.CurrentHP}");

        if (!capture || token == null) return;
        await WaitSeconds(SettleSeconds);
        Check("the torch capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
        SaveTorchCloseUp(token, Shot("_close"));
    }

    /// <summary>The forecast target, the hovered token's tag and the target card name the same creature.
    /// Prints every enemy token so a capture with a hidden foe can be read.</summary>
    private void CheckHoverAgrees(CombatScene scene, ICharacter target, Forecast? forecast)
    {
        var session = scene.Session!;
        foreach (var enemy in session.Team2)
        {
            var visual = scene.UnitVisual(enemy);
            GD.Print($"[CombatSmoke] enemy {enemy.Name} at ({enemy.GridPosition.x},{enemy.GridPosition.y}) tag '{visual?.TimelineNumberText}' presence {visual?.Presence}");
        }
        string letter = session.Letters.LetterFor(target);
        string tag = scene.UnitVisual(target)?.TimelineNumberText ?? "";
        var card = scene.TargetCard;
        Check($"the forecast names the hovered creature ({forecast?.Target} vs {target.Name})",
            forecast?.Target == target.Name && forecast.TargetId == target.UniqueId);
        Check($"the hovered token's tag carries its letter ('{tag}' vs {letter})", letter.Length > 0 && tag.EndsWith(letter));
        Check($"the target card names the hovered creature ({card.LetterText} {card.NameText} vs {target.Name})",
            card.LetterText == letter && $"{card.NameText} {card.LetterText}" == target.Name);
    }

    /// <summary>A hovered foe the party cannot see keeps its marker: the square shows the foe's tag, and the
    /// marker under the pointer is the bright one.</summary>
    private async Task CheckHiddenTag(CombatScene scene, ICharacter target)
    {
        var visual = scene.UnitVisual(target);
        await WaitSeconds(scene.RuleViews?.TokenRefreshSeconds ?? 0.5f);
        if (visual?.Presence != TokenPresence.SquareOnly)
        {
            GD.Print($"[CombatSmoke] {target.Name} is {visual?.Presence}; no hidden marker to check");
            return;
        }
        string letter = scene.Session!.Letters.LetterFor(target);
        Check($"the hidden square shows {target.Name}'s tag ('{visual.HiddenTagText}')",
            letter.Length > 0 && visual.HiddenTagText.EndsWith(letter));
        Check("the hovered hidden square is marked as hovered", scene.RuleViews?.HoveredHiddenSquares > 0);
    }

    private Forecast? _lastForecast;

    /// <summary>Pick <paramref name="actionId"/> from the menu, then hover <paramref name="target"/>. Returns the
    /// forecast the menu shows for it.</summary>
    private async Task<Forecast?> AimAndHover(CombatScene scene, string actionId, ICharacter target)
    {
        var controller = scene.Controller!;
        controller.AttackPreviewChanged -= NoteForecast;
        controller.AttackPreviewChanged += NoteForecast;
        _lastForecast = null;
        controller.BeginSkill(actionId);
        await WaitSeconds(PollSeconds);
        scene.HoverTile(target.GridPosition);
        await WaitSeconds(PollSeconds);
        GD.Print($"[CombatSmoke] {actionId}: mode {controller.Mode}, busy {controller.Busy}, actor {controller.ActingCreature?.Name}, forecast {_lastForecast != null}");
        return _lastForecast;
    }

    private void NoteForecast(Forecast? preview) => _lastForecast = preview;

    private async Task SaveForecast(string file, string label)
    {
        await WaitSeconds(SettleSeconds);
        Check($"the {label} forecast capture saved", SaveViewportCapture(file, ShotSize) == Error.Ok);
    }

    /// <summary>End hero turns until <paramref name="unit"/> acts. False when its turn does not come.</summary>
    private async Task<bool> ReachTurnOf(CombatScene scene, ICharacter unit)
    {
        var session = scene.Session!;
        await WaitFor(() =>
        {
            if (!scene.IsPlayerTurn || !session.PlayerTurnActive || scene.Controller?.Busy == true) return false;
            if (ReferenceEquals(session.CurrentActor, unit)) return ReferenceEquals(scene.Controller?.ActingCreature, unit);
            session.RequestEndPlayerTurn();
            return false;
        });
        bool reached = ReferenceEquals(scene.Controller?.ActingCreature, unit);
        Check($"{unit.Name} is the active unit", reached);
        return reached;
    }

    /// <summary>Walk <paramref name="unit"/> next to the nearest living rat with the Move command, keeping an
    /// action for the Strike. Returns the adjacent rat, or null.</summary>
    private async Task<ICharacter?> WalkNextToRat(CombatScene scene, ICharacter unit)
    {
        var session = scene.Session!;
        var exec = session.PlayerActions;
        ICharacter? Adjacent() => session.Query(() => session.Team2.FirstOrDefault(r => r.Health?.IsAlive == true
            && AreaCalculator.GetPF2eDistance(unit.GridPosition, unit.TileWidth, r.GridPosition, r.TileWidth) == 1));
        if (Adjacent() is { } near) { Check($"{near.Name} is next to {unit.Name}", true); return near; }

        int actions = unit.Actions?.TotalActionsRemaining ?? 0;
        var rats = session.Team2.Where(r => r.Health?.IsAlive == true).ToList();
        var options = exec.GetMovePlan(unit).Options;
        var dest = session.Query(() => options
            .Where(o => o.Value.Actions < actions && rats.Any(r => AreaCalculator.GetPF2eDistance(o.Key, unit.TileWidth, r.GridPosition, r.TileWidth) == 1))
            .OrderBy(o => o.Value.Actions).Select(o => (PF2eVec?)o.Key).FirstOrDefault());
        Check($"{unit.Name} can walk next to a rat and keep an action", dest != null);
        if (dest == null) return null;
        var controller = scene.Controller!;
        controller.BeginMove();
        controller.TileClicked(dest.Value);
        await WaitFor(() => !controller.Busy && unit.GridPosition == dest.Value);
        GD.Print($"[CombatSmoke] {unit.Name} move to ({dest.Value.x},{dest.Value.y}): now ({unit.GridPosition.x},{unit.GridPosition.y}), mode {controller.Mode}, busy {controller.Busy}");
        var rat = Adjacent();
        Check($"{unit.Name} walks next to {rat?.Name ?? "no rat"} with the Move command", rat != null);
        return rat;
    }

    private void SaveTorchCloseUp(UnitVisual3D token, string closePath)
    {
        var camera = GetViewport().GetCamera3D();
        using var image = GetViewport().GetTexture().GetImage();
        if (camera == null || image == null) return;
        image.Convert(Image.Format.Rgba8);
        if (GetViewport().UseHdr2D || ProjectSettings.GetSetting("rendering/viewport/hdr_2d").AsBool()) image.LinearToSrgb();
        var centre = camera.UnprojectPosition(token.GlobalPosition + Vector3.Up * 0.5f);
        var size = new Vector2I(240, 150);
        var origin = new Vector2I(Mathf.Clamp((int)centre.X - size.X / 2, 0, image.GetWidth() - size.X),
            Mathf.Clamp((int)centre.Y - size.Y / 2, 0, image.GetHeight() - size.Y));
        var crop = image.GetRegion(new Rect2I(origin, size));
        crop.Resize(size.X * 4, size.Y * 4, Image.Interpolation.Nearest);
        Check("the torch close-up saved", crop.SavePng(closePath) == Error.Ok);
    }
}
