using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>A tag for each creature an area or a cast at several affects, and the action's panel beside the hero card.</summary>
public partial class BoardCardPresenter
{
    private readonly Dictionary<int, BoardTag> _tags = new();
    private readonly Dictionary<int, Label> _chips = new();
    private readonly Dictionary<int, Rect2> _tagRects = new();
    private readonly Dictionary<int, Vector2> _laidFor = new();
    private readonly List<Rect2> _laidPanels = new();
    private Forecast? _group;
    private string _groupKey = "";

    private void LayoutTags()
    {
        var group = Forecasts.Shown is { } shown ? ShowsTags(shown) ? shown : null : Forecasts.ResolvingGroup;
        if (group == null || Selection.PromptOpen)
        {
            ClearTags();
            ActionPanel.Visible = false;
            return;
        }
        var targets = group.Targets.Count > 0 ? group.Targets : new[] { group };
        var here = targets.Where(t => _space.Units.ContainsKey(t.TargetId)).ToList();
        bool aiming = Forecasts.Shown != null;
        // A crowd shows full tags only for the creature under the pointer.
        var full = here.Count <= MostTags ? here : here.Where(t => t.TargetId == Selection.HoveredId).ToList();
        if (!ReferenceEquals(_group, group)) Render(here);
        _group = group;
        string key = string.Join(",", full.Select(t => $"{t.TargetId} {_tags[t.TargetId].Size.X}"));
        if (key != _groupKey || Moved(full))
        {
            _groupKey = key;
            PlaceTags(full);
        }
        Mute(here.Select(t => t.TargetId).Where(_tagRects.ContainsKey));

        foreach (var forecast in here)
        {
            int id = forecast.TargetId;
            bool tagged = _tagRects.TryGetValue(id, out var rect);
            var tag = _tags[id];
            var chip = _chips[id];
            tag.Visible = tagged;
            string? chance = ForecastSummary.Immune(forecast) ? ForecastBuilder.ImmuneLabel : ForecastSummary.Chance(forecast);
            chip.Visible = !tagged && aiming && chance != null;
            var visual = Board.Units.Shown(id)!;
            if (tagged)
            {
                tag.GlobalPosition = rect.Position;
                tag.ShowHp(visual.ShownHp, visual.Character.Health?.MaxHP ?? 1, aiming && !ForecastSummary.Immune(forecast) ? forecast.Hp : null);
                if (!aiming) tag.EndAim();
                TagArrow(id, rect, tag.Side);
            }
            else if (chip.Visible)
            {
                chip.Text = chance;
                chip.ResetSize();
                var plate = visual.HpPlate.ScreenRect(Geometry.CameraRig.Camera, visual.HpPlate.Nudge);
                chip.GlobalPosition = new Vector2(plate.End.X + 4, plate.GetCenter().Y - chip.Size.Y / 2).Round();
            }
        }
        LayoutActionPanel(group);
    }

    /// <summary>Several creatures get tags, and so does the acting creature, which has no card on the board.</summary>
    private bool ShowsTags(Forecast shown)
        => shown.Targets.Count > 1 || Cards.TargetCardUnit == null && Cards.ActorCardUnit == null;

    /// <summary>A creature moved on screen past the slack, or a HUD panel took a tag's place.</summary>
    private bool Moved(List<Forecast> full)
    {
        foreach (var forecast in full)
            if (!_laidFor.TryGetValue(forecast.TargetId, out var at) || at.DistanceTo(_space.Bodies[forecast.TargetId].GetCenter()) > Slack) return true;
        return !_laidPanels.SequenceEqual(_space.Panels) && _tagRects.Values.Any(_space.Blocked);
    }

