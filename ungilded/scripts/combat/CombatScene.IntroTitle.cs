using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.UI;
using Godot;

namespace Ungilded.Combat;

/// <summary>The intro's title: the fight's foes by name with their counts, and a New tag on a kind
/// whose knowledge id (<c>CreatureStatBlock.KnowledgeId</c>, shared by a Sewer Rat and a Vicious
/// Sewer Rat) the creature journal had not listed when the fight started.</summary>
public partial class CombatScene
{
    /// <summary>One entry of the intro's foe list (scenes/ui/intro_foe.tscn).</summary>
    [Export] public PackedScene? IntroFoeScene { get; set; }

    private IReadOnlyList<IntroFoe> _introFoes = Array.Empty<IntroFoe>();

    /// <summary>The running fight's foe list, read as the board was built and before the journal
    /// listed the fight's species. Without a journal no kind is new.</summary>
    public IReadOnlyList<IntroFoe> IntroFoes => _introFoes;

    /// <summary>Dev use: the foe list as the intro title last drew it, each tag after its name.</summary>
    public string IntroTitleShown => string.Join(", ",
        GetNode<Container>("%FoeTitle").GetChildren().OfType<IntroFoeView>().Where(v => !v.IsQueuedForDeletion()).Select(v => v.Shown));

    private void NoteIntroFoes()
    {
        var journal = Journal;
        _introFoes = IntroFoe.From(
            _session.Team2.Select(foe => (foe.CreatureStats?.KnowledgeId ?? "", SpeciesName(foe))),
            id => journal == null || journal.IsEncountered(id));
    }

    private void ShowIntroFoes()
    {
        var list = GetNode<Container>("%FoeTitle");
        foreach (var child in list.GetChildren())
        {
            list.RemoveChild(child);
            child.QueueFree();
        }
        if (IntroFoeScene == null) return;
        for (int i = 0; i < _introFoes.Count; i++)
        {
            var view = IntroFoeScene.Instantiate<IntroFoeView>();
            list.AddChild(view);
            view.Show(_introFoes[i], last: i == _introFoes.Count - 1);
        }
    }
}
