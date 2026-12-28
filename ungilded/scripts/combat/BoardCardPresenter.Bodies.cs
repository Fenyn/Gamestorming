using System.Collections.Generic;
using System.Linq;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>Keeps the targets in view: a creature in front of one goes see-through, unless it is a target too, and so does
/// a number or HP bar that lies on a single target. Worked out
/// afresh each frame, so nobody stays see-through after the aim or the hover ends.</summary>
public partial class BoardCardPresenter
{
    private readonly HashSet<UnitVisual3D> _aside = new(), _marked = new(), _quiet = new();
    private readonly List<int> _targets = new();

    private void ReadAside()
    {
        _targets.Clear();
        _space.Aside.Clear();
        var group = Forecasts.Shown is { } shown && ShowsTags(shown) ? shown : Forecasts.ResolvingGroup;
        if (group != null) _targets.AddRange(group.Targets.Count > 0 ? group.Targets.Select(t => t.TargetId) : new[] { group.TargetId });
        else if (Cards.TargetCardUnit is { } unit) _targets.Add(unit.UniqueId);
        _targets.RemoveAll(id => !_space.Bodies.ContainsKey(id));

        bool resolving = Selection.ResolvingTargetId != null || Forecasts.ResolvingGroup != null;
        bool looking = Selection.PinnedCreature != null || Selection.HoveredId is { } over && _targets.Contains(over)
            || Forecasts.Shown != null && !Cards.EnemyTurnShowing;
        _space.Faded = looking && !resolving && !Selection.PromptOpen;
        if (!looking && !resolving) return;
        foreach (int id in _targets)
            foreach (int front in _space.InFront(id))
                if (!_targets.Contains(front) && Board.Units.Shown(front) is { CanStandAside: true } body
                    && Board.Units.Shown(id) is { } target && body.Carrier != target && target.Carrier != body)
                    _space.Aside.Add(front);
    }

    /// <summary>A target that something still hides gets an outline in its side's colour, drawn through what is in front.</summary>
    private void ShowBodies()
    {
        var aside = _space.Faded ? _space.Aside.Select(id => Board.Units.Shown(id)!).ToHashSet() : new HashSet<UnitVisual3D>();
        // One target alone is kept clear of the others' numbers and HP bars too.
        var quiet = _space.Faded && _targets.Count == 1
            ? _space.PlatesOver(_targets[0]).Select(id => Board.Units.Shown(id)!).ToHashSet() : new HashSet<UnitVisual3D>();
        var marked = _targets.Where(id => _space.Hiding(id).Any()).Select(id => Board.Units.Shown(id)!).ToHashSet();
        foreach (var body in _aside)
            if (IsInstanceValid(body) && !aside.Contains(body)) body.SetAside(false);
        foreach (var body in aside) body.SetAside(true);
        foreach (var body in _quiet)
            if (IsInstanceValid(body) && !quiet.Contains(body)) body.SetPlateAside(false);
        foreach (var body in quiet) body.SetPlateAside(true);
        foreach (var body in _marked)
            if (IsInstanceValid(body) && !marked.Contains(body)) body.SetAimed(null);
        foreach (var body in marked)
            if (!_marked.Contains(body)) body.SetAimed(body.Character.TeamId == 1 ? UiColors.Ally : UiColors.Enemy);
        _aside.Clear();
        _aside.UnionWith(aside);
        _quiet.Clear();
        _quiet.UnionWith(quiet);
        _marked.Clear();
        _marked.UnionWith(marked);
    }

    private void ClearBodies()
    {
        _targets.Clear();
        _space.Aside.Clear();
        ShowBodies();
    }
}
