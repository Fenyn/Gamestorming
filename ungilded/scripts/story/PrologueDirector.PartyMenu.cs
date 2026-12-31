using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Story;

/// <summary>Esc opens the party menu while the party is free on the field. The field holds the party
/// through every beat, fight, jump and climb, so none of them can have the menu over it.</summary>
public partial class PrologueDirector
{
    /// <summary>The menu in this scene. Empty leaves Esc alone.</summary>
    [Export] public PartyMenu? PartyMenu { get; set; }

    /// <summary>The story things the menu can list. Empty lists none.</summary>
    [Export] public KeyItemCatalog? KeyItems { get; set; }

    /// <summary>The badge that shows while a hero has a level waiting and the menu can open.</summary>
    [Export] public LevelBadge? LevelBadge { get; set; }

    /// <summary>The map in the corner while the party is free on the field.</summary>
    [Export] public Minimap? Minimap { get; set; }

    /// <summary>The large map, which the party can open in the lower ward. Empty leaves its key alone.</summary>
    [Export] public WardMap? WardMap { get; set; }

    private bool PartyMenuOpen => PartyMenu is { IsOpen: true };

    /// <summary>The heroes the menu shows. The scene's own runner carries them, also when a test wraps it.</summary>
    private IPartySource? PartySource => EncounterRunnerNode as IPartySource;

    public bool CanOpenPartyMenu => PartyMenu is { IsOpen: false } && PartySource != null && Fade.IsClear
        && LiveField is FieldStage { Segment: { Blocked: false, Roamers.PendingFight: null } }
        && !GetTree().Paused && ModalStack.Instance?.IsOpen != true;

    public override void _UnhandledInput(InputEvent e)
    {
        if (e.IsActionPressed(InputNames.Map) && MappedField is { } field)
        {
            GetViewport().SetInputAsHandled();
            WardMap!.Open(field);
            return;
        }
        if (!e.IsActionPressed(InputNames.PartyMenu) || !CanOpenPartyMenu) return;
        GetViewport().SetInputAsHandled();
        OpenPartyMenu();
    }

    /// <summary>The field while the large map can open over it: when the party menu can, in the lower ward.</summary>
    private FieldSegment? MappedField =>
        CanOpenPartyMenu && LiveField is FieldStage { Segment: { } ward } && WardMap?.Covers(ward) == true ? ward : null;

    public void OpenPartyMenu() => PartyMenu!.Open(PartySource!, HeldKeyItems(), canSave: SavesAnywhere);

    /// <summary>The party comes out beyond the walls. The scene for that place calls this once it starts. The heroes'
    /// level waits in the menu, and the badge shows until they take it. Another call does nothing.</summary>
    public void EnterOuterWorld() => Runner.EnterOuterWorld();

    private bool LevelWaits => PartySource is { } source && source.Party.Any(hero => source.LevelsOf(hero) is { Waiting: > 0 });

    public override void _Process(double delta)
    {
        if (LevelBadge != null) LevelBadge.Visible = CanOpenPartyMenu && LevelWaits;
        if (WardMap != null) WardMap.HintShown = MappedField != null;
        Minimap?.Track(CanOpenPartyMenu ? (LiveField as FieldStage)?.Segment : null, delta);
    }

    /// <summary>Read from the played spots and gate lines, which a save already keeps.</summary>
    private IReadOnlyList<KeyItem> HeldKeyItems()
    {
        if (KeyItems == null || LiveField is not FieldStage { Segment: var field }) return Array.Empty<KeyItem>();
        return KeyItems.Held(PlayedBeats(field).Concat(World.LeftBeats).Concat(World.SaidGates).Concat(World.Steps ?? Array.Empty<string>()).ToHashSet())
            .Where(item => item.TakenBy.Length > 0 || field.Party.KeyItemsGiven).ToList();
    }

    /// <summary>The beats of the spots that have played, on every floor of <paramref name="field"/>.</summary>
    private IEnumerable<string> PlayedBeats(FieldSegment field) => field.Definitions
        .SelectMany(s => s.Spots.Where(spot => World.PlayedSpots.Contains((s.Layout.Name, spot.Id))))
        .Select(spot => spot.BeatId);

    private void WirePartyMenu()
    {
        if (PartyMenu == null) return;
        if (LevelBadge != null) LevelBadge.Clicked += () => { if (CanOpenPartyMenu) OpenPartyMenu(); };
        if (WardMap != null) WardMap.Asked += () => { if (MappedField is { } field) WardMap.Open(field); };
        PartyMenu.PartyChanged += () => { if (LiveField != null) ShowParty(LiveField, false); };
        PartyMenu.SaveChosen += () => SaveMenu?.OpenToSave(StorySaves.SlotToSave());
        PartyMenu.QuitConfirmed += () => { if (TitleScenePath.Length > 0) GetTree().ChangeSceneToFile(TitleScenePath); };
    }
}
