using System.Linq;
using Godot;
using PF2e.Actions;
using PF2e.Spellcasting.Prepared;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>The map's Spellbook screen: the wizard's book by rank, free picks, and Learn a Spell at a merchant.</summary>
public partial class FreeplayDirector
{
    private const string FreePicksHover = "Each level adds two spells of any rank you can cast. Each new rank adds one curriculum spell.";
    private const string LearnHover = "Arcana check against the rank's DC. A success costs the full price; a critical success or critical failure costs half.";

    internal void ShowWizardSpellbook(string heroId, string? spellId = null)
    {
        Clear(); PresentRunStats(Session.Run);
        ResetRunBrowseScrolls();
        _heading.Text = "Spellbook";
        PrimaryButton("Map", ShowRun);
        FooterButton("Prepare", () => ShowPreparation(heroId));
        var hero = Session.Heroes.FirstOrDefault(h => h.Id == heroId);
        var book = Session.WizardBook(heroId);
        if (hero == null || book == null) { _rightColumn.Visible = false; return; }

        var tally = FreeplayPreparation.Tally(book, hero);
        CampHeading(_left, hero.Name);
        AddPairs(_left, ("Cantrips", $"{tally.CantripsUsed} / {tally.CantripsAllowed}", ""),
            ("Spells", $"{tally.GeneralUsed} / {tally.GeneralAllowed}", FreePicksHover),
            ("Curriculum", $"{tally.CurriculumUsed.Sum()} / {tally.CurriculumAllowed.Sum()}", FreePicksHover),
            ("Learned", $"{book.Learned.Count}", LearnHover),
            ("Free picks", $"{tally.CantripsRemaining + tally.GeneralRemaining}", FreePicksHover));

        var casting = hero.Spellcasting;
        foreach (var group in casting.Spellbook.GroupBy(s => s.Spell.IsCantrip ? 0 : s.Spell.SpellLevel).OrderBy(g => g.Key))
        {
            CampHeading(_middle, group.Key == 0 ? "Cantrips" : $"Rank {group.Key}");
            foreach (var spell in group.OrderBy(s => s.ActionName))
            {
                string source = book.Learned.Contains(spell.SpellId) ? "Learned"
                    : PreparedSpellbook.IsCurriculum(casting.SchoolSlotSchool, spell) ? "Curriculum" : "";
                AddPairs(_middle, (spell.ActionName, source, spell.Description ?? ""));
            }
        }

        var candidates = Session.LearnableSpells(heroId);
        var grantable = Session.GrantableSpells(heroId).Select(s => s.SpellId).ToHashSet();
        var selected = candidates.FirstOrDefault(s => s.SpellId == spellId) ?? candidates.FirstOrDefault(s => grantable.Contains(s.SpellId))
            ?? candidates.FirstOrDefault();
        if (selected == null) { _rightColumn.Visible = false; return; }
        int rank = selected.Spell.IsCantrip ? 0 : selected.Spell.SpellLevel;
        CampHeading(_right, selected.ActionName).TooltipText = selected.Description ?? "";
        CampFields(_right, new DetailFieldValue("Rank", rank == 0 ? "Cantrip" : $"{rank}"),
            new DetailFieldValue("Cost", $"{LearnSpellRules.Cost(rank)} gold"), new DetailFieldValue("DC", $"{LearnSpellRules.Dc(rank)}"));
        bool free = grantable.Contains(selected.SpellId);
        Button(_right, "Add", () => { if (Session.AddToSpellbook(heroId, selected.SpellId)) Save(); ShowWizardSpellbook(heroId); },
            free ? "" : "No free pick for this rank.", !free || !Session.CanStudy);
        bool blocked = Session.LearnBlocked(heroId, selected.SpellId);
        Button(_right, "Learn a Spell", () =>
            {
                if (Session.LearnSpell(heroId, selected.SpellId) != null) Save();
                ShowWizardSpellbook(heroId, selected.SpellId);
            }, blocked ? "Failed at this level." : Session.CanLearnSpells ? LearnHover : "Needs a merchant.",
            !Session.CanLearnSpells || blocked || Session.Run.Gold < LearnSpellRules.Cost(rank));

        CampHeading(_right, "Arcane spells");
        var choices = new ButtonGroup();
        foreach (var spell in candidates)
        {
            var row = _assembly.AddChoice(_right, spell.ActionName, spell.Spell.IsCantrip ? "Cantrip" : $"Rank {spell.Spell.SpellLevel}",
                grantable.Contains(spell.SpellId) ? "Free pick" : "", spell == selected, choices,
                () => Guard(() => ShowWizardSpellbook(heroId, spell.SpellId)), spell.Description ?? "");
            row.Name = $"BookChoice_{spell.SpellId}";
        }
    }
}
