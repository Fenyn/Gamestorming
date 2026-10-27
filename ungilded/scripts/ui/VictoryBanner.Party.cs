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
        RenderFigures(_summary, view.Summary, SummaryFigureScene);
        RenderFigures(_figures, view.Figures);
        RenderFigures(_levelChanges, view.LevelChanges);
        GetNode<Control>("%RewardsSection").Visible = _figures.Visible;
        GetNode<Control>("%ProgressSection").Visible = _levelChanges.Visible || view.Progress != null;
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
