namespace Ungilded.Freeplay;

/// <summary>Account acquisition is independent of a character's current feat or equipment slot.</summary>
public sealed record FreeplayAccess(bool Owned, string Status, string Method, string Action, bool CanAcquire)
{
    public static string BossName(string id) => id == "iron" ? "Iron" : "Wild";

    public static FreeplayAccess Blueprint(bool owned) => new(owned, owned ? "Unlocked" : "Locked",
        owned ? "" : "Random treasure or boss reward", owned ? "Unlocked" : "Undiscovered", false);
}
