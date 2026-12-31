using System.Linq;
using Godot;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Story;

/// <summary>Saves the run where the party stands on the field, and opens a run from a save. A save point asks
/// for one in the sewer, and outside the walls the party menu does; <see cref="SaveHere"/> works on any floor tile while the party is free.</summary>
public partial class PrologueDirector
{
    /// <summary>The slots a save point offers.</summary>
    [Export] public SaveMenu? SaveMenu { get; set; }

    /// <summary>Where the field puts the party when the run opens from a save.</summary>
    private PlaceSave? _place;

    /// <summary>The party menu offers a save here.</summary>
    private bool SavesAnywhere => SaveMenu != null && _liveBeat is { OutsideWalls: true } or { FreeSaves: true }
        && LiveField is not FieldStage { Segment.People.SavesBlocked: true };

    private ISavesParty? PartyToSave => EncounterRunnerNode as ISavesParty;

    /// <summary>Write the run to a save slot. False when the party is not free or the file cannot be written.</summary>
    public bool SaveHere(int slot) =>
        PartyToSave is { } party && LiveField is FieldStage { Segment: { Blocked: false, Roamers.PendingFight: null, People.SavesBlocked: false } field }
        && field.PartyPlace() is { } place
        && StorySaves.Write(new StorySave
        {
            Field = FieldSave.Of(World),
            Place = In(place),
            Accessories = Wardrobe.Holders.Select(h => new AccessorySave { Accessory = h.Accessory, Speaker = h.Speaker, State = h.State }).ToList(),
            Party = party.CaptureParty(),
        }, slot);

    private PlaceSave In(PlaceSave place)
    {
        place.Field = _liveBeat?.StartScreen ?? "";
        return place;
    }

    private void WireSavePoints(IFieldStage stage)
    {
        if (Runner.Scripted || SaveMenu == null || stage is not FieldStage { Segment: var field }) return;
        field.SaveUsed += () => SaveMenu.OpenToSave(StorySaves.SlotToSave());
    }

    private void WireSaveMenu()
    {
        if (SaveMenu == null) return;
        SaveMenu.Chosen += slot =>
        {
            if (LiveField is FieldStage { Segment: var field }) field.ShowSaved(SaveHere(slot));
        };
    }

    /// <summary>Take the run's state from <paramref name="save"/>. Returns the beat it goes on from: the Field beat it was made in.</summary>
    private int Restore(StorySave save)
    {
        World = save.Field.ToWorld();
        Wardrobe.Clear();
        foreach (var held in save.Accessories) Wardrobe.Set(held.Speaker, held.Accessory, held.State);
        PartyToSave?.RestoreParty(save.Party);
        _place = save.Place;
        var beats = Beats.ToList();
        int own = beats.FindIndex(b => b.Kind == BeatKind.Field && b.StartScreen == save.Place.Field);
        // A save that names no field is from before there were two: it was made in the sewer.
        return own >= 0 ? own : beats.FindIndex(b => b.Kind == BeatKind.Field && !b.CountsSteps);
    }
}
