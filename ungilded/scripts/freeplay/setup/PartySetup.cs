using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

public enum SetupTab { Roster, Character, Build, Gear, Spells }

/// <summary>The party screen between trips: who goes, their build, gear and spells.</summary>
public partial class PartySetup : Control
{
    [Export] public PackedScene TileScene { get; set; } = null!;
    [Export] public ItemIconCatalog ItemIcons { get; set; } = null!;
    [Export] public SpellIconCatalog SpellIcons { get; set; } = null!;
    /// <summary>Where the banners stand, from the left edge of the screen.</summary>
    [Export] public float BannerLeft { get; set; }
    [Export] public float StripLeft { get; set; }
    [Export] public float BannerGap { get; set; }
    /// <summary>How many rows the build list holds before finished levels fold.</summary>
    [Export] public int BuildRows { get; set; }

    public event Action? Changed, DepartRequested, BlueprintsRequested, AchievementsRequested, BestiaryRequested, TitleRequested;

    private SetupState? _state;
    private SetupTab _tab;
    private int _place;
    private int? _opened;
    private string? _slotKey;
    private IReadOnlyList<SetupSlot> _slots = [];
    private Button[] _tabs = [];
    private HeroBanner[] _banners = [], _strips = [];
    private SetupList _list = null!;
    private ScrollContainer _listScroll = null!;
    private SetupChoicePanel _middle = null!;
    private SetupPrompt _prompt = null!;
    private Button _suggest = null!, _confirm = null!, _depart = null!;
    private KeyHintBar _hints = null!;
    private UI.NoticeLine _notice = null!;

    public SetupTab Tab => _tab;

    /// <summary>The words of the keys that open the found gear and leave the screen.</summary>
    public string LibraryWord { get; set; } = "Blueprints";
    public string LeaveWord { get; set; } = "Title";

    /// <summary>Back on the controller asks before it leaves for the title.</summary>
    public bool AsksToLeave { get; set; } = true;

    public override void _Ready()
    {
        _tabs = [GetNode<Button>("%RosterTab"), GetNode<Button>("%CharacterTab"), GetNode<Button>("%BuildTab"), GetNode<Button>("%GearTab"), GetNode<Button>("%SpellsTab")];
        _banners = GetNode("%Banners").GetChildren().OfType<HeroBanner>().ToArray();
        _strips = GetNode("%Strips").GetChildren().OfType<HeroBanner>().ToArray();
        (_list, _listScroll, _middle) = (GetNode<SetupList>("%List"), GetNode<ScrollContainer>("%ListScroll"), GetNode<SetupChoicePanel>("%Middle"));
        (_suggest, _confirm, _depart) = (GetNode<Button>("%Suggest"), GetNode<Button>("%ConfirmLevel"), GetNode<Button>("%Depart"));
        (_prompt, _hints, _notice) = (GetNode<SetupPrompt>("%Prompt"), GetNode<KeyHintBar>("%Hints"), GetNode<UI.NoticeLine>("%Notice"));
        for (int n = 0; n < _tabs.Length; n++) { var tab = (SetupTab)n; _tabs[n].Pressed += () => ShowTab(tab); }
        for (int n = 0; n < _banners.Length; n++)
        {
            int place = n;
            _banners[n].Pressed += () => ShowPlace(place);
            _strips[n].Pressed += () => ShowPlace(place);
            _banners[n].BuildRequested += () => ShowTab(SetupTab.Build);
        }
        _list.Lit += OpenSlot;
        _list.Pressed += EnterSlot;
        _middle.Done += Advance;
        _suggest.Pressed += Suggest;
        _confirm.Pressed += AskConfirm;
        _depart.Pressed += AskDepart;
        _hints.Clicked += OnAction;
        Devices.InputDevice.Watch(this, () => { if (_state != null) RenderHints(); });
    }

    public void Open(FreeplaySession session)
    {
        Show();
        ShowNotice(session.Notice, session.Died);
        _state = new SetupState(session, ItemIcons, SpellIcons);
        _state.Changed += () => Changed?.Invoke();
        if (Creating) (_place, _tab) = (session.Progress.Party.IndexOf(OwnHero.Id), SetupTab.Character);
        ShowPlace(Math.Clamp(_place, 0, Math.Max(0, session.Progress.Party.Count - 1)));
        if (Creating && session.Progress.Own!.Name.Length == 0) _middle.Enter();
    }

    /// <summary>The player makes their own hero, and nothing else is open until they are done.</summary>
    private bool Creating => _state != null && OwnHeroes.Creating(_state.Progress);

