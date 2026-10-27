using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>Drawn body scale for each creature size, relative to Medium. Large and up match the
/// footprint width, so a creature that grows by one size grows with its squares.</summary>
public static class TokenSizeScale
{
    public static float For(CreatureSize size) => size switch
    {
        CreatureSize.Tiny => 0.6f,
        CreatureSize.Small => 0.8f,
        CreatureSize.Large => 2f,
        CreatureSize.Huge => 3f,
        CreatureSize.Gargantuan => 4f,
        _ => 1f,
    };
}
