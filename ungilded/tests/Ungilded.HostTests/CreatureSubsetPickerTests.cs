using PF2e.Core;
using Ungilded.Combat;

namespace Ungilded.HostTests;

[TestFixture]
public class CreatureSubsetPickerTests
{
    private static CreatureSubsetChoice Choice(int count = 6) => new()
    {
        Purpose = "Selective Energy", Limit = 5, Actor = new PF2eCharacter { Name = "Caster" },
        Candidates = Enumerable.Range(1, count).Select(index => (ICharacter)new PF2eCharacter { Name = "Creature " + index }).ToArray(),
    };
    [TestCase(0)] [TestCase(1)] [TestCase(5)]
    public async Task ThePlayerCanFinishWithZeroThroughFiveDistinctExclusions(int count)
    {
        var choice = Choice(); int prompts = 0;
        var result = await CreatureSubsetPicker.ChooseAsync(choice, (title, labels) =>
        {
            Assert.That(title, Does.Contain($"{Math.Min(prompts, count)}/5")); Assert.That(labels[0], Is.EqualTo("Done"));
            return Task.FromResult(prompts++ < count ? 1 : 0);
        }, () => { });
        Assert.That(result, Is.EqualTo(choice.Candidates.Take(count))); Assert.That(prompts, Is.EqualTo(count == 5 ? 5 : count + 1));
    }
    [Test]
    public async Task CancellingAfterAPickCancelsTheWholeSelection()
    {
        int prompts = 0;
        var result = await CreatureSubsetPicker.ChooseAsync(Choice(), (_, _) => Task.FromResult(prompts++ == 0 ? 1 : -1), () => { });
        Assert.That(result, Is.Null);
    }
    [Test]
    public async Task CreaturesWithTheSameNameRemainDistinctChoices()
    {
        var choice = Choice(2); foreach (var target in choice.Candidates.Cast<PF2eCharacter>()) target.Name = "Skeleton";
        var result = await CreatureSubsetPicker.ChooseAsync(choice, (_, _) => Task.FromResult(1), () => { });
        Assert.That(result, Has.Count.EqualTo(2)); Assert.That(ReferenceEquals(result[0], result[1]), Is.False);
    }
    [Test]
    public void RuntimeCancellationAfterThePromptStopsTheSelection()
    {
        Assert.ThrowsAsync<OperationCanceledException>(async () => await CreatureSubsetPicker.ChooseAsync(Choice(),
            (_, _) => Task.FromResult(1), () => throw new OperationCanceledException()));
    }
}
