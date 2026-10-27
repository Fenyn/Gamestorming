using System;
using Godot;
using PF2e.Data;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private void ShowEvolutionSelection(FreeplayBuild build, Action<DamageType> confirm, Action back)
    {
        CampDetail(FreeplayRoster.Find(build.HeroId).Name, "Elemental Evolution");
        SetCampBack(back, "Back"); _assembly.Stage.Focus(build.HeroId);
        var group = new ButtonGroup();
        foreach (var damage in FreeplayInstincts.EvolutionChoices(build.InstinctChoice))
            _assembly.AddChoice(_assembly.Left, damage.ToString(), "Secondary Rage damage", "", damage == build.ElementalEvolutionDamage,
                group, () => Guard(() => Preview(damage)));
        Preview(FreeplayInstincts.EvolutionDamage(build.InstinctChoice, build.ElementalEvolutionDamage));
        void Preview(DamageType damage)
        {
            ClearCampPreview(); CampHeading(_assembly.Right, damage.ToString());
            Button(_assembly.Right, "Confirm selection", () => confirm(damage),
                "Each time you Rage, choose your primary damage type or this secondary type.");
        }
    }
}
