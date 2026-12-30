using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Devices;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>Keys, and the two prompts that make choices permanent.</summary>
public partial class PartySetup
{
    private static readonly NodePath ReporterPath = "/root/BugReporter";
    private static readonly StringName ReporterIsOpen = "is_open";
    private static readonly StringName[] Actions =
    [
        InputNames.MenuPrev, InputNames.MenuNext, InputNames.MenuTab1, InputNames.MenuTab2, InputNames.MenuTab3, InputNames.MenuTab4,
        InputNames.SetupSuggest, InputNames.SetupConfirm, InputNames.SetupDepart, InputNames.SetupBlueprints, InputNames.SetupBestiary,
        InputNames.SetupAchievements, InputNames.SetupTitle, InputNames.HeroPrev, InputNames.HeroNext,
    ];

    private Control? _focusBefore;
    private bool _aside;

    /// <summary>The F1 bug reporter gets input after this screen, so the screen stands aside while it is open.</summary>
    public override void _Process(double delta)
    {
        bool open = GetNodeOrNull(ReporterPath)?.Call(ReporterIsOpen).AsBool() == true;
        if (Visible && !open) ScrollByStick(delta);
        if (!Visible || open == _aside) return;
        _aside = open;
        if (_aside) _focusBefore = GetViewport().GuiGetFocusOwner();
        FocusBehaviorRecursive = _aside ? FocusBehaviorRecursiveEnum.Disabled : FocusBehaviorRecursiveEnum.Inherited;
        if (!_aside && IsInstanceValid(_focusBefore) && _focusBefore!.IsVisibleInTree()) _focusBefore.GrabFocus();
    }

    private double _untilScroll;

    /// <summary>The right stick scrolls the text of the lit choice, as Page Up and Page Down do.</summary>
    private void ScrollByStick(double delta)
    {
        _untilScroll -= delta;
        float tilt = InputDevice.PadActive ? Input.GetJoyAxis(InputDevice.PadId, JoyAxis.RightY) : 0f;
        if (Mathf.Abs(tilt) < 0.5f || _untilScroll > 0) return;
        _untilScroll = ScrollEverySeconds;
        _middle.ScrollText(Mathf.Sign(tilt));
    }

    private const double ScrollEverySeconds = 0.18;

    public override void _Input(InputEvent e)
    {
        if (e is InputEventMouseButton) _middle.InputIsMouse = true;
        else if (e is InputEventKey or InputEventJoypadButton or InputEventAction) _middle.InputIsMouse = false;
        if ((e is InputEventKey { Pressed: true } key ? TypeName(key) : KeepTyping(e)) || TurnLook(e)) GetViewport().SetInputAsHandled();
    }

    /// <summary>Left and right on a look row change it, where on other rows they move the focus.</summary>
    private bool TurnLook(InputEvent e)
    {
        if (!IsVisibleInTree() || _aside || _prompt.Visible || LitLook == null || _list.Row(_slotKey)?.HasFocus() != true) return false;
        return e.IsActionPressed(InputNames.UiLeft, allowEcho: true) ? StepLook(-1) : e.IsActionPressed(InputNames.UiRight, allowEcho: true) && StepLook(1);
    }

    /// <summary>The last key wrote a letter of the name, so Enter takes the name and not the lit letter.</summary>
    private bool _typing;

    private bool KeepTyping(InputEvent e)
    {
        if (e is InputEventJoypadButton or InputEventMouseButton) _typing = false;
        return false;
    }

    /// <summary>Write the hero's name with the keyboard while its letters have the focus. The keys of the pages wait.</summary>
    private bool TypeName(InputEventKey key)
    {
        if (!IsVisibleInTree() || _aside || _prompt.Visible || _tab != SetupTab.Character || _slotKey != NameSlot.SlotKey || !_middle.HoldsFocus
            || key.CtrlPressed || key.AltPressed) return false;
        if (key.Keycode is Key.Enter or Key.KpEnter)
        {
            if (!_typing || key.Echo) return false;
            _typing = false;
            _middle.Act();
            return true;
        }
        if (key.Keycode == Key.Backspace) _middle.Press(NameSlot.Delete);
        else if ((char)key.Unicode is var c && (c < LastLetter && char.IsLetter(c) || c is ' ' or '-' or '\'')) _middle.Press($"{char.ToLowerInvariant(c)}");
        else { _typing = false; return false; }
        return _typing = true;
    }

    /// <summary>The letters of the names end here: Latin with its accents.</summary>
    private const char LastLetter = '\u0180';

    public override void _UnhandledInput(InputEvent e)
    {
        if (!IsVisibleInTree() || _aside || _state == null || e.IsEcho() || !e.IsPressed()) return;
        if (e.IsActionPressed(InputNames.UiCancel))
        {
            // Back can leave for the title, which takes this page out of the tree.
            var viewport = GetViewport();
            if (!StepBack()) return;
            viewport.SetInputAsHandled();
            return;
        }
        if (_prompt.Visible) return;
        if (e is InputEventKey { Keycode: Key.Pagedown or Key.Pageup } page) { _middle.ScrollText(page.Keycode == Key.Pagedown ? 1 : -1); return; }
        if (Actions.FirstOrDefault(action => OnThisPage(action) && e.IsActionPressed(action)) is not { } pressed) return;
        GetViewport().SetInputAsHandled();
        OnAction(pressed);
    }

