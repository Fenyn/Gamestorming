using Godot;
using PF2e.Core;

namespace Ungilded.UI;

/// <summary>One hero's numbers, to read only: HP across the top, AC and the four checks in a row, then
/// the gear. The top edge stays put and the page grows down.</summary>
public partial class PartyStatusPage : PanelContainer
{
    [Export] public PackedScene GearScene { get; set; } = null!;
    [Export] public ItemIconCatalog? Icons { get; set; }

    private Label _class = null!, _level = null!, _conditions = null!;
    private RollLabel _hp = null!;
    private ProgressBar _bar = null!;
    private VBoxContainer _gear = null!;

    public PartyHeader Header { get; private set; } = null!;
    public HeroSheet? Sheet { get; private set; }

    public override void _Ready()
    {
        Header = GetNode<PartyHeader>("%SheetHeader");
        _class = GetNode<Label>("%Class");
        _level = GetNode<Label>("%Level");
        _hp = GetNode<RollLabel>("%Hp");
        _bar = GetNode<ProgressBar>("%HpBar");
        _conditions = GetNode<Label>("%Conditions");
        _gear = GetNode<VBoxContainer>("%Gear");
    }

    /// <param name="roll">Count from the numbers on the page to the hero's.</param>
    public void Show(ICharacter hero, bool roll)
    {
        var sheet = Sheet = HeroSheet.Of(hero);
        _class.Text = sheet.ClassName;
        _level.Text = $"Level {sheet.Level}";
        _hp.Set($"{sheet.Hp}/{sheet.MaxHp}", roll);
        _bar.MaxValue = sheet.MaxHp;
        MenuMotion.Fill(_bar, sheet.Hp, roll);
        _bar.ThemeTypeVariation = ThemeNames.HpBarFor(sheet.MaxHp > 0 ? sheet.Hp / (float)sheet.MaxHp : 0f);
        _conditions.Text = sheet.Conditions;
        _conditions.Visible = sheet.Conditions.Length > 0;
        GetNode<StatEmblem>("%Ac").Show(sheet.Ac.ToString(), roll);
        GetNode<StatEmblem>("%Fortitude").Show(HeroSheet.Signed(sheet.Fortitude), roll);
        GetNode<StatEmblem>("%Reflex").Show(HeroSheet.Signed(sheet.Reflex), roll);
        GetNode<StatEmblem>("%Will").Show(HeroSheet.Signed(sheet.Will), roll);
        GetNode<StatEmblem>("%Perception").Show(HeroSheet.Signed(sheet.Perception), roll);
        ShowGear(sheet);
        // A shorter hero must not keep the last one's height.
        Size = new Vector2(Size.X, 0);
    }

    private void ShowGear(HeroSheet sheet)
    {
        foreach (var child in _gear.GetChildren())
        {
            _gear.RemoveChild(child);
            child.QueueFree();
        }
        foreach (var line in sheet.Gear)
        {
            var row = GearScene.Instantiate<GearRow>();
            _gear.AddChild(row);
            row.Show(line, Icons?.For(line.ItemId));
        }
        GetNode<Control>("%Rule").Visible = _gear.Visible = sheet.Gear.Count > 0;
    }
}
