using System.Collections.Generic;
using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>The creatures the party knows something about, and the lit one's facts.</summary>
public partial class PartyJournalPage : HBoxContainer
{
    private Label _name = null!, _known = null!;
    private VBoxContainer _facts = null!;
    private Control _seal = null!;
    private IReadOnlyList<JournalGroupView> _creatures = new List<JournalGroupView>();

    public PartyRowList List { get; private set; } = null!;

    public override void _Ready()
    {
        List = GetNode<PartyRowList>("%CreatureRows");
        _name = GetNode<Label>("%CreatureName");
        _known = GetNode<Label>("%CreatureKnown");
        _facts = GetNode<VBoxContainer>("%CreatureFacts");
        _seal = GetNode<Control>("%CreatureSeal");
        List.Lit += ShowCreature;
    }

    public void Show(IReadOnlyList<JournalGroupView> creatures)
    {
        _creatures = creatures;
        List.SetRows(creatures.Count, (row, i) => (row.Text, row.Marked) = (creatures[i].Name, creatures[i].Complete));
    }

    private void ShowCreature(int index)
    {
        var creature = _creatures[index];
        _name.Text = creature.Name;
        _known.Text = $"{creature.LevelText}   {creature.KnownText}";
        _seal.Visible = creature.Complete;
        foreach (var child in _facts.GetChildren())
        {
            _facts.RemoveChild(child);
            child.QueueFree();
        }
        foreach (var fact in creature.Facts)
            _facts.AddChild(new Label
            {
                Text = fact.Text,
                ThemeTypeVariation = fact.Known ? ThemeNames.PartyText : ThemeNames.PartyMuted,
                AutowrapMode = TextServer.AutowrapMode.WordSmart,
            });
    }
}