    /// <summary>One controller button is Suggested or Confirm on a hero's pages and a screen of the camp on the roster.</summary>
    private bool OnThisPage(StringName action)
        => action == InputNames.SetupSuggest || action == InputNames.SetupConfirm ? _tab != SetupTab.Roster
            : action != InputNames.SetupBlueprints && action != InputNames.SetupBestiary && action != InputNames.SetupAchievements || _tab == SetupTab.Roster;

    /// <summary>Back out of the prompt, the details, the options, then the page. False where Esc opens the pause menu: on the roster, and while the player makes their hero.</summary>
    private bool StepBack()
    {
        if (_prompt.Visible) { _prompt.Close(); return true; }
        if (_tab == SetupTab.Roster)
        {
            if (!InputDevice.PadActive) return false;
            if (AsksToLeave) _prompt.Ask("Leave for the title?", [], "Leave", () => TitleRequested?.Invoke());
            else TitleRequested?.Invoke();
            return true;
        }
        if (_middle.StepBack()) return true;
        if (_middle.HoldsFocus) FocusLeft(); else if (Creating) return false; else ShowTab(SetupTab.Roster);
        return true;
    }

    private void OnAction(StringName action)
    {
        if (_prompt.Visible) return;
        if (action == InputNames.MenuPrev) Turn(-1);
        else if (action == InputNames.MenuNext) Turn(1);
        else if (action == InputNames.MenuTab1) ShowPlace(0);
        else if (action == InputNames.MenuTab2) ShowPlace(1);
        else if (action == InputNames.MenuTab3) ShowPlace(2);
        else if (action == InputNames.MenuTab4) ShowPlace(3);
        else if (action == InputNames.HeroPrev) StepPlace(-1);
        else if (action == InputNames.HeroNext) StepPlace(1);
        else if (action == InputNames.UiLeft) StepLook(-1);
        else if (action == InputNames.UiRight) StepLook(1);
        else if (action == InputNames.SetupSuggest) Suggest();
        else if (action == InputNames.SetupConfirm) AskConfirm();
        else if (action == InputNames.SetupDepart) AskDepart();
        else if (action == InputNames.UiCancel) StepBack();
        else if (_tab != SetupTab.Roster) return;
        else if (action == InputNames.SetupBlueprints) BlueprintsRequested?.Invoke();
        else if (action == InputNames.SetupBestiary) BestiaryRequested?.Invoke();
        else if (action == InputNames.SetupAchievements) AchievementsRequested?.Invoke();
        else if (action == InputNames.SetupTitle) TitleRequested?.Invoke();
    }

    private void StepPlace(int step)
    {
        if (_state is { Progress.Party.Count: > 0 } state) ShowPlace(Mathf.PosMod(_place + step, state.Progress.Party.Count));
    }

    private void Turn(int step)
    {
        int count = _tabs.Length, next = (int)_tab;
        do next = (next + step + count) % count; while (_tabs[next].Disabled);
        ShowTab((SetupTab)next);
    }

    /// <summary>Choices of a hero that a confirmation up to <paramref name="level"/> would make permanent. The player's own hero has none.</summary>
    private static List<SetupItem> Pending(SetupState hero, int level)
    {
        if (hero.HeroId == OwnHero.Id) return [];
        var items = Enumerable.Range(1, level).SelectMany(n => BuildPage.Slots(hero, n)).Where(slot => slot.Filled && !slot.Locked)
            .Select(slot => slot.Row with { Idle = true, Tone = SetupTone.Plain, Cost = null, Key = $"{hero.HeroId}:{slot.Key}" }).ToList();
        if (FreeplayLock.KnowsSpells(hero.Hero))
            items.AddRange(SpellsPage.Groups(hero).SelectMany(group => group.Slots.Where(slot => slot.Filled && !slot.Locked && slot.Permanent)
                .GroupBy(_ => group.Heading)).Select(rank => new SetupItem($"{hero.HeroId}:{rank.Key}", string.Join(", ", rank.Select(slot => slot.Row.Text)))
                { Lead = rank.Key, Idle = true }));
        return items;
    }

    private void AskConfirm()
    {
        if (_state is not { } state || _tab != SetupTab.Build || BuildPage.Confirmable(state) is not { } level) return;
        string hero = state.HeroId;
        _prompt.Ask($"Confirm {state.Roster.Name} level {level}? This is permanent.", [new("", Pending(state, level))], "Confirm", () =>
        {
            if (!state.Progress.Commit(hero, level, state.Standing.Level(hero))) return;
            state.Refresh();
            Render();
            FocusLeft();
        });
    }

    private void AskDepart()
    {
        if (_state is not { } state || _depart.Disabled) return;
        if (Creating)
        {
            state.Progress.Own!.Created = true;
            Changed?.Invoke();
            TitleRequested?.Invoke();
            return;
        }
        var lines = new List<SetupSection>();
        foreach (string id in state.Progress.Party)
        {
            var hero = state.For(id);
            var pending = Pending(hero, hero.Level);
            int open = hero.OpenChoices(id);
            if (pending.Count + open > 0) lines.Add(new(hero.Roster.Name, pending) { Note = open > 0 ? SetupText.Left(open) : "" });
        }
        if (lines.Count == 0) DepartRequested?.Invoke();
        else _prompt.Ask(lines.Any(line => line.Items.Count > 0) ? "Depart? These choices become permanent." : "Depart?", lines, "Depart", () => DepartRequested?.Invoke());
    }
}
