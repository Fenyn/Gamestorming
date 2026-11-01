using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowMinorMagic(string heroId)
    {
        if (Session.Progress.Run != null) return;
        var build = Session.Progress.PreviewBuild(heroId);
        if (!build.Picks.Any(pick => pick.Option == "minor-magic")) return;
        ShowMinorMagicSelection(heroId, build.MinorMagic, choice =>
        {
            var replacement = build.Copy(); replacement.MinorMagic = choice;
            Session.Progress.Builds[heroId] = replacement; Save(); ShowCharacterFeats(heroId);
        }, () => ShowCharacterFeats(heroId));
    }
    private void ShowMinorMagicSelection(string heroId, FreeplayMinorMagicChoice? initial,
        Action<FreeplayMinorMagicChoice> confirm, Action back)
    {
        var choice = initial?.Copy() ?? FreeplayMinorMagic.Default();
        var selected = new List<string>(choice.Cantrips);
        SpellcastingTradition tradition = choice.Tradition;
        CampDetail(FreeplayRoster.Find(heroId).Name, "Minor Magic");
        SetCampBack(back, "Back"); _assembly.Stage.Focus(heroId);
        var group = new ButtonGroup();
        foreach (var entry in FreeplayMinorMagic.Traditions)
            _assembly.AddChoice(_assembly.Left, entry.ToString(), "Magic tradition", "", entry == tradition, group,
                () => Guard(() => { tradition = entry; selected.Clear(); Preview(); }));
        Preview();
        void Preview()
        {
            ClearCampPreview(); CampHeading(_assembly.Right, tradition.ToString());
            CampFields(_assembly.Right, new("Cantrips", $"{selected.Count} / 2"), new("Casting ability", "Charisma"), new("Proficiency", "Trained"));
            foreach (var spell in FreeplayMinorMagic.Pool(tradition))
            {
                string id = spell.SpellId; bool chosen = selected.Contains(id);
                Button(_assembly.Right, $"{spell.ActionName}\n{(chosen ? "Selected" : "Select")}", () =>
                {
                    if (!selected.Remove(id) && selected.Count < 2) selected.Add(id);
                    Preview();
                }, spell.Description, !chosen && selected.Count >= 2);
            }
            Button(_assembly.Right, "Confirm selection", () =>
            {
                var result = new FreeplayMinorMagicChoice(tradition, selected.ToArray());
                if (FreeplayMinorMagic.IsValid(result)) confirm(result);
            }, disabled: selected.Count != 2);
        }
    }
}
