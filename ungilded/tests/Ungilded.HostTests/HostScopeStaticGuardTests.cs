using System.Runtime.CompilerServices;
using System.Text.RegularExpressions;
using PF2e.Core;
using PF2e.Grid;
using PF2e.TurnManagement;
using Ungilded.Combat;

namespace Ungilded.HostTests;

/// <summary>
/// Regression guard for single ownership: every host file under scripts/ reaches engine services
/// through the runtime it was given or the session seam it entered, never through a static facade
/// over the ambient runtime. A facade that comes back fails here. A use that must stay goes in
/// <see cref="Remaining"/> with its reason.
/// </summary>
[TestFixture]
public class HostScopeStaticGuardTests
{
    /// <summary>Static facades over the entered or unbound runtime, and the deleted host wrappers that
    /// entered a throwaway or map runtime around Core calls. Delegate type names and constants are not uses.</summary>
    private static readonly string[] Facades =
    {
        @"TurnManager\.Instance",
        @"CombatantRegistry\.Instance",
        @"CreatureKnowledgeLocator\.Instance",
        @"ReactionManager\.(Instance|IsPlayerControlled|PlayerReactionPolicy)",
        @"ReactionSuspension\.",
        @"StrikePresentation\.",
        @"StanceRules\.(?!StanceIdKey\b)",
        @"DiceRoller\.",
        @"\bRng\.",
        @"ReactionEvents\.(?!\w+Handler\b)",
        @"ReactionStrikeBridge\.(?!ReactionStrikeHandler\b)",
        @"DropHeldItemsConditionEffect\.",
        @"CombatLog\.Emit",
        @"ForcedMovementExecutor\.",
        @"EncounterRuntime\.Current",
        @"\bEncounter(Events|World|Spatial|Reactions|Auras|DroppedItems|FeatureState|Movement|MovementPolicy|Planning|Stances|Weapons)\.Current",
        @"StrikeResolver\.OnStrikeResolved",
        @"SpellZoneBridge\.Active",
        @"FighterFeatChoiceEvents\.",
        @"RogueChoiceEvents\.",
        @"RecallKnowledgeAction\.On",
        @"(AdministerElixirAction|AdministerFirstAidAction|QuickAlchemyAction)\.On",
        @"SpellCastHistory\.Recorded",
        @"ExplorationSpells\.UtilityCastsInEncounter",
        @"BaseAction\.OnActionError",
        @"AreaTargetingEvents\.",
        @"MultiTargetingEvents\.",
        @"DebilitationEvents\.",
        @"InstallLegacy",
        @"IsLegacyInstalled",
        @"HasUnboundReactionManager",
        @"EncounterLighting\.Current",
        @"OutsideEncounter\.",
        @"Session\.OnMap\(",
        @"FreeplayDirector\.Guard",
    };

    /// <summary>(file, facade pattern, uses, reason). The count is exact, so a new use fails.</summary>
    private static readonly (string File, string Facade, int Uses, string Reason)[] Remaining =
    {
        ("scripts/rules/MagusActions.cs", @"StanceRules\.(?!StanceIdKey\b)", 1, "EnterStance is given the action's own runtime."),
        ("scripts/rules/MonkStances.cs", @"StanceRules\.(?!StanceIdKey\b)", 1, "EnterStance is given the action's own runtime."),
    };

    [Test]
    public void HostScripts_UseNoStaticFacade_BeyondTheListedOnes()
    {
        string root = UngildedRoot();
        var failures = new List<string>();
        foreach (string path in Directory.EnumerateFiles(Path.Combine(root, "scripts"), "*.cs", SearchOption.AllDirectories))
        {
            string file = Path.GetRelativePath(root, path).Replace('\\', '/');
            string code = StripComments(File.ReadAllText(path));
            foreach (string facade in Facades)
            {
                int uses = Regex.Matches(code, facade).Count;
                int allowed = Remaining.Where(r => r.File == file && r.Facade == facade).Sum(r => r.Uses);
                if (uses != allowed)
                    failures.Add($"{file}: {uses} use(s) of /{facade}/, the list allows {allowed}");
            }
        }
        Assert.That(failures, Is.Empty, "Enter the runtime the code was given instead, or update Remaining with the reason:\n"
            + string.Join("\n", failures));
    }

    [Test]
    public void EveryRemainingRow_NamesAHostFileAndAFacade()
    {
        string root = UngildedRoot();
        foreach (var row in Remaining)
        {
            Assert.That(File.Exists(Path.Combine(root, row.File)), Is.True, row.File);
            Assert.That(Facades, Does.Contain(row.Facade));
            Assert.That(row.Reason, Is.Not.Empty);
        }
    }

    [Test]
    public void Executor_RefusesARunnerOfAnotherRuntime()
    {
        using var scope = CreateScope();
        using var other = new EncounterRuntime(9);
        var grid = BattleGrid.CreateFlat(4, 4);
        Assert.Throws<ArgumentException>(() => new PlayerActionExecutor(other, new BattleRunner(scope.Runtime), grid, _ => null));
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, _ => null);
        Assert.That(executor.Runtime, Is.SameAs(scope.Runtime));
    }

    [Test]
    public void ExecutorSeam_EntersItsOwnRuntime()
    {
        using var first = CreateScope();
        using var second = CreateScope();
        var grid = BattleGrid.CreateFlat(4, 4);
        var executor = new PlayerActionExecutor(new BattleRunner(first.Runtime), grid, _ => null);
        using (second.Runtime.Enter())
        {
            Assert.That(executor.Query(() => EncounterRuntime.Current), Is.SameAs(first.Runtime), "a query enters the executor's runtime");
            executor.Run(() => Assert.That(TurnManager.Instance, Is.SameAs(first.Turns)));
            Assert.That(EncounterRuntime.Current, Is.SameAs(second.Runtime), "the caller's runtime comes back");
        }
    }

    private static EngineEncounterScope CreateScope() => new(BattleGrid.CreateFlat(4, 4),
        _ => false, _ => Task.FromResult(false), (_, _) => null);

    private static string StripComments(string code)
        => Regex.Replace(code, @"//[^\n]*", "");

    private static string UngildedRoot([CallerFilePath] string source = "")
        => Path.GetFullPath(Path.Combine(Path.GetDirectoryName(source)!, "..", ".."));
}
