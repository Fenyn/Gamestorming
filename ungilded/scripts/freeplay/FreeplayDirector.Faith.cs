using System;
using Godot;
using PF2e.Data;
using PF2e.Spellcasting;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private static string AlignmentLabel(LegacyAlignment alignment)
    {
        string name = System.Text.RegularExpressions.Regex.Replace(alignment.ToString(), "([a-z])([A-Z])", "$1 $2").ToLowerInvariant();
        return char.ToUpperInvariant(name[0]) + name[1..];
    }
    public void ShowFaith(string heroId)
    {
        if (FreeplayRoster.Find(heroId).Class != "Cleric") return;
        var progress = Session.Progress; var draft = progress.PreviewBuild(heroId);
        CampDetail(FreeplayRoster.Find(heroId).Name, "Faith and divine font"); _assembly.Stage.Focus(heroId);
        SetCampBack(() => ShowCharacterFeats(heroId), "Back to loadout");
        var deities = new ButtonGroup();
        foreach (string id in FreeplayFaith.Available)
            _assembly.AddChoice(_assembly.Left, FreeplayFaith.Name(id), "", id == FreeplayFaith.Normalize(draft.Deity) ? "Assigned" : "Available",
                id == FreeplayFaith.Normalize(draft.Deity), deities, () => Guard(() =>
                {
                    draft.Deity = id; draft.Font = DivineFontType.Heal; draft.Sanctification = null;
                    draft.Alignment = null; draft.HealingFontSlots = null; Preview();
                }));
        Preview();

        void Preview()
        {
            ClearCampPreview();
            var candidate = FreeplayFaith.Change(draft, draft.Deity, draft.Font, FreeplayFaith.Sanctification(draft),
                draft.LegacyEvilAligned, draft.HealingFontSlots, progress.StartingLevel);
            var hero = PresetCharacters.BuildFreeplay(candidate, progress.StartingLevel);
            var deity = hero.BuildChoices.Deity; var font = hero.Spellcasting.DivineFont;
            CampHeading(_assembly.Right, FreeplayFaith.Name(candidate.Deity));
            CampFields(_assembly.Right, new("Favored weapon", deity.FavoredWeapon.ItemName), new("Divine skill", deity.DivineSkill.ToString()),
                new("Prepared font", $"Heal {font.GetPreparedFontSlots(DivineSpellCatalog.HealIdentity)} / Harm {font.GetPreparedFontSlots(DivineSpellCatalog.HarmIdentity)}"));
            Button(_assembly.Right, "Assign faith", () =>
            {
                if (!progress.Heroes.Contains(heroId) || progress.Run != null) return;
                progress.Builds[heroId] = candidate; Session.PrepareBuilds(); Save(); ShowCharacterFeats(heroId);
            }, disabled: !progress.Heroes.Contains(heroId) || progress.Run != null);
            CampHeading(_assembly.Right, "Divine font");
            var fonts = new ButtonGroup();
            foreach (var choice in candidate.Deity == "nethys" ? new[] { DivineFontType.Heal, DivineFontType.Harm } : [FreeplayFaith.Font(candidate)])
                _assembly.AddChoice(_assembly.Right, choice == DivineFontType.Heal ? "Healing font" : "Harmful font", "", "",
                    FreeplayFaith.Font(candidate) == choice, fonts, () => Guard(() => { draft.Font = choice; draft.HealingFontSlots = null; Preview(); }));
            if (font.IsVersatile)
            {
                CampHeading(_assembly.Right, "Font preparations"); var preparations = new ButtonGroup();
                for (int healing = 0; healing <= font.FontMaxSlots; healing++)
                {
                    int selected = healing;
                    _assembly.AddChoice(_assembly.Right, $"Heal {healing} / Harm {font.FontMaxSlots - healing}", "", "",
                        healing == FreeplayFaith.HealingSlots(candidate, hero), preparations,
                        () => Guard(() => { draft.HealingFontSlots = selected; Preview(); }));
                }
            }
            if (candidate.Deity == "nethys")
            {
                CampHeading(_assembly.Right, "Sanctification"); var sanctifications = new ButtonGroup();
                foreach (var choice in Enum.GetValues<SanctificationType>())
                    _assembly.AddChoice(_assembly.Right, choice.ToString(), "", "", choice == FreeplayFaith.Sanctification(candidate), sanctifications,
                        () => Guard(() => { draft.Sanctification = choice; Preview(); }));
            }
            CampHeading(_assembly.Right, "Legacy alignment"); var alignments = new ButtonGroup();
            foreach (var alignment in deity.AllowedFollowerAlignments)
                _assembly.AddChoice(_assembly.Right, AlignmentLabel(alignment), "", "", FreeplayFaith.Alignment(candidate) == alignment, alignments,
                    () => Guard(() => { draft.Alignment = alignment; Preview(); }),
                    "Legacy feats can require an alignment. Sanctification is a separate choice.");
            foreach (string feat in new[] { "syncretism", "splinter-faith" })
                Button(_assembly.Right, feat == "syncretism" ? "Secondary deity" : "Splinter domains", () =>
                    ShowFaithFeatSelection(candidate, feat, progress.StartingLevel, true, selection =>
                    {
                        if (!progress.Heroes.Contains(heroId) || progress.Run != null) return;
                        progress.Builds[heroId] = FreeplayDoctrines.Change(selection, selection.Doctrine, selection.DoctrineDomain, progress.StartingLevel);
                        Session.PrepareBuilds(); Save(); ShowFaith(heroId);
                    }, () => ShowFaith(heroId)), disabled: !progress.Heroes.Contains(heroId) || progress.Run != null);
            CampStats(_assembly.Right, hero);
        }
    }
}
