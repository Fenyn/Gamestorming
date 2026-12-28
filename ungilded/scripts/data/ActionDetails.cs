using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using PF2e.Actions;
using PF2e.Data;
using Ungilded.Rules;

namespace Ungilded.Data;

/// <summary>Copies structured action data and authored host rules into passive card data.</summary>
public static partial class ActionDetails
{
    public static ActionDetail ForAction(BaseAction action, int? effectiveRank = null)
    {
        if (action is SpellAction spell) return ForSpell(spell, effectiveRank: effectiveRank);
        var fields = new List<ActionDetailField>();
        if (action.Area?.RangeInFeet > 0) Add(fields, "Range", Feet(action.Area.RangeInFeet));
        if (action.Area?.HasArea == true) Add(fields, "Area", AreaText(action.Area));
        if (action.EffectiveRequiresTarget) Add(fields, "Targets", TargetText(action.EffectiveTargetMode,
            action.EffectiveMaxTargets, action.EffectiveCanTargetSelf));
        if (action.Requirements?.Count > 0)
            Add(fields, "Requirements", string.Join(action.RequirementMode == RequirementMode.AnyRequired ? " or " : "; ",
                action.Requirements.Select(ActionRequirementChecker.GetDescription)));
        if (action.UsesPerDay > 0) Add(fields, "Frequency", $"{action.UsesPerDay} per day");
        if (action.UsesPerEncounter > 0) Add(fields, "Frequency", $"{action.UsesPerEncounter} per encounter");
        var id = ActionId(action);
        if (action is ClassAction classAction)
        {
            if (classAction.Spec.Focus > 0) Add(fields, "Cost", $"{classAction.Spec.Focus} Focus Point");
            // ClassAction ranges are scan limits; the named host rules below supply weapon and eidolon reach.
            if (classAction.Spec.Range > 0 && !HostFields.ContainsKey(id))
                Add(fields, "Range", Feet(classAction.Spec.Range * 5));
        }
        if (HostFields.TryGetValue(id, out var authored))
        {
            var replaced = authored.Select(f => f.Label).ToHashSet();
            fields.RemoveAll(f => replaced.Contains(f.Label));
            fields.AddRange(authored);
        }
        Add(fields, "Critical success", action.Outcomes.CriticalSuccess);
        Add(fields, "Success", action.Outcomes.Success);
        Add(fields, "Failure", action.Outcomes.Failure);
        Add(fields, "Critical failure", action.Outcomes.CriticalFailure);
        return new()
        {
            Id = id, Name = action.ActionName ?? "", Description = action.Description ?? "",
            Use = action.IsReaction ? ActionUseKind.Reaction : action.IsFreeAction ? ActionUseKind.FreeAction : ActionUseKind.Action,
            ActionCost = action.IsReaction || action.IsFreeAction ? null : action.ActionCostCount,
            Traits = Traits(action), Fields = fields,
        };
    }

    private static string ActionId(BaseAction action)
    {
        string id = ActionIdentity.Of(action);
        return id.Length > 0 ? id : action.GetType().Name;
    }

    private static string[] Traits(BaseAction action) => action.Traits?.Traits
        .Select(t => string.IsNullOrEmpty(t.DisplayName) ? Title(t.TraitId) : t.DisplayName)
        .Where(t => !string.IsNullOrWhiteSpace(t)).Distinct(StringComparer.OrdinalIgnoreCase).ToArray() ?? [];

    private static string Title(string text) => CultureInfo.InvariantCulture.TextInfo.ToTitleCase(text.Replace('-', ' '));
    private static string Feet(int feet) => $"{feet} ft";
    private static string AreaText(AreaDefinition area) => area.Type == AreaType.Squares
        ? $"{area.SquareCount} contiguous squares"
        : $"{area.SizeInFeet} ft {area.Type.ToString().ToLowerInvariant()}";
    private static string TargetText(TargetMode mode, int count, bool self)
    {
        string noun = mode switch { TargetMode.Allies => "ally", TargetMode.Enemies => "enemy", _ => "creature" };
        string plural = noun == "enemy" ? "enemies" : noun == "ally" ? "allies" : "creatures";
        string text = count > 1 ? $"Up to {count} {plural}" : $"1 {noun}";
        return self ? text + ", including yourself" : text;
    }
    private static void Add(List<ActionDetailField> fields, string label, string? value)
    {
        if (!string.IsNullOrWhiteSpace(value)) fields.Add(Field(label, value));
    }
    private static ActionDetailField Field(string label, string value) => new(label, value, label switch
    {
        "Rank" or "Traditions" or "Relation" or "Actor" or "Actions" or "Cost" => ActionDetailGroup.Context,
        "Trigger" or "Requirements" => ActionDetailGroup.Requirements,
        "Range" or "Area" or "Targets" or "Movement" => ActionDetailGroup.Targeting,
        "1 action" or "2 actions" or "3 actions" => ActionDetailGroup.Casting,
        "Frequency" or "Duration" or "Heightened" or "Immunity" or "Afterward" or "Channel mode" => ActionDetailGroup.Limits,
        _ => ActionDetailGroup.Effect,
    });
    private static ActionDetailField[] Rows(params string[] pairs) => Enumerable.Range(0, pairs.Length / 2)
        .Select(i => Field(pairs[i * 2], pairs[i * 2 + 1])).ToArray();
}