    private void PlaceTags(List<Forecast> full)
    {
        _tagRects.Clear();
        _laidFor.Clear();
        _laidPanels.Clear();
        _laidPanels.AddRange(_space.Panels);
        var ids = full.Select(t => t.TargetId).ToList();
        var sizes = ids.Select(id => _tags[id].Size).ToList();
        var spots = BoardTagSpots.Place(_space, ids, sizes);
        for (int i = 0; i < ids.Count; i++)
        {
            var body = _space.Bodies[ids[i]];
            _laidFor[ids[i]] = body.GetCenter();
            if (spots[i] is { } spot) _tagRects[ids[i]] = spot;
            else if (ids[i] == Selection.HoveredId || full.Count == 1)
                _tagRects[ids[i]] = BoardSpots.Card(_space, sizes[i], body, ids[i], null).Rect(body.GetCenter(), sizes[i]);
        }
    }

    private readonly HashSet<WorldHpBar> _muted = new();

    /// <summary>A creature's number and HP bar are off while its tag shows both.</summary>
    private void Mute(IEnumerable<int> ids)
    {
        var bars = ids.Select(id => Board.Units.Shown(id)!.HpPlate).ToHashSet();
        foreach (var bar in _muted)
            if (IsInstanceValid(bar) && !bars.Contains(bar)) bar.Muted = false;
        foreach (var bar in bars) bar.Muted = true;
        _muted.Clear();
        _muted.UnionWith(bars);
    }

    private void Render(List<Forecast> here)
    {
        ClearTags();
        foreach (var forecast in here)
        {
            var tag = TagScene.Instantiate<BoardTag>();
            Tags.AddChild(tag);
            var unit = Board.Units.Shown(forecast.TargetId)!.Character;
            string letter = Encounter.Session!.Letters.LetterFor(unit);
            tag.Render(forecast, letter.Length > 0 ? letter : forecast.Target, unit.TeamId == 1);
            _tags[forecast.TargetId] = tag;
            var chip = ChipScene.Instantiate<Label>();
            Tags.AddChild(chip);
            _chips[forecast.TargetId] = chip;
        }
    }

    private void ClearTags()
    {
        Mute(Enumerable.Empty<int>());
        if (_tags.Count == 0 && _group == null) return;
        foreach (var child in Tags.GetChildren())
        {
            Tags.RemoveChild(child);
            child.QueueFree();
        }
        _tags.Clear();
        _chips.Clear();
        _group = null;
    }

    /// <summary>The head alone from a tag that stands against its creature, and a line from one that had to move away.</summary>
    private void TagArrow(int id, Rect2 tag, Color color)
    {
        var (from, to) = BoardSpots.Tie(tag, _space.Seat(id));
        if (BoardTagSpots.Touches(_space, id, tag)) to = from + from.DirectionTo(to) * (Lines.Head + 1);
        Lines.Arrow(from, to, color);
    }

    /// <summary>Right of the hero card on its bottom line, lifted over the key hints when they reach under it.</summary>
    private void LayoutActionPanel(Forecast group)
    {
        // An immune creature's forecast carries no roll and no damage, so another one speaks for the action.
        ActionPanel.Render(group.Targets.FirstOrDefault(t => !ForecastSummary.Immune(t)) ?? group);
        ActionPanel.Visible = true;
        var hero = Geometry.HeroCard.IsVisibleInTree() ? Geometry.HeroCard.GetGlobalRect() : new Rect2(EdgeMargin, Hud.Size.Y - EdgeMargin, 0, 0);
        var size = ActionPanel.GetCombinedMinimumSize();
        ActionPanel.Size = size;
        var at = new Vector2(hero.End.X + EdgeMargin, hero.End.Y - size.Y);
        foreach (var hints in new Control[] { Geometry.CommandPrompt.Hints, Geometry.ActionBar.Decision.HintRow })
            if (hints.IsVisibleInTree() && hints.GetGlobalRect() is var row && row.Intersects(new Rect2(at, size))) at.Y = row.Position.Y - PanelGap - size.Y;
        ActionPanel.GlobalPosition = at.Round();
    }
}
