using System.Collections.Generic;
using PF2e.Core;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>The study that plays with a Recall Knowledge check.</summary>
public partial class CombatScene
{
    private StudyDirector? _studies;

    private void WatchStudies(CombatSession session, RollDirector rolls)
    {
        _studies = new StudyDirector(GetNode<KnowledgeStudy>("%KnowledgeStudy"), rolls, _dice, _log, session, _board.Units.For, RevealTo, ShowLearned);
    }

    private void StopWatchingStudies()
    {
        _studies?.Dispose();
        _studies = null;
    }

    private IReadOnlyList<CreatureKnowledgeField> RevealTo(ICharacter target, DegreeOfSuccess degree)
        => Journal == null || target.CreatureStats == null ? System.Array.Empty<CreatureKnowledgeField>()
            : _tutorial.RevealFor(_session, target, degree, Journal, SpeciesName(target));

    private void ShowLearned(ICharacter target, IReadOnlyList<CreatureKnowledgeField> fields)
    {
        _log.AppendEntry(CombatJournalRows.LearnedLine(target, _session.Letters.BaseNameFor(target), fields),
            (int)CombatLogSeverity.Info, false);
        RefreshJournal();
        GetNode<BoardCardPresenter>("%BoardCardPresenter").ShowLearned(target, fields);
        _cards.Refresh();
    }
}
