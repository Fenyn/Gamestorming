using PF2e.MapGen;
using Ungilded.Data;

namespace Ungilded.HostTests;

[TestFixture]
public sealed class RoomCreatureHostTests
{
    [Test]
    public void EveryCreatureARoomIsMadeForHasASprite()
        => Assert.That(RoomCatalog.All.Values.SelectMany(room => room.SuitsCreatures).Where(slug => !EnemySpriteMap.HasArt(slug)), Is.Empty);
}
