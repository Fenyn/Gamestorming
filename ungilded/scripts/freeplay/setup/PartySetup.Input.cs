using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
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
        InputNames.SetupAchievements, InputNames.SetupTitle,
    ];

    private Control? _focusBefore;
    private bool _aside;

    /// <summary>The F1 bug reporter gets input after this screen, so the screen stands aside while it is open.</summary>
    public override void _Process(double delta)
    {
        bool open = GetNodeOrNull(ReporterPath)?.Call(ReporterIsOpen).AsBool() == true;
        if (!Visible || open == _aside) return;
        _aside = open;
        if (_aside) _focusBefore = GetViewport().GuiGetFocusOwner();
        FocusBehaviorRecursive = _aside ? FocusBehaviorRecursiveEnum.Disabled : FocusBehaviorRecursiveEnum.Inherited;
        if (!_aside && IsInstanceValid(_focusBefore) && _focusBefore!.IsVisibleInTree()) _focusBefore.GrabFocus();
    }

    public override void _Input(InputEvent e)
    {
        if (e is InputEventMouseButton) _middle.InputIsMouse = true;
        else if (e is InputEventKey) _middle.InputIsMouse = false;
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (!IsVisibleInTree() || _aside || _state == null || e.IsEcho() || !e.IsPressed()) return;
        if (e.IsActionPressed(InputNames.UiCancel))
        {
            if (!StepBack()) return;
            GetViewport().SetInputAsHandled();
            return;
        }
        if (_prompt.Visible) return;
        if (e is InputEventKey { Keycode: Key.Pagedown or Key.Pageup } page) { _middle.ScrollText(page.Keycode == Key.Pagedown ? 1 : -1); return; }
        if (Actions.FirstOrDefault(action => e.IsActionPressed(action)) is not { } pressed) return;
        GetViewport().SetInputAsHandled();
        OnAction(pressed);
    }

    /// <summary>Back out of the prompt, the details, the options, then the page. False on the roster, where Esc opens the pause menu.</summary>
    private bool StepBack()
    {
        if (_prompt.Visible) { _prompt.Close(); return true; }
        if (_tab == SetupTab.Roster) return false;
        if (_middle.StepBack()) return true;
        if (_middle.HoldsFocus) FocusLeft(); else ShowTab(SetupTab.Roster);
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

    private void Turn(int step)
    {
        int count = _tabs.Length, next = (int)_tab;
        do next = (next + step + count) % count; while (_tabs[next].Disabled);
        ShowTab((SetupTab)next);
    }

    /// <summary>Choices of a hero that a confirmation up to <paramref name="level"/> would make permanent.</summary>
    private static List<SetupItem> Pending(SetupState hero, int level)
    {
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
        var lines = new List<SetupSection>();
        foreach (string id in state.Progress.Party)
        {
            var hero = state.For(id);
            var pending = Pending(hero, hero.Level);
            int open = hero.OpenChoices(id);
            if (pending.Count + open > 0) lines.Add(new(hero.Roster.Name, pending) { Note = open > 0 ? SetupText.Left(open) : "" });
        }
        if (lines.Count == 0) DepartRequested?.Invoke();
        else _prompt.Ask("Depart? These choices become permanent.", lines, "Depart", () => DepartRequested?.Invoke());
    }
}
