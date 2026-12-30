using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

public partial class VictoryBanner
{
    private CombatResultsView _view = new();

    public IReadOnlyList<FigureLabel> FigureLabels
    {
        get
        {
            var labels = new List<FigureLabel>();
            foreach (var child in _figures.GetChildren())
                if (child is FigureLabel label) labels.Add(label);
            return labels;
        }
    }

    public IReadOnlyList<ResultMemberRowView> MemberRows
    {
        get
        {
            var rows = new List<ResultMemberRowView>();
            foreach (var child in _members.GetChildren())
                if (child is ResultMemberRowView row) rows.Add(row);
            return rows;
        }
    }

    public string NotesText => _notes.Visible ? _notes.Text : "";

    private void RenderRows(CombatResultsView view)
    {
        _view = view;
        RenderDead();
        RenderFigures(_summary, view.Summary, SummaryFigureScene);
        RenderFigures(_figures, view.Figures);
        RenderFigures(_levelChanges, view.LevelChanges);
        RenderHeroXp();
        GetNode<Control>("%RewardsSection").Visible = _figures.Visible;
        GetNode<Control>("%ProgressSection").Visible = _levelChanges.Visible || _heroXp.Visible || view.Progress != null;
        _progress.Visible = view.Progress != null;
        var progressLabel = GetNode<Label>("%ProgressLabel");
        progressLabel.Text = view.ProgressLabel;
        progressLabel.Visible = view.Progress != null && view.ProgressLabel.Length > 0;
        _progress.Value = view.Progress ?? 0;
        _notes.Text = string.Join("\n", view.Notes);
        _notes.Visible = view.Notes.Count > 0;
        GetNode<DetailFieldGroup>("%UnlockFields").Present(view.Unlocks);
        GetNode<Control>("%UnlocksSection").Visible = _notes.Visible || view.Unlocks.Count > 0;
        RenderMembers();
        GetNode<Control>("%MembersSection").Visible = _members.Visible;
    }

    /// <summary>The heroes who died, in a section of their own below the win.</summary>
    private void RenderDead()
    {
        var cards = GetNode<Container>("%Dead");
        foreach (var child in cards.GetChildren()) { cards.RemoveChild(child); child.QueueFree(); }
        foreach (var hero in _view.Dead)
        {
            var card = FallenScene.Instantiate<FallenHeroCard>();
            cards.AddChild(card);
            card.Render(hero);
        }
        GetNode<Control>("%DeadSection").Visible = _view.Dead.Count > 0;
    }

    private void RenderFigures(Container parent, IReadOnlyList<FigureView> figures, PackedScene? scene = null)
    {
        foreach (var child in parent.GetChildren()) { parent.RemoveChild(child); child.QueueFree(); }
        scene ??= FigureScene;
        if (scene != null)
            foreach (var figure in figures)
            {
                var label = scene.Instantiate<FigureLabel>();
                parent.AddChild(label);
                label.Render(figure);
            }
        parent.Visible = figures.Count > 0;
    }

    private void RenderHeroXp()
    {
        foreach (var child in _heroXp.GetChildren()) { _heroXp.RemoveChild(child); child.QueueFree(); }
        if (XpRowScene != null)
            foreach (var hero in _view.HeroXp)
            {
                var row = XpRowScene.Instantiate<ResultXpRowView>();
                _heroXp.AddChild(row);
                row.Render(hero);
            }
        _heroXp.Visible = _heroXp.GetChildCount() > 0;
    }

    private void RenderMembers()
    {
        foreach (var child in _members.GetChildren()) { _members.RemoveChild(child); child.QueueFree(); }
        if (RowScene != null)
            foreach (var member in _view.Members)
            {
                if (member.Figures.All(f => !f.IsChange)) continue;
                if (_members.GetChildCount() > 0) _members.AddChild(RuledRows.Rule());
                var row = RowScene.Instantiate<ResultMemberRowView>();
                _members.AddChild(row);
                row.Render(member);
            }
        _members.Visible = _members.GetChildCount() > 0;
    }
}
