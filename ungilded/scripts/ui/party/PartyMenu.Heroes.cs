using System;
using System.Linq;
using Godot;
using Ungilded.Story;

namespace Ungilded.UI;

/// <summary>The two pages that only some heroes have: Level Up for a hero with a level waiting, and the Spellbook
/// for a caster. Turning to the next hero passes over the others.</summary>
public partial class PartyMenu
{
    public PartyLevelPage LevelUp { get; private set; } = null!;
    public PartySpellbookPage Spellbook { get; private set; } = null!;

    private void WireHeroPages()
    {
        LevelUp = GetNode<PartyLevelPage>("%LevelPage");
        Spellbook = GetNode<PartySpellbookPage>("%SpellbookPage");
        LevelUp.Header.KeyClicked += OnKey;
        LevelUp.List.Chosen += _ => AcceptLevel();
        LevelUp.Gained += OnGained;
        Spellbook.Header.KeyClicked += OnKey;
    }

    /// <summary>Whether <paramref name="hero"/> has anything on <paramref name="page"/>.</summary>
    private bool Has(PartyPage page, int hero) => page switch
    {
        PartyPage.LevelUp => _source.LevelsOf(Party[hero]) is { Waiting: > 0 },
        PartyPage.Spellbook => Party[hero].Spellcasting != null,
        _ => true,
    };

    private bool AnyoneHas(PartyPage page) => Enumerable.Range(0, Party.Count).Any(i => Has(page, i));

    /// <summary>Bring forward the first hero the page is about, unless the one in front is.</summary>
    private void FaceOwner(PartyPage page)
    {
        if (!Has(page, Stage.Index)) Stage.Point(Enumerable.Range(0, Party.Count).First(i => Has(page, i)));
    }

    private int NextOwner(PartyPage page, int by)
    {
        int next = Stage.Index;
        do next = Mathf.PosMod(next + by, Party.Count);
        while (next != Stage.Index && !Has(page, next));
        return next;
    }

    private void ShowOwner(PartyHeader header)
    {
        var owners = Enumerable.Range(0, Party.Count).Where(i => i == Stage.Index || Has(Page, i)).ToList();
        header.Show(owners.Select(i => Party[i].Name).ToList(), owners.IndexOf(Stage.Index));
    }

    private void ShowLevel()
    {
        LevelUp.Show(Stage.Pointed, _source.LevelsOf(Stage.Pointed)!);
        ShowOwner(LevelUp.Header);
    }

    private void ShowSpells()
    {
        ShowOwner(Spellbook.Header);
        Spellbook.Show(Stage.Pointed);
    }

    private void AcceptLevel()
    {
        if (LevelUp.Accept()) ShowHints();
        else if (!AnyoneHas(PartyPage.LevelUp)) ShowPage(PartyPage.Main);
        else
        {
            FaceOwner(PartyPage.LevelUp);
            ShowLevel();
            LevelUp.Enter();
            ShowHints();
        }
    }

    private void BackFromLevel()
    {
        if (LevelUp.StepBack()) ShowHints();
        else ShowPage(PartyPage.Main);
    }

    private void OnGained()
    {
        Stage.ShowPlates();
        Stage.Figures[Stage.Index].Celebrate();
        PartyChanged?.Invoke();
    }
}
