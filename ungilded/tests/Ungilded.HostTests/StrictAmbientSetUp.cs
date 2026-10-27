using PF2e.Core;

namespace Ungilded.HostTests;

/// <summary>Every host test runs with strict ambient mode on, as the game does: an engine read
/// outside an entered runtime throws and names its facade.</summary>
[SetUpFixture]
public class StrictAmbientSetUp
{
    [OneTimeSetUp]
    public void TurnOn() => EncounterRuntime.StrictAmbient = true;

    [OneTimeTearDown]
    public void TurnOff() => EncounterRuntime.StrictAmbient = false;
}
