using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.Hazards;
using Ungilded.Hazards;
using Ungilded.Terrain;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Freeplay;

/// <summary>The hazards of a dungeon room while the party walks.</summary>
public partial class FreeplayDirector
{
    /// <summary>The hazards on the board of the fight, as Core changes them.</summary>
    private IReadOnlyList<HazardSite> _fightHazards = Array.Empty<HazardSite>();

    private HazardSpot SpotOf(DungeonHazardState hazard) => Field!.Floor.Screens[Field.Floor.ActiveScreen].Spots.GetNode<HazardSpot>(DungeonRooms.HazardSpotId(hazard));

    /// <summary>The squares the living heroes stand on, the leader first.</summary>
    private List<(PF2eCharacter Hero, PF2eVec At)> Standing()
    {
        var nodes = Field!.Party.Followers.Select(follower => (Id: follower.HeroId, Node: (Node3D)follower)).Prepend((Id: Field.Party.HeroIds[0], Node: Field.Party.Walker!));
        return nodes.Select(one => (Hero: Session.Heroes.FirstOrDefault(hero => hero.Id == one.Id), At: GridSpace.WorldToGrid(one.Node.GlobalPosition)))
            .Where(one => one.Hero is { Health.IsDead: false }).Select(one => (one.Hero!, one.At)).ToList();
    }

    /// <summary>Look for the hazards near the leader, and set off one the party walks into.</summary>
    private void WatchHazards(DungeonRun dungeon, Vector3 at)
    {
        foreach (var hazard in dungeon.Here.Hazards ?? new())
        {
            if (hazard.Done) continue;
            if (!hazard.Looked && !hazard.Seen && hazard.Tiles.Min(tile => new Vector2(tile.x + 0.5f - at.X, tile.y + 0.5f - at.Z).Length()) <= Dungeon!.HazardReach)
            {
                bool seen = Session.SpotHazard(hazard);
                Save();
                if (seen)
                {
                    SpotOf(hazard).ShowMark(true);
                    Ungilded.Audio.SoundBoard.Instance?.Play("ui_focus");
                }
            }
            var spring = hazard.Find().Spring;
            if (spring == HazardSpring.Push) continue;
            var inside = Standing().Where(one => hazard.Tiles.Contains(one.At)).Select(one => one.Hero).ToList();
            if (spring == HazardSpring.Step ? !hazard.Tiles.Contains(GridSpace.WorldToGrid(at)) : !inside.Any(HazardBlow.WalksWithFlame)) continue;
            _ = SetOff(hazard, spring == HazardSpring.Step ? inside.Take(1).ToList() : inside);
            return;
        }
    }

    private async Task SetOff(DungeonHazardState hazard, IReadOnlyList<PF2eCharacter> struck)
    {
        if (Field is not { } field) return;
        try
        {
            field.Held = true;
            CloseFind();
            var spot = SpotOf(hazard);
            // Saved before it shows, so that leaving the game does not take the roll back.
            var hits = await Session.SetOffHazard(hazard, struck);
            Save();
            await ToSignal(GetTree().CreateTimer(spot.GoOff(hazard.Tiles)), SceneTreeTimer.SignalName.Timeout);
            if (Field != field) return;
            foreach (var hit in hits.Where(hit => hit.Lost > 0))
                (hit.Creature.Id == field.Party.HeroIds[0] ? field.Party.Walker?.Actor : field.Party.Followers.FirstOrDefault(follower => follower.HeroId == hit.Creature.Id)?.Actor)?.Sprite.PlayHurt();
            if (hits.Any(hit => hit.Lost > 0)) Ungilded.Audio.SoundBoard.Instance?.Play("hit_" + hazard.Find().DamageType.ToString().ToLowerInvariant());
            ShowFieldHealth();
            field.Say(hits.Count == 0 ? (hazard.Find().Loud ? "Noise" : "Set off") : string.Join(" · ", hits.Select(hit => hit.Lost > 0 ? $"{hit.Creature.Name} −{hit.Lost}" : $"{hit.Creature.Name}: {(hazard.Find().Strikes ? "miss" : "no damage")}")));
            await ToSignal(GetTree().CreateTimer(Dungeon!.RollHoldSeconds), SceneTreeTimer.SignalName.Timeout);
            if (Field != field) return;
            if (Session.Run.Defeated || _fieldParty != string.Join(",", Walkers())) ShowRun();
            else field.Held = false;
        }
        catch (Exception e)
        {
            if (IsInstanceValid(field)) field.Held = false;
            ShowFault(e);
        }
    }

    private void OfferHazard(DungeonHazardState hazard)
    {
        var numbers = hazard.Site().Hazard.Numbers;
        var find = new RoomFind { Id = DungeonRooms.HazardSpotId(hazard), Name = numbers.Kind.Name };
        foreach (var skill in numbers.Kind.Disables) find.Ways.Add(new RoomFindWay { Skill = skill, Verb = DungeonHazards.Verbs[(hazard.Kind, skill)] });
        var panel = OpenPanel(SpotOf(hazard));
        panel.Chosen += (hero, skill) => _ = TryHazard(hazard, find, hero, skill);
        // Gas needs someone to throw a flame.
        bool canSetOff = numbers.Kind.Spring != HazardSpring.Flame || Session.Heroes.Any(hero => FreeplaySession.CanAct(hero) && HazardBlow.WalksWithFlame(hero));
        if (canSetOff) panel.SetOff += () => _ = SetOff(hazard, Array.Empty<PF2eCharacter>());
        ShowHazardOffer(panel, find, numbers, canSetOff);
    }

    private void ShowHazardOffer(FindPanel panel, RoomFind find, HazardNumbers numbers, bool canSetOff)
        => panel.Offer(find, numbers.Definition.DisableDC, Session.Heroes.Where(hero => !hero.Health.IsDead).ToList(), Array.Empty<string>(),
            new HazardOffer((hero, skill) => FreeplaySession.CanDisable(hero, numbers, skill), canSetOff));

    private async Task TryHazard(DungeonHazardState hazard, RoomFind find, PF2eCharacter hero, Skill skill)
    {
        if (_findPanel is not { Choosing: true } panel) return;
        try
        {
            var result = await Session.TryHazard(hazard, hero, skill);
            Save();
            Ungilded.Audio.SoundBoard.Instance?.Play("dice");
            await panel.Roll(find, hero, result);
            await ToSignal(GetTree().CreateTimer(Dungeon!.RollHoldSeconds), SceneTreeTimer.SignalName.Timeout);
            if (_findPanel != panel || Field is not { } field) return;
            if (hazard.Done)
            {
                LeaveFind();
                SpotOf(hazard).Disarm();
                Ungilded.Audio.SoundBoard.Instance?.Play("gate_open");
                field.Say("Disabled");
                return;
            }
            Ungilded.Audio.SoundBoard.Instance?.Play("gate_locked");
            if (result.Degree != DegreeOfSuccess.CriticalFailure)
            {
                var numbers = hazard.Site().Hazard.Numbers;
                ShowHazardOffer(panel, find, numbers, panel.CanSetOff);
                return;
            }
            // The gas catches whoever stands in it as well.
            var struck = Standing().Where(one => hazard.Find().Spring == HazardSpring.Flame && hazard.Tiles.Contains(one.At)).Select(one => one.Hero).Append(hero).Distinct().ToList();
            await SetOff(hazard, struck);
        }
        catch (Exception e) { ShowFault(e); }
    }
}