    private bool Opens(SetupTab tab) => Creating ? tab == SetupTab.Character : tab switch
    {
        SetupTab.Spells => SpellsPage.Has(_state!.Hero), SetupTab.Character => _state!.HeroId == OwnHero.Id, _ => true,
    };

    public void Close() { _prompt.Hide(); Hide(); }

    public void ShowNotice(string text, string died = "")
    {
        _notice.Present(text, died);
        _notice.Visible = text.Length > 0;
    }

    public void ShowTab(SetupTab tab)
    {
        if (_state == null || !Opens(tab)) return;
        (_tab, _slotKey, _opened, _preview) = (tab, null, null, null);
        Render();
        FocusLeft();
    }

    /// <summary>Turn to the party member in a place.</summary>
    public void ShowPlace(int place)
    {
        if (_state is not { } state || place >= state.Progress.Party.Count || Creating && state.Progress.Party[place] != OwnHero.Id) return;
        (_place, _preview, _slotKey, _opened) = (place, null, null, null);
        state.HeroId = state.Progress.Party[place];
        if (!Opens(_tab)) _tab = SetupTab.Build;
        Render();
        FocusLeft();
    }

    private void FocusLeft()
    {
        if (_tab == SetupTab.Roster) FocusTile(_state!.HeroId);
        else (_list.Row(_slotKey) ?? _list.First)?.GrabFocus();
    }

    /// <summary>Draw everything from the save.</summary>
    private void Render()
    {
        var state = _state!;
        for (int n = 0; n < _tabs.Length; n++)
        {
            _tabs[n].SetPressedNoSignal(n == (int)_tab);
            _tabs[n].Disabled = !Opens((SetupTab)n);
        }
        _tabs[(int)SetupTab.Character].Visible = state.Progress.Own != null;
        string away = Away(state);
        (_depart.Disabled, _depart.TooltipText) = (away.Length > 0, away);
        _depart.Text = DepartWord;
        if (Creating) (_depart.Disabled, _depart.TooltipText) = (state.Progress.Own!.Name.Length == 0, "");
        bool roster = _tab == SetupTab.Roster;
        GetNode<Control>("%RosterPage").Visible = roster;
        GetNode<Control>("%SlotPage").Visible = _middle.Visible = !roster;
        if (roster) RenderRoster(); else RenderSlots();
        RenderBanners();
        RenderHints();
    }

    /// <summary>A line for each thing that keeps the party in.</summary>
    private static string Away(SetupState state) => string.Join("\n", state.Progress.Party
        .Where(id => state.Standing.Absence(id) != null).Select(id => $"{FreeplayRoster.Find(id).Name}: {state.Standing.Absence(id)}")
        .Concat(state.Standing.Barred() is { } reason ? [reason] : []));

    private void RenderSlots()
    {
        var state = _state!;
        var groups = _tab switch
        {
            SetupTab.Character => CharacterPage.Groups(state), SetupTab.Build => BuildPage.Groups(state, BuildRows, _opened), SetupTab.Gear => GearPage.Groups(state), _ => SpellsPage.Groups(state),
        };
        _slots = groups.SelectMany(group => group.Slots).ToArray();
        GetNode<Label>("%HeroName").Text = state.Roster.Name;
        GetNode<Label>("%HeroClass").Text = $"{state.Roster.Class} {state.Level}";
        GetNode<Label>("%HeroXp").Text = state.Standing.ExperienceNeeded(state.HeroId) is { } needed ? $"XP {state.Standing.Experience(state.HeroId)} / {needed}" : "";
        _list.Present(groups.Select(group => new SetupSection(group.Heading, group.Slots.Select(slot => slot.Row).Concat(group.Idle).ToArray())
            { Note = group.Note, NoteTone = group.NoteTone, Columns = group.Columns }).ToArray());
        int? level = _tab == SetupTab.Build ? BuildPage.Confirmable(state) : null;
        _confirm.Visible = level != null;
        _confirm.Text = $"Confirm level {level}";
        _suggest.Visible = _tab == SetupTab.Character || _tab == SetupTab.Build && state.OpenChoices(state.HeroId) > 0;
        _suggest.Text = SuggestWord;
        var slot = _slots.FirstOrDefault(s => s.Key == _slotKey) ?? _slots.FirstOrDefault(s => s.Open) ?? _slots[0];
        OpenSlot(slot.Key);
    }

    private void OpenSlot(string key)
    {
        if (_slots.FirstOrDefault(slot => slot.Key == key) is not { } slot) return;
        bool keep = _slotKey == key;
        _slotKey = key;
        _list.Mark(key);
        _middle.Open(slot, _list.Row(key), keep);
        BorderLeft();
        RenderHints();
        CallDeferred(MethodName.RevealSlot);
    }

