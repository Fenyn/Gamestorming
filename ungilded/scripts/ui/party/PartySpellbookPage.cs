using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Content;
using Ungilded.Data;

namespace Ungilded.UI;

/// <summary>A caster's spells as an open book: one section's spells on the left page, the lit spell on the right.</summary>
public partial class PartySpellbookPage : Control
{
    private static readonly string[] Facts = { "Area", "Range", "Damage", "Healing", "Defense" };

    [Export] public SpellIconCatalog Icons { get; set; } = null!;
    [Export] public PackedScene TabScene { get; set; } = null!;
    [Export] public PackedScene FactScene { get; set; } = null!;
    [Export] public int MostRows { get; set; }
    [Export] public float RowHeight { get; set; }

    private IReadOnlyList<SpellSection> _sections = Array.Empty<SpellSection>();
    private Container _tabs = null!, _facts = null!;
    private Label _name = null!, _cost = null!, _text = null!;
    private TextureRect _picture = null!;
    private RowScroll _scroll = null!;
    private Control _left = null!, _right = null!;
    private int _section;

    public PartyHeader Header { get; private set; } = null!;
    public PartyRowList List { get; private set; } = null!;
    public IReadOnlyList<SpellSection> Sections => _sections;
    public SpellSection Section => _sections[_section];
    public string LitSpell => _name.Text;

    public override void _Ready()
    {
        Header = GetNode<PartyHeader>("%SpellHeader");
        List = GetNode<PartyRowList>("%SpellRows");
        _tabs = GetNode<Container>("%SpellTabs");
        _scroll = GetNode<RowScroll>("%SpellScroll");
        _name = GetNode<Label>("%SpellName");
        _cost = GetNode<Label>("%SpellCost");
        _text = GetNode<Label>("%SpellText");
        _picture = GetNode<TextureRect>("%SpellPicture");
        _facts = GetNode<Container>("%SpellFacts");
        _left = GetNode<Control>("%LeftPage");
        _right = GetNode<Control>("%RightPage");
        // Wrapped words ask for too much height until they know their width, so the page takes its own height back.
        float height = _right.Size.Y;
        _right.MinimumSizeChanged += () => _right.SetDeferred(Control.PropertyName.Size, new Vector2(_right.Size.X, height));
        List.Lit += ShowSpell;
    }

    public void Enter()
    {
        MenuMotion.SlideIn(GetNode<Control>("%Strip"));
        MenuMotion.SlideIn(_left, 1);
        MenuMotion.SlideIn(_right, 3);
        GetNode<AccentRule>("%SpellAccent").Wipe();
        List.Enter();
    }

    public void Show(ICharacter hero)
    {
        _sections = SpellSections.Of(hero);
        // Open on the spells that spend slots. The cantrips are one page back.
        Open(Math.Max(0, _sections.ToList().FindIndex(s => s.Most > 0)));
    }

    /// <summary>Turn to the next section that way.</summary>
    public void Turn(int by)
    {
        if (_sections.Count < 2) return;
        Open(Mathf.PosMod(_section + by, _sections.Count));
        List.Enter();
    }

    private void Open(int section)
    {
        _section = section;
        foreach (var child in _tabs.GetChildren())
        {
            _tabs.RemoveChild(child);
            child.QueueFree();
        }
        for (int i = 0; i < _sections.Count; i++)
        {
            int at = i;
            var tab = TabScene.Instantiate<SpellTab>();
            _tabs.AddChild(tab);
            tab.Show(_sections[i], i == section);
            tab.Clicked += () => Turn(at - _section);
        }
        var spells = Section.Spells;
        _scroll.Fit(spells.Count, MostRows, RowHeight);
        List.SetRows(spells.Count, (row, i) =>
        {
            row.Text = WithoutRank(spells[i].Spell.ActionName);
            row.Icon = Icons.ForSpell(spells[i].Spell.SpellId);
            row.CountText = spells[i].Ready is { } ready ? $"{ready}" : "";
            row.Dim = Section.Most > 0 && (spells[i].Ready ?? Section.Left) == 0;
        });
    }

    private void ShowSpell(int index)
    {
        _scroll.Reveal(index);
        var spell = Section.Spells[index].Spell;
        var detail = ActionDetails.ForSpell(spell);
        _name.Text = WithoutRank(detail.Name);
        _cost.Text = Cost(detail);
        _text.Text = detail.Description;
        _picture.Texture = Icons.ForSpell(spell.SpellId);
        var facts = detail.Fields.Where(f => Facts.Contains(f.Label)).ToList();
        for (int i = _facts.GetChildCount(); i < facts.Count; i++) _facts.AddChild(FactScene.Instantiate());
        for (int i = 0; i < _facts.GetChildCount(); i++)
        {
            var row = _facts.GetChild<Control>(i);
            row.Visible = i < facts.Count;
            if (i < facts.Count) (row.GetNode<Label>("%Name").Text, row.GetNode<Label>("%Value").Text) = (facts[i].Label, facts[i].Value);
        }
    }

    /// <summary>The strip already names the rank.</summary>
    private static string WithoutRank(string spell) => spell.Split(" (rank")[0];

    private static string Cost(ActionDetail detail) => detail.Use switch
    {
        ActionUseKind.Reaction => "Reaction",
        ActionUseKind.FreeAction => "Free action",
        _ => detail.CostRange is { } range ? $"{range.Least} to {range.Most} actions" : detail.ActionCost == 1 ? "1 action" : $"{detail.ActionCost} actions",
    };
}
