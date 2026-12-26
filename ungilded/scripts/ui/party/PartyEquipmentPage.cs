using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Content;

namespace Ungilded.UI;

/// <summary>What one hero wears: a row for each slot, the numbers the gear comes to under them, and beside them the
/// party's spare gear for the lit slot while the player chooses.</summary>
public partial class PartyEquipmentPage : Control
{
    private const string Empty = "Empty";

    [Export] public ItemIconCatalog Icons { get; set; } = null!;
    [Export] public PackedScene NumberScene { get; set; } = null!;

    private Control _slotsPanel = null!, _numbersPanel = null!, _choicePanel = null!;
    private Label _slotName = null!;
    private VBoxContainer _numbers = null!;
    private ICharacter _hero = null!;
    private IReadOnlyList<ICharacter> _party = Array.Empty<ICharacter>();
    private IReadOnlyList<GearChoice> _choices = Array.Empty<GearChoice>();
    private bool _choosing;

    public PartyHeader Header { get; private set; } = null!;
    public PartyRowList Slots { get; private set; } = null!;
    public PartyRowList Choices { get; private set; } = null!;
    public GearSlot LitSlot => FieldGear.Slots[Slots.Index];
    public bool CanChange => _choices.Count > 0;
    /// <summary>The words for taking off what the lit slot holds.</summary>
    public string TakeOff => LitSlot == GearSlot.Armor ? "Take off" : "Put away";
    public GearChoice? LitChoice => _choosing && Choices.Index < _choices.Count ? _choices[Choices.Index] : null;
    public IEnumerable<string> Lines => _numbers.GetChildren().OfType<GearNumberRow>().Where(r => r.Visible).Select(r => $"{r.Label} {r.Shown}");

    /// <summary>Choosing a piece for the lit slot. The slot keeps an outline while the bar is on the choices.</summary>
    public bool Choosing
    {
        get => _choosing;
        set
        {
            bool opened = value && !_choosing;
            _choosing = value;
            Slots.Active = !value;
            Choices.Active = value;
            _choicePanel.Visible = value;
            if (value) ShowChoices();
            if (!opened) return;
            MenuMotion.SlideIn(_choicePanel);
            Choices.Enter();
            GetNode<AccentRule>("%ChoiceAccent").Wipe();
        }
    }

    public override void _Ready()
    {
        Header = GetNode<PartyHeader>("%GearHeader");
        Slots = GetNode<PartyRowList>("%SlotRows");
        Choices = GetNode<PartyRowList>("%ChoiceRows");
        _slotsPanel = GetNode<Control>("%Slots");
        _numbersPanel = GetNode<Control>("%NumbersPanel");
        _choicePanel = GetNode<Control>("%Choices");
        _slotName = GetNode<Label>("%SlotName");
        _numbers = GetNode<VBoxContainer>("%Numbers");
        Slots.Lit += _ => _choices = FieldGear.Choices(_hero, LitSlot, _party);
        Choices.Lit += _ => ShowNumbers(roll: false);
    }

    public void Enter()
    {
        MenuMotion.SlideIn(_slotsPanel);
        MenuMotion.SlideIn(_numbersPanel, 2);
        Slots.Enter();
        GetNode<AccentRule>("%GearAccent").Wipe();
    }

    /// <param name="keep">Light the same slot as before.</param>
    /// <param name="roll">Count from the numbers on the page to the hero's.</param>
    public void Show(ICharacter hero, IReadOnlyList<ICharacter> party, bool keep, bool roll)
    {
        (_hero, _party) = (hero, party);
        Slots.SetRows(FieldGear.Slots.Count, FillSlot, keep ? Slots.Index : 0);
        ShowNumbers(roll);
    }

    private void FillSlot(PartyRow row, int index)
    {
        var slot = FieldGear.Slots[index];
        var item = FieldGear.Worn(_hero, slot) ?? (slot == GearSlot.Weapon ? FieldGear.Striking(_hero) : null);
        ((GearSlotRow)row).Show(slot.ToString(), item?.ItemName ?? Empty, item == null ? null : Icons.For(FieldGear.PictureOf(item)));
        row.Dim = item == null;
    }

    private void ShowChoices()
    {
        _slotName.Text = LitSlot.ToString();
        Choices.SetRows(_choices.Count, (row, i) =>
        {
            var (item, holder) = _choices[i];
            row.Text = item?.ItemName ?? TakeOff;
            row.Icon = item == null ? null : Icons.For(item.ItemId);
            row.CountText = holder == null || ReferenceEquals(holder, _hero) ? "" : holder.Name;
        });
    }

    /// <summary>The hero's numbers, each beside what the lit choice would make it.</summary>
    private void ShowNumbers(bool roll)
    {
        var changes = LitChoice is { } choice ? FieldGear.Preview(_hero, LitSlot, choice) : Array.Empty<GearChange>();
        var main = GearReading.Of(_hero).Main;
        var more = changes.Where(c => main.All(m => m.Label != c.Label)).ToList();
        for (int i = _numbers.GetChildCount(); i < main.Count + more.Count; i++) _numbers.AddChild(NumberScene.Instantiate());
        for (int i = 0; i < _numbers.GetChildCount(); i++)
        {
            var row = _numbers.GetChild<GearNumberRow>(i);
            row.Visible = i < main.Count + more.Count;
            if (!row.Visible) continue;
            var change = i < main.Count ? changes.FirstOrDefault(c => c.Label == main[i].Label) : more[i - main.Count];
            if (change != null) row.ShowChange(change);
            else row.ShowValue(main[i].Label, main[i].Value, roll);
        }
    }
}
