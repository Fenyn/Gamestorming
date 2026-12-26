using System.Runtime.CompilerServices;
using PF2e.Core;

namespace Ungilded.Rules;

/// <summary>
/// Who carries a healer's toolkit. The engine models no gear inventory, so the game keeps the list.
/// Treat Wounds and Battle Medicine need the toolkit (treat-wounds.json, battle-medicine.json).
/// </summary>
public static class HealersToolkit
{
    private static readonly ConditionalWeakTable<ICharacter, object> Carriers = new();
    private static readonly object Marker = new();

    public static void Give(ICharacter character) => Carriers.AddOrUpdate(character, Marker);

    public static bool Carries(ICharacter character) => character != null && Carriers.TryGetValue(character, out _);
}
