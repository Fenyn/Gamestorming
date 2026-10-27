using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;

namespace Ungilded.Data;

/// <summary>
/// The spells the host offers to heroes and the freeplay spellbook. Each one is built once and
/// registered into <see cref="SpellDatabase"/>, so characters share one canonical instance per
/// spell and PreparationIdentity can match a cast to its preparation.
///
/// Spells come from the Core <see cref="SpellCatalog"/> under their pack ids. The old
/// <c>preset-*</c> and <c>freeplay-*</c> ids still resolve through <see cref="Get"/>, so saves keep working.
/// Heal and Harm keep their host ids on the Core definitions. Force Bolt and Sudden Bolt are not in
/// the Core catalog and stay host definitions.
/// </summary>
public static partial class PresetSpells
{
    public const string DivineLanceId = "divine-lance";
    public const string ElectricArcId = "electric-arc";
    public const string IgnitionId = "ignition";
    public const string DazeId = "daze";
    public const string FrostbiteId = "frostbite";
    public const string TelekineticProjectileId = "telekinetic-projectile";
    public const string NeedleDartsId = "needle-darts";
    public const string SootheId = "soothe";
    public const string FearId = "fear";
    public const string BreatheFireId = "breathe-fire";
    public const string ForceBarrageId = "force-barrage";
    public const string EnfeebleId = "enfeeble";
    public const string ThunderstrikeId = "thunderstrike";
    public const string GrimTendrilsId = "grim-tendrils";
    public const string BlazingBoltId = "blazing-bolt";
    public const string SplinterVolleyId = "splinter-volley";
    public const string NoiseBlastId = "noise-blast";
    public const string FireballId = "fireball";
    public const string LightningBoltId = "lightning-bolt";
    public const string SlowId = "slow";
    public const string HolyLightId = "holy-light";

    public const string HealId = "preset-heal";
    public const string HarmId = "freeplay-harm";
    public const string ForceBoltId = "preset-force-bolt";
    public const string SuddenBoltId = "freeplay-sudden-bolt";

    private const string RankSuffix = "-rank-";

    private static readonly string[] CatalogIds =
    {
        DivineLanceId, ElectricArcId, IgnitionId, DazeId, FrostbiteId, TelekineticProjectileId, NeedleDartsId,
        SootheId, FearId, BreatheFireId, ForceBarrageId, EnfeebleId, ThunderstrikeId,
        GrimTendrilsId, BlazingBoltId, SplinterVolleyId, NoiseBlastId,
        FireballId, LightningBoltId, SlowId, HolyLightId,
        "admonishing-ray", "bone-spray", "agonizing-despair",
    };

    /// <summary>
    /// Host ids that the Core catalog does not alias. The legacy and off-pack presets point at
    /// their Remaster replacements of the same rank band and tradition.
    /// </summary>
    private static readonly Dictionary<string, string> HostAliases = new()
    {
        ["heal"] = HealId,
        ["harm"] = HarmId,
        ["freeplay-scorching-ray"] = BlazingBoltId,
        ["freeplay-shocking-grasp"] = ThunderstrikeId,
        ["freeplay-acid-arrow"] = SplinterVolleyId,
        ["freeplay-inner-radiance-torrent"] = NoiseBlastId,
    };

    /// <summary>
    /// Canonical shared identity for Heal. DeityDefinition.FontSpellIdentity and the Heal
    /// SpellDefinition.Identity must be the SAME instance — DivineFontPool.MatchesSpell compares
    /// by reference, which is how a cast of Heal gets routed to divine-font slots.
    /// </summary>
    public static readonly SpellIdentity HealIdentity = DivineSpellCatalog.HealIdentity;

    private static bool _registered;
    private static readonly Dictionary<string, SpellCastAction> _byId = new();
    private static readonly List<SpellCastAction> _canonical = new();

    /// <summary>The registered preset spells, without rank variants.</summary>
    public static IReadOnlyList<SpellCastAction> Canonical()
    {
        EnsureRegistered();
        return _canonical;
    }

