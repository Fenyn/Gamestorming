using System;
using System.Collections.Generic;
using Godot;
using Ungilded.UI;

namespace Ungilded.Settings;

/// <summary>Where the game reads an action. Two actions read in the same place cannot share a key or
/// a button.</summary>
[Flags]
public enum BindPlace
{
    None = 0,
    Field = 1,
    Farm = 2,
    Fight = 4,
    Aim = 8,
    Move = 16,
    Menu = 32,
    Setup = 64,
    Roster = 128,
    Placing = 256,
    Pack = 512,
}

/// <summary>The actions the player can bind on each device, and where each is read. An action that is
/// missing keeps its project binding.</summary>
public static class BindContexts
{
    private const BindPlace Outside = BindPlace.Field | BindPlace.Farm | BindPlace.Placing;
    private const BindPlace Battle = BindPlace.Fight | BindPlace.Aim | BindPlace.Move;
    private const BindPlace Pages = BindPlace.Menu | BindPlace.Setup | BindPlace.Roster;

    private static readonly Dictionary<StringName, BindPlace> Keys = new()
    {
        [InputNames.WalkUp] = Outside | Battle, [InputNames.WalkDown] = Outside | Battle,
        [InputNames.WalkLeft] = Outside | Battle, [InputNames.WalkRight] = Outside | Battle,
        [InputNames.RotateLeft] = Outside | Battle, [InputNames.RotateRight] = Outside | Battle,
        [InputNames.Run] = Outside, [InputNames.Interact] = Outside,
        [InputNames.Map] = BindPlace.Field | BindPlace.Farm, [InputNames.FarmRow] = BindPlace.Farm,
        [InputNames.FarmBuild] = BindPlace.Farm, [InputNames.FarmTurn] = BindPlace.Placing,
        [InputNames.Move] = Battle, [InputNames.EndTurn] = Battle, [InputNames.Delay] = Battle, [InputNames.Autobattle] = Battle,
        [InputNames.Focus] = Battle, [InputNames.Overview] = Battle, [InputNames.LayerUp] = Battle, [InputNames.LayerDown] = Battle,
        [InputNames.SwitchCreature] = Battle, [InputNames.ForecastDetails] = Battle, [InputNames.Journal] = Battle,
        [InputNames.LogToggle] = Battle, [InputNames.Help] = Battle,
        [InputNames.MenuPrev] = Pages, [InputNames.MenuNext] = Pages, [InputNames.MenuGive] = BindPlace.Menu,
        [InputNames.SetupSuggest] = BindPlace.Setup, [InputNames.SetupConfirm] = BindPlace.Setup,
        [InputNames.SetupDepart] = BindPlace.Setup | BindPlace.Roster, [InputNames.SetupBlueprints] = BindPlace.Roster,
        [InputNames.SetupBestiary] = BindPlace.Roster, [InputNames.SetupAchievements] = BindPlace.Roster, [InputNames.SetupTitle] = BindPlace.Roster,
    };

    private static readonly Dictionary<StringName, BindPlace> Buttons = new()
    {
        [InputNames.PartyMenu] = BindPlace.Field, [InputNames.Map] = BindPlace.Field | BindPlace.Farm,
        [InputNames.RotateLeft] = BindPlace.Field, [InputNames.RotateRight] = BindPlace.Field,
        [InputNames.ZoomIn] = Outside | Battle, [InputNames.ZoomOut] = Outside | Battle,
        [InputNames.FarmUse] = BindPlace.Farm, [InputNames.FarmSlotPrev] = BindPlace.Farm, [InputNames.FarmSlotNext] = BindPlace.Farm,
        [InputNames.FarmRow] = BindPlace.Farm, [InputNames.FarmPack] = BindPlace.Farm | BindPlace.Pack,
        [InputNames.FarmBuild] = BindPlace.Farm, [InputNames.FarmTurn] = BindPlace.Placing | BindPlace.Pack,
        [InputNames.Look] = BindPlace.Fight, [InputNames.LogToggle] = BindPlace.Fight,
        [InputNames.NextTarget] = BindPlace.Fight | BindPlace.Aim, [InputNames.ForecastDetails] = BindPlace.Fight | BindPlace.Aim,
        [InputNames.ConfirmSet] = BindPlace.Aim, [InputNames.SwitchCreature] = BindPlace.Aim | BindPlace.Move,
        [InputNames.LayerUp] = BindPlace.Move, [InputNames.LayerDown] = BindPlace.Move,
        [InputNames.Focus] = Battle, [InputNames.Overview] = Battle, [InputNames.Journal] = Battle,
        [InputNames.MenuPrev] = Pages, [InputNames.MenuNext] = Pages, [InputNames.MenuGive] = BindPlace.Menu,
        [InputNames.HeroPrev] = BindPlace.Setup | BindPlace.Roster, [InputNames.HeroNext] = BindPlace.Setup | BindPlace.Roster,
        [InputNames.SetupSuggest] = BindPlace.Setup, [InputNames.SetupConfirm] = BindPlace.Setup,
        [InputNames.SetupBlueprints] = BindPlace.Roster, [InputNames.SetupBestiary] = BindPlace.Roster,
        [InputNames.SetupAchievements] = BindPlace.Roster,
    };

    static BindContexts()
    {
        foreach (var slot in InputNames.FarmSlots) Keys[slot] = BindPlace.Farm;
    }

    public static IReadOnlyDictionary<StringName, BindPlace> For(bool pad) => pad ? Buttons : Keys;

    /// <summary>The combat menu's hotkeys and the setup's party members read the digits.</summary>
    public static bool ReadsDigits(StringName action) => (Keys.GetValueOrDefault(action) & ~Outside) != 0;
}
