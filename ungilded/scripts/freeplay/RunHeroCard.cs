using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>One hero on the expedition screen: name and class, an HP bar, the hero's condition marks, the held light,
/// spell resources for a caster, and a row the director fills with the hero's out-of-combat actions.</summary>
public partial class RunHeroCard : PanelContainer
{
    [Export] public ConditionIconSet? Icons { get; set; }
    [Export] public int MarkIconSize { get; set; } = 32;

    /// <summary>Icons before "+N".</summary>
    [Export] public int MaxMarks { get; set; } = 6;

    /// <summary>Buttons before the second row; a fifth cuts the words on all of them.</summary>
    [Export] public int ActionsPerRow { get; set; } = 4;

    [Export] public Color DeadInk { get; set; } = Colors.White;
    [Export] public Color DeadPanel { get; set; } = Colors.White;

    private Label _name = null!, _class = null!, _health = null!, _casting = null!, _light = null!, _diseases = null!;
    private ProgressBar _bar = null!;
    private HBoxContainer _marks = null!;

    private HBoxContainer _more = null!;

    public HBoxContainer Actions { get; private set; } = null!;

    /// <summary>The row the next action button goes in.</summary>
    public HBoxContainer NextActions
    {
        get
        {
            if (Actions.GetChildCount() < ActionsPerRow) return Actions;
            _more.Visible = true;
            return _more;
        }
    }

    /// <summary>The icon key of each mark drawn, in order. Spikes read them.</summary>
    public IReadOnlyList<string> MarkKeys { get; private set; } = System.Array.Empty<string>();

    /// <summary>The marks row's hover.</summary>
    public string MarksHover => _marks.TooltipText;

    public override void _Ready()
    {
        _name = GetNode<Label>("%HeroName");
        _class = GetNode<Label>("%HeroClass");
        _health = GetNode<Label>("%HealthText");
        _casting = GetNode<Label>("%Casting");
        _light = GetNode<Label>("%Light");
        _diseases = GetNode<Label>("%Diseases");
        _bar = GetNode<ProgressBar>("%HealthBar");
        _marks = GetNode<HBoxContainer>("%Marks");
        Actions = GetNode<HBoxContainer>("%Actions");
        _more = GetNode<HBoxContainer>("%MoreActions");
        Actions.ChildEnteredTree += FitLongestWord;
        _more.ChildEnteredTree += FitLongestWord;
    }

    /// <summary>A button wraps between words, so it needs the width of its longest one.</summary>
    private static void FitLongestWord(Node node)
    {
        if (node is not Button button) return;
        var font = button.GetThemeFont("font");
        int size = button.GetThemeFontSize("font_size");
        float word = button.Text.Split(' ').Max(text => font.GetStringSize(text, fontSize: size).X);
        float width = Mathf.Ceil(word + button.GetThemeStylebox("normal").GetMinimumSize().X);
        button.CustomMinimumSize = new Vector2(Mathf.Max(button.CustomMinimumSize.X, width), button.CustomMinimumSize.Y);
    }

    /// <summary>Fill the card. An empty <paramref name="casting"/> hides the spell line and an empty
    /// <paramref name="light"/> hides the light line; <paramref name="lightTip"/> is its hover. <paramref name="marks"/>
    /// are the hero's conditions as the combat chips show them (<see cref="ConditionMarks.For(PF2e.Core.ICharacter)"/>),
    /// with the chips' hover: each mark's label and description. <paramref name="diseases"/> has a line for each disease, and an
    /// empty one hides it. A dead hero's card has the mark, with <paramref name="fateHover"/>, in place of the rest.</summary>
    public void Present(string name, string heroClass, int hp, int maxHp, string casting, string light = "", string lightTip = "",
        IReadOnlyList<ConditionMarkView>? marks = null, string diseases = "", string diseasesTip = "", HeroFate fate = HeroFate.Well, string fateHover = "")
    {
        bool dead = fate == HeroFate.Dead;
        if (dead) (casting, light, diseases, marks) = ("", "", "", null);
        GetNode<FateMark>("%Fate").Present(fate, hover: fateHover);
        _health.Visible = _bar.Visible = Actions.Visible = !dead;
        _name.Modulate = _class.Modulate = dead ? DeadInk : Colors.White;
        SelfModulate = dead ? DeadPanel : Colors.White;
        _name.Text = name;
        _class.Text = heroClass;
        _health.Text = $"{hp} / {maxHp} HP";
        _bar.MaxValue = maxHp;
        _bar.Value = hp;
        _casting.Text = casting;
        _casting.Visible = casting.Length > 0;
        _light.Text = light;
        _light.TooltipText = lightTip;
        _light.Visible = light.Length > 0;
        _diseases.Text = diseases;
        _diseases.TooltipText = diseasesTip;
        _diseases.Visible = diseases.Length > 0;
        marks ??= System.Array.Empty<ConditionMarkView>();
        ConditionMarkRow.Fill(_marks, marks, Icons, MaxMarks, MarkIconSize);
        _marks.TooltipText = string.Join("\n", marks.Select(m => $"{m.Label}: {m.Description}"));
        MarkKeys = marks.Select(m => m.IconKey).ToArray();
    }
}
