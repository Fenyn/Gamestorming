using System.Linq;
using Godot;
using Ungilded.World;

namespace Ungilded.Story;

/// <summary>Saves the run where the party stands on the field, and opens a run from a save. Only a save point asks
/// for one in the sewer; <see cref="SaveHere"/> itself works on any floor tile while the party is free.</summary>
public partial class PrologueDirector
{
    /// <summary>Where the field puts the party when the run opens from a save.</summary>
    private PlaceSave? _place;

    private ISavesParty? PartyToSave => EncounterRunnerNode as ISavesParty;

    /// <summary>Write the run to the save file. False when the party is not free or the file cannot be written.</summary>
    public bool SaveHere() =>
        PartyToSave is { } party && LiveField is FieldStage { Segment: { Blocked: false, PendingFight: null } field }
        && field.PartyPlace() is { } place
        && StorySaves.Write(new StorySave
        {
            Field = FieldSave.Of(World),
            Place = place,
            Accessories = Wardrobe.Holders.Select(h => new AccessorySave { Accessory = h.Accessory, Speaker = h.Speaker, State = h.State }).ToList(),
            Party = party.CaptureParty(),
        });

    private void WireSavePoints(IFieldStage stage)
    {
        if (Runner.Scripted || stage is not FieldStage { Segment: var field }) return;
        field.SaveUsed += () => field.ShowSaved(SaveHere());
    }

    /// <summary>Take the run's state from <paramref name="save"/>. Returns the beat it goes on from: the Field beat.</summary>
    private int Restore(StorySave save)
    {
        World = save.Field.ToWorld();
        Wardrobe.Clear();
        foreach (var held in save.Accessories) Wardrobe.Set(held.Speaker, held.Accessory, held.State);
        PartyToSave?.RestoreParty(save.Party);
        _place = save.Place;
        return Beats.ToList().FindIndex(b => b.Kind == BeatKind.Field);
    }
}
