using System.Threading.Tasks;
using Ungilded.Autoload;

namespace Ungilded.Dev;

public partial class CharacterConstructionSpike : SpikeBase
{
    protected override Task RunSpikeAsync(DataManager data)
    {
        CharacterConstructionChecks.Run(Check);
        return Task.CompletedTask;
    }
}