    private void RevealSlot() { if (_list.Row(_slotKey) is { } row && row.IsInsideTree()) _listScroll.EnsureControlVisible(row); }

    /// <summary>The right arrow goes from a slot to its lit option.</summary>
    private void BorderLeft() => _list.Border(null, _middle.LitRow);

    private void EnterSlot(string key)
    {
        if (BuildPage.LevelOf(key) is { } level) { Unfold(level); return; }
        if (!_middle.InputIsMouse || key == NameSlot.SlotKey) _middle.Enter();
    }

    private void Unfold(int level)
    {
        (_opened, _slotKey) = (level, BuildPage.Slots(_state!, level)[0].Key);
        Render();
        FocusLeft();
    }

    /// <summary>After a choice, go to the next slot that waits. Gear and spells stay where they are.</summary>
    private void Advance(SetupSlot done)
    {
        if (BuildPage.LevelOf(done.Key) is { } level) { Unfold(level); return; }
        int from = _slots.ToList().FindIndex(slot => slot.Key == done.Key);
        Render();
        var same = _slots.FirstOrDefault(slot => slot.Key == done.Key);
        bool stay = _tab != SetupTab.Build || same is { Open: true } || same is { Ticks: false } && same.Current != _middle.Choice;
        if (!stay && (_slots.Skip(from + 1).FirstOrDefault(slot => slot.Open) ?? _slots.FirstOrDefault(slot => slot.Open)) is { } next)
        {
            OpenSlot(next.Key);
            FocusLeft();
            return;
        }
        if (stay && done.Key != NameSlot.SlotKey) _middle.Enter(); else FocusLeft();
    }

    /// <summary>What the large button does.</summary>
    private string DepartWord => Creating ? "Begin" : "Depart";

    /// <summary>The look slot whose row has the focus.</summary>
    private LookSlot? LitLook => _tab == SetupTab.Character && !_middle.HoldsFocus ? _slots.FirstOrDefault(slot => slot.Key == _slotKey) as LookSlot : null;

    /// <summary>Go to the next or the last option of the lit look slot.</summary>
    private bool StepLook(int by)
    {
        if (LitLook is not { } look) return false;
        look.Step(by);
        Render();
        FocusLeft();
        return true;
    }

    private string SuggestWord => _tab == SetupTab.Character ? "Randomize" : "Suggested";

    private void Suggest()
    {
        if (_state is not { } state || !_suggest.Visible) return;
        if (_tab == SetupTab.Character) CharacterPage.Randomize(state);
        else
        {
            state.Session.Suggest(state.HeroId);
            state.Refresh();
        }
        Render();
        FocusLeft();
    }

    private void RenderHints()
    {
        bool pad = Devices.InputDevice.PadActive;
        var look = new List<(StringName, string)>();
        if (LitLook != null) look.AddRange([(InputNames.UiLeft, ""), (InputNames.UiRight, "Change")]);
        if (Creating)
        {
            look.AddRange([(InputNames.SetupSuggest, SuggestWord), (InputNames.UiCancel, "Back")]);
            if (!_depart.Disabled) look.Add((InputNames.SetupDepart, DepartWord));
            _hints.Show(look);
            return;
        }
        var hints = new List<(StringName, string)> { (InputNames.MenuPrev, ""), (InputNames.MenuNext, "Page") };
        if (pad) hints.AddRange([(InputNames.HeroPrev, ""), (InputNames.HeroNext, "Hero")]);
        else hints.AddRange([(InputNames.MenuTab1, ""), (InputNames.MenuTab2, ""), (InputNames.MenuTab3, ""), (InputNames.MenuTab4, "Hero")]);
        if (_tab == SetupTab.Roster) hints.AddRange([(InputNames.SetupBlueprints, LibraryWord), (InputNames.SetupBestiary, "Bestiary"),
            (InputNames.SetupAchievements, "Achievements"), (pad ? InputNames.UiCancel : InputNames.SetupTitle, LeaveWord)]);
        else
        {
            hints.AddRange(look);
            hints.Add((InputNames.UiCancel, "Back"));
            if (_suggest.Visible) hints.Add((InputNames.SetupSuggest, SuggestWord));
            if (_confirm.Visible) hints.Add((InputNames.SetupConfirm, "Confirm"));
        }
        hints.Add((InputNames.SetupDepart, DepartWord));
        _hints.Show(hints);
    }
}
