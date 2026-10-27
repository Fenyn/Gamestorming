using System;
using System.Collections.Generic;
using PF2e.CharacterComponents;
using PF2e.Classes;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents;

namespace Ungilded.Characters;

/// <summary>Content choices for a humanoid PC at level 1. Callers own level-up and daily preparation.</summary>
public sealed class CharacterBuildSpec
{
    public string Id { get; init; } = "";
    public string Name { get; init; } = "";
    public int TeamId { get; init; } = 1;
    public ClassDefinition Class { get; init; } = null!;
    public AncestryDefinition? Ancestry { get; init; }
    public HeritageDefinition? Heritage { get; init; }
    public BackgroundDefinition? Background { get; init; }
    public int Strength { get; init; } = 10;
    public int Dexterity { get; init; } = 10;
    public int Constitution { get; init; } = 10;
    public int Intelligence { get; init; } = 10;
    public int Wisdom { get; init; } = 10;
    public int Charisma { get; init; } = 10;
    public int BaseSpeedInFeet { get; init; } = 25;
    public CharacterBuildChoices BuildChoices { get; init; } = new();
    public WeaponDefinition? MainHand { get; init; }
    public WeaponDefinition? OffHand { get; init; }
    public ArmorDefinition? Armor { get; init; }
    public ShieldDefinition? Shield { get; init; }
    public IReadOnlyList<Skill> TrainedSkills { get; init; } = Array.Empty<Skill>();
    public IReadOnlyList<string> TrainedLores { get; init; } = Array.Empty<string>();

    /// <summary>School and font features require their caster component before they grant.</summary>
    public Action<PF2eCharacter, PF2eCharacterStats>? ConfigureSpellcasting { get; init; }

    /// <summary>Runs after skill training so feat prerequisites see the completed skill choices.</summary>
    public Func<PF2eCharacter, IEnumerable<CharacterFeature>>? ChooseFeats { get; init; }
}
