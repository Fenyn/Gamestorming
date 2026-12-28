using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Knowledge;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Freeplay's monster manual: Recall Knowledge results land in the session's own journal, the journal
/// rides the freeplay save, story knowledge never reaches it, a forecast wired to it masks what it has
/// not revealed, and the camp's Bestiary screen lists it.
/// </summary>
public partial class FreeplaySpike
{
    private async Task CheckBestiaryAsync(DataManager data)
    {
        var creature = FreeplayEncounters.EligibleCreatures(data).First();
        string id = MonsterJournal.Key(creature.CreatureId ?? creature.CreatureName);
        var story = new MonsterJournal();
        var session = new FreeplaySession(new FreeplayProgress(), Rules);
        Check("a new freeplay manual is empty", session.Journal.Encountered.Count == 0 && session.Progress.Bestiary.Count == 0);
        session.Journal.MarkEncountered(id, creature.CreatureName);
        var learned = session.Journal.Reveal(id, DegreeOfSuccess.CriticalSuccess, creature.CreatureName);
        Check("a critical Recall Knowledge reveals AC and Weakness in the freeplay manual",
            learned.SequenceEqual(new[] { CreatureKnowledgeField.AC, CreatureKnowledgeField.Weaknesses }));
        Check("the freeplay progress copies the manual", session.Progress.Bestiary.TryGetValue(id, out var entry)
            && entry.Fields.SequenceEqual(new[] { nameof(CreatureKnowledgeField.AC), nameof(CreatureKnowledgeField.Weaknesses) }));
        Check("freeplay learning does not reach the story journal", !story.IsEncountered(id));

        var store = new FreeplaySave(ProjectSettings.GlobalizePath(SavePath));
        store.Write(session.Progress);
        var resumed = new FreeplaySession(store.Load(), Rules);
        Check("the freeplay manual survives save and load", resumed.Journal.IsEncountered(id)
            && resumed.Journal.KnownCount(id) == 2 && resumed.Journal.IsFieldRevealed(id, CreatureKnowledgeField.Weaknesses)
            && !resumed.Journal.IsFieldRevealed(id, CreatureKnowledgeField.MaxHP));
        story.Reveal(PrologueBestiary.SewerRatId, DegreeOfSuccess.Success, "Sewer Rat");
        Check("story learning does not reach the freeplay manual", !resumed.Journal.IsEncountered(PrologueBestiary.SewerRatId));

        CheckFreeplayForecastGate(resumed.Journal);

        var director = FreeplayScene.Instantiate<FreeplayDirector>();
        director.SavePath = SavePath; AddChild(director);
        await WaitSeconds(.5f);
        director.ShowBestiary();
        await WaitSeconds(.5f);
        var assembly = director.GetNode<SquadAssembly>("%SquadAssembly");
        var rows = assembly.Middle.GetChildren().OfType<AssemblyChoice>().ToArray();
        var preview = Texts(assembly.Right).ToArray();
        string ac = creature.StatBlock.AC.ToString();
        Check("the camp Bestiary lists the species met", assembly.GetNode<Label>("%DetailTitle").Text == "Bestiary" && rows.Length == 1);
        Check($"the camp Bestiary shows revealed fields and masks the rest ({string.Join(" / ", preview)})",
            preview.Contains(PF2e.Import.OwnNames.Creature(creature.CreatureName)) && preview.Contains(ac) && preview.Contains(CreatureFacts.Unknown));
        if (!Headless) SaveViewportCapture(ShotPath.PathJoin("freeplay_bestiary.png"), new(1600, 900));
        director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>A Trip forecast against a rat reads the freeplay journal it is wired to.</summary>
    private void CheckFreeplayForecastGate(MonsterJournal journal)
    {
        string Dc()
        {
            var grid = BattleGrid.CreateFlat(5, 3);
            using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null, knowledge: journal);
            var hero = PrologueCast.BuildPlayer();
            var rat = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 2);
            grid.PlaceCreature(hero, new PF2eVec(1, 1));
            grid.PlaceCreature(rat, new PF2eVec(2, 1));
            scope.Registry.Register(hero);
            scope.Registry.Register(rat);
            hero.Actions.RefillActions();
            var exec = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, PresetSpells.Get);
            var view = exec.GetAbilityTargetPreview(hero, "trip", rat.GridPosition);
            // Masked: the row's defence reads "?" and so does its chance. Revealed: the chance.
            var step = view?.Deciding;
            return step == null ? "" : step.Chance is { } chance ? ForecastText.Percent(chance)
                : step.DefenceText.EndsWith(BestiaryGate.Hidden) ? BestiaryGate.Hidden : "";
        }
        journal.MarkEncountered(PrologueBestiary.SewerRatId, "Sewer Rat");
        string masked = Dc();
        Check($"a freeplay forecast masks an unrevealed Reflex DC ({masked})", masked == BestiaryGate.Hidden);
        journal.Reveal(PrologueBestiary.SewerRatId, DegreeOfSuccess.Success, forced: new[] { CreatureKnowledgeField.RefSave });
        string shown = Dc();
        Check($"a freeplay forecast shows a revealed Reflex DC's odds ({shown})", shown.EndsWith("%") && !shown.Contains(BestiaryGate.Hidden));
    }

    private static IEnumerable<string> Texts(Node node)
    {
        foreach (var child in node.GetChildren())
        {
            if (child is Label label) yield return label.Text;
            foreach (var deeper in Texts(child)) yield return deeper;
        }
    }
}
