using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay;

/// <summary>A wizard's spellbook and daily preparation choices. Spell ids are base ids without a rank suffix.</summary>
public sealed class FreeplayWizardBook
{
    /// <summary>Cantrips from the class allowance.</summary>
    public List<string> Cantrips { get; set; } = new();
    /// <summary>Leveled spells from the class allowance, curriculum spells included.</summary>
    public List<string> Spells { get; set; } = new();
    /// <summary>Spells added with Learn a Spell. They use no allowance.</summary>
    public List<string> Learned { get; set; } = new();
    /// <summary>Failed Learn a Spell attempts and the party level they happened at. A retry waits for a higher level.</summary>
    public List<FreeplayLearnFailure> Failed { get; set; } = new();
    /// <summary>Spell Blending trades for daily preparations. Null keeps the class default.</summary>
    public List<FreeplayBlend>? Blends { get; set; }
    /// <summary>Split Slot: the slot that also holds a second spell, and that spell. Null when no slot is split.</summary>
    public FreeplaySplit? Split { get; set; }

    public FreeplayWizardBook Copy() => new()
    {
        Split = Split, Cantrips = Cantrips.ToList(), Spells = Spells.ToList(), Learned = Learned.ToList(),
        Failed = Failed.Select(f => f with { }).ToList(), Blends = Blends?.Select(b => b with { }).ToList(),
    };
}

public sealed record FreeplayBlend(int SacrificeRank, int BonusRank);

public sealed record FreeplayLearnFailure(string SpellId, int Level);

public sealed record FreeplaySplit(int Rank, int Slot, string SpellId);
