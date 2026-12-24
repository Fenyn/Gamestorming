using System;
using System.Linq;
using System.Text.RegularExpressions;
using Godot;

namespace Ungilded.UI;

/// <summary>One fighter on the roll panel.</summary>
public sealed record RollFighter(string Name, bool Enemy, Texture2D? Face);

/// <summary>Who a roll is between and what it is for: the one who acts on the left, the one acted on on the right.
/// <see cref="Label"/> is the weapon, the skill or the save.</summary>
public sealed record RollCard(RollFighter? From, RollFighter? To, string Label)
{
    public static readonly RollCard None = new(null, null, "");
}

/// <summary>The damage a roll led to, with every type that got through ("slashing, fire").</summary>
public sealed record RollDamage(int Amount, string Types)
{
    public static RollDamage From(DamageRoll dice) => new(dice.Total, dice.Types.Length > 0 ? dice.Types : TypeName(dice.Type));

    /// <summary>The number over the creature: what reached its Hit Points, or what temporary Hit Points took
    /// when they took it all.</summary>
    public static int Shown(PF2e.Data.DamageResult result) => result.TotalDamage > 0 ? result.TotalDamage : result.TempHpAbsorbed;

    /// <summary>The damage of one applied instance as the board shows it, or null with no instance.</summary>
    public static RollDamage? From(PF2e.Data.DamageResult? result)
    {
        if (result == null) return null;
        if (result.TotalDamage <= 0 && result.TempHpAbsorbed > 0) return new(result.TempHpAbsorbed, "temp HP");
        string types = TypesOf(result);
        return new(Shown(result), types.Length > 0 ? types : TypeName(result.DamageType));
    }

    /// <summary>Every damage type the defences let through, or "" when the result keeps no pools.</summary>
    internal static string TypesOf(PF2e.Data.DamageResult result) => result.DamageAfterDefenses is not { } pools ? ""
        : string.Join(", ", pools.Where(pool => pool.Value > 0).OrderByDescending(pool => pool.Value)
            .Select(pool => TypeName(pool.Key)).Where(name => name.Length > 0));

    private static string TypeName(PF2e.Data.DamageType type)
        => type == PF2e.Data.DamageType.Untyped ? "" : type.ToString().ToLowerInvariant();
}

/// <summary>Reads the two sides and the label of a roll from its action's title.</summary>
public sealed class RollCardReader(CombatLogFormat format)
{
    private static readonly Regex Uses = new(@"^.+? uses (?<action>.+?) against .+? with (?<weapon>.+)$");
    private static readonly Regex StrikeWith = new(@"^.+? Strikes .+? with (?<weapon>.+)$");
    /// <summary>The runes in front of a magic weapon's name: "+1 Striking Flaming Longsword" is a Longsword here.</summary>
    private static readonly Regex Runes = new(@"^\+\d (?:(?:(?:greater|major) )?(?:striking|flaming|frost|shock|thundering|corrosive|keen|holy|unholy|returning|wounding|ghost touch) )*(?=\S)", RegexOptions.IgnoreCase);
    private static readonly Regex Action = new(@"^(?:uses|casts) (?<action>.+?)(?: (?:on|against|at) .+)?\.?$");

    /// <summary>A fighter's portrait by name; null while no fight runs.</summary>
    public Func<string, Texture2D?>? FaceOf { get; set; }

    public RollFighter? Side(string? name)
        => name == null ? null : new(CombatLogFormat.ShortName(name), format.IsEnemy(name), FaceOf?.Invoke(name));

    public RollCard Read(CombatRoll roll, string title)
    {
        string? actor = format.LeadingActor(title);
        string? named = format.LeadingActor(roll.Prefix);
        string prefix = (named == null ? roll.Prefix : roll.Prefix[named.Length..]).Trim(' ', ':');
        if (roll.IsSave) return new(Side(actor == named ? null : actor), Side(named), prefix);
        string? roller = named ?? actor;
        string attacked = CombatLogFormat.AttackTarget(title);
        string? target = attacked.Length > 0 ? attacked : format.TrailingActor(title.TrimEnd('.'));
        if (target == roller) target = actor == roller ? null : actor;
        return new(Side(roller), Side(target), roll.IsAttack ? Weapon(title, actor) : prefix);
    }

    private static string Weapon(string title, string? actor)
    {
        if (Uses.Match(title) is { Success: true } uses)
        {
            string action = uses.Groups["action"].Value, weapon = uses.Groups["weapon"].Value;
            return Capital(action == $"Throw {weapon}" ? Runes.Replace(weapon, "") : action);
        }
        if (StrikeWith.Match(title) is { Success: true } strike) return Capital(Runes.Replace(strike.Groups["weapon"].Value, ""));
        return Action.Match(actor == null ? title : title[actor.Length..].Trim()) is { Success: true } other
            ? other.Groups["action"].Value : "";
    }

    private static string Capital(string text) => text.Length == 0 ? text : char.ToUpperInvariant(text[0]) + text[1..];
}
