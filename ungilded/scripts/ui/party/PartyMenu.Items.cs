using System;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Content;

namespace Ungilded.UI;

/// <summary>Items: choose one from a hero's bag, then the hero who drinks it or takes it. The choice
/// stays open while the bag still holds the item and somebody can use it.</summary>
public partial class PartyMenu
{
    /// <summary>Whose bag the item comes from.</summary>
    private int _holder;

    /// <summary>A hero drank an item or handed one over.</summary>
    public event Action? PartyChanged;

    private ICharacter Holder => Party[_holder];

    private void ShowBag(bool keep)
    {
        _holder = Stage.Index;
        Items.Header.Show(Party.Select(h => h.Name).ToList(), _holder);
        Items.Show(Holder, keep);
    }

    private bool Helps(int hero) => Items.LitItem is { } item && FieldItems.CanUse(item.Id, Party[hero]);

    private bool AnyoneHelped => Enumerable.Range(0, Party.Count).Any(Helps);

    private bool CanGiveLit => Party.Count > 1 && Items.LitItem is { } item && FieldItems.CanGive(item.Id);

    private void BeginUse()
    {
        if (Page is not PartyPage.Items) EndPick();
        if (!AnyoneHelped) return;
        ShowPage(PartyPage.Use);
        PointAtWorstHurt(Helps);
        ShowPick();
    }

    /// <summary>The hero who has lost the largest share of HP is the likely choice.</summary>
    private void PointAtWorstHurt(Func<int, bool> helped)
        => Stage.Point(Enumerable.Range(0, Party.Count).Where(helped).MinBy(i => Party[i].Health.CurrentHP / (float)Party[i].Health.MaxHP));

    private void BeginGive()
    {
        if (!CanGiveLit) return;
        ShowPage(PartyPage.Give);
        StepHero(1);
    }

    private void ShowPick()
    {
        var item = Items.LitItem!;
        if (Page == PartyPage.Use) Stage.ShowPlates(gain: i => FieldItems.CanUse(item.Id, Party[i]) ? FieldItems.MostHealing(item.Id, Party[i]) : 0);
        else Stage.ShowPlates(icon: Items.Icons.For(item.Id), count: CountText);
        ShowHints();

        string CountText(int hero)
        {
            int now = FieldItems.CountOf(Party[hero], item.Id);
            int then = hero == _holder ? now - 1 : hero == Stage.Index ? now + 1 : now;
            return then == now ? $"{now}" : $"{now} → {then}";
        }
    }

    private void EndPick()
    {
        Stage.ShowPlates();
        if (Stage.Index != _holder) Stage.Point(_holder);
        Page = PartyPage.Items;
        Items.List.Active = true;
        ShowBag(keep: true);
        ShowHints();
    }

    private void Confirm()
    {
        if (Items.LitItem is not { } item) return;
        int hero = Stage.Index;
        if (Page == PartyPage.Use)
        {
            if (FieldItems.Use(Holder, item.Id, Party[hero]) is not { } healed) return;
            Stage.ShowPlates();
            Stage.Figures[hero].Pop($"+{healed}");
        }
        else if (!FieldItems.Give(Holder, item.Id, Party[hero])) return;
        PartyChanged?.Invoke();

        Items.Show(Holder, keep: true);
        bool again = Items.LitItem?.Id == item.Id && (Page == PartyPage.Give || AnyoneHelped);
        if (again) ShowPick();
        else EndPick();
    }
}
