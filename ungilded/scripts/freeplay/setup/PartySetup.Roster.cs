using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>The roster grid and the four banners.</summary>
public partial class PartySetup
{
    private string? _preview;
    private Container Grid => GetNode<Container>("%RosterGrid");

    private void RenderRoster()
    {
        var state = _state!;
        foreach (var child in Grid.GetChildren()) { Grid.RemoveChild(child); child.QueueFree(); }
        var own = FreeplayRoster.Has(OwnHero.Id) ? new[] { FreeplayRoster.Find(OwnHero.Id) } : [];
        foreach (var hero in own.Concat(FreeplayRoster.All.OrderByDescending(hero => state.Progress.Heroes.Contains(hero.Id))))
        {
            bool joined = state.Progress.Heroes.Contains(hero.Id);
            int place = state.Progress.Party.IndexOf(hero.Id);
            var tile = TileScene.Instantiate<RosterTile>();
            Grid.AddChild(tile);
            tile.Present(hero.Id, state.Standing.Level(hero.Id), place < 0 ? null : place + 1, joined && state.OpenChoices(hero.Id) > 0,
                joined ? null : FreeplayUnlocks.HeroStory(hero.Id, state.Progress)?.Label ?? "", joined ? state.Standing.Absence(hero.Id) : null);
            tile.FocusEntered += () => Preview(hero.Id);
            tile.Pressed += () => { if (!_middle.InputIsMouse) Swap(hero.Id); };
            tile.GuiInput += e => { if (e is InputEventMouseButton { ButtonIndex: MouseButton.Left, DoubleClick: true }) Swap(hero.Id); };
        }
    }

    private void FocusTile(string heroId) => Grid.GetChildren().OfType<RosterTile>().FirstOrDefault(tile => tile.HeroId == heroId)?.GrabFocus();

    /// <summary>Show a hero on the chosen banner before the swap.</summary>
    private void Preview(string heroId)
    {
        var state = _state!;
        string? next = state.Progress.Heroes.Contains(heroId) && !state.Progress.Party.Contains(heroId) ? heroId : null;
        if (next == _preview) return;
        _preview = next;
        RenderBanners();
    }

    /// <summary>Put a hero in the chosen place, or turn to a hero who is in the party.</summary>
    private void Swap(string heroId)
    {
        var state = _state!;
        int place = state.Progress.Party.IndexOf(heroId);
        if (place >= 0) { ShowPlace(place); return; }
        if (!state.Progress.SetPartyMember(_place, heroId)) return;
        state.Refresh();
        ShowPlace(_place);
    }

    private void RenderBanners()
    {
        var state = _state!;
        var party = state.Progress.Party;
        bool roster = _tab == SetupTab.Roster;
        float x = roster ? BannerLeft : StripLeft;
        for (int n = 0; n < _banners.Length; n++)
        {
            bool here = n < party.Count, wide = roster || n == _place;
            (_banners[n].Visible, _strips[n].Visible) = (here && wide, here && !wide);
            if (!here) continue;
            var banner = wide ? _banners[n] : _strips[n];
            banner.Position = new Vector2(x, banner.Position.Y);
            x += banner.Size.X + BannerGap;
            (banner.ShowsArms, banner.ShowsOutfit) = (_tab == SetupTab.Gear, _tab == SetupTab.Character);
            banner.Present(state, n + 1, n == _place && roster && _preview != null ? _preview : party[n], party[n]);
            banner.Chosen = wide && n == _place;
            if (banner.BuildButton is { } build) build.Visible = roster && n == _place;
        }
    }
}