    /// <summary>Register the canonical preset spells into SpellDatabase exactly once. Safe to spam.</summary>
    public static void EnsureRegistered()
    {
        if (_registered) return;
        _registered = true;

        var all = CatalogIds.Select(SpellCatalog.Create).ToList();
        // The Core text "Slows the target." is too short for the action card. Remove this when Core DMG-2 extends it.
        all.Single(s => s.SpellId == SlowId).Description = "Slows the target, so it regains fewer actions at the start of each turn.";
        all.Add(DivineSpellCatalog.Heal(HealId));
        all.Add(DivineSpellCatalog.Harm(HarmId));
        all.Add(BuildForceBolt());
        all.Add(BuildSuddenBolt());

        _canonical.AddRange(all);
        foreach (var s in all)
            _byId[s.SpellId] = s;

        // Append into the shared database and re-trigger its lookup rebuild via the singleton setter.
        var db = SpellDatabase.Instance ?? new SpellDatabase();
        db.Spells.AddRange(all);
        SpellDatabase.Instance = db;
    }

    /// <summary>Fetch a canonical preset spell instance by id, old id or rank id (registers on first
    /// use), or null when no preset carries that id.</summary>
    public static SpellCastAction? Get(string spellId)
    {
        EnsureRegistered();
        if (string.IsNullOrEmpty(spellId)) return null;
        if (_byId.TryGetValue(spellId, out var spell)) return spell;

        int suffix = spellId.LastIndexOf(RankSuffix, System.StringComparison.Ordinal);
        if (suffix > 0)
        {
            if (!int.TryParse(spellId[(suffix + RankSuffix.Length)..], out int rank)) return null;
            var source = Get(spellId[..suffix]);
            return source != null && rank >= source.Spell.SpellLevel && rank <= 10 ? AtRank(source, rank) : null;
        }

        string? canonical = HostAliases.GetValueOrDefault(spellId) ?? SpellCatalog.Resolve(spellId);
        return canonical != null && _byId.TryGetValue(canonical, out spell) ? spell : null;
    }

    /// <summary>
    /// Force Bolt — School of Battle Magic initial focus spell. 1 action, unerring force bolt
    /// (1d4+1, no roll), heightened (+2) +1d4+1. IsFocusSpell: consumes a focus point and
    /// auto-heightens with character level.
    /// </summary>
    private static SpellCastAction BuildForceBolt() => new()
    {
        SpellId = ForceBoltId,
        ActionName = "Force Bolt",
        Description = "Strike a foe with a bolt of force. The bolt hits without an attack roll or a saving throw.",
        ActionCostCount = 1,
        RequiresTarget = true,
        TargetMode = TargetMode.Enemies,
        MaxTargets = 1,
        Area = new AreaDefinition { RangeInFeet = 30 },
        Spell = new SpellDefinition
        {
            SpellLevel = 1,
            IsFocusSpell = true,
            Traditions = new List<SpellcastingTradition> { SpellcastingTradition.Arcane },
            DefenseType = SpellDefenseType.None, // auto-hit: full damage, no roll
            DamageFormula = new DiceFormula(1, 4, 1),
            DamageType = DamageType.Force,
            HeightenIncrement = 2,
            HeightenBonusDamage = new DiceFormula(1, 4, 1),
        },
    };

    private static SpellCastAction BuildSuddenBolt() => new()
    {
        SpellId = SuddenBoltId, ActionName = "Sudden Bolt", ActionCostCount = 2, RequiresTarget = true,
        Description = "Call down a bolt of lightning that deals electricity damage to a foe.",
        TargetMode = TargetMode.Enemies, MaxTargets = 1, Area = new AreaDefinition { RangeInFeet = 30 },
        Spell = new SpellDefinition
        {
            SpellLevel = 2,
            Traditions = new List<SpellcastingTradition> { SpellcastingTradition.Arcane, SpellcastingTradition.Primal },
            DefenseType = SpellDefenseType.BasicSave, SaveType = SavingThrow.Reflex,
            DamageFormula = new DiceFormula(4, 12, 0), DamageType = DamageType.Electricity,
            HeightenIncrement = 1, HeightenBonusDamage = new DiceFormula(2, 12, 0),
        },
    };
}
