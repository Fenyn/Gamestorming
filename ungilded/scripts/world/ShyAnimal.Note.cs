using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Its group, and the note of who has fled. The field frees the map for a fight and builds it again after it, so an
/// animal that has fled leaves its name on the field, which stays. Any other way off the map leaves no name, and the animals
/// are there again. The save file has none of this.</summary>
public partial class ShyAnimal
{
    private const string Fled = "fled_animals";

    private ShyAnimal? _alarm;
    private bool _goneHeard;

    private ShyAnimal First => Follows?.First ?? this;

    /// <summary>The one of its group that went first, or null while all are calm.</summary>
    private ShyAnimal? Alarm => First._alarm;

    /// <summary>True for the first of its group.</summary>
    private bool RaiseAlarm()
    {
        if (Alarm != null) return false;
        First._alarm = this;
        return true;
    }

    /// <summary>True once for a group.</summary>
    private bool FirstGone()
    {
        if (First._goneHeard) return false;
        return First._goneHeard = true;
    }

    public override void _ExitTree()
    {
        if (Field() is not { Suspended: true } field || _state != State.Gone && Alarm == null) return;
        var names = Names(field);
        names.Add(Key);
        field.SetMeta(Fled, names);
    }

    /// <summary>It fled before the fight the party comes from. Takes its name off the note.</summary>
    private bool GoneThisVisit()
    {
        if (Field() is not { } field) return false;
        var names = Names(field);
        if (!names.Remove(Key)) return false;
        field.SetMeta(Fled, names);
        return true;
    }

    private static Godot.Collections.Array<string> Names(FieldSegment field) =>
        field.HasMeta(Fled) ? field.GetMeta(Fled).AsGodotArray<string>() : new();

    private string Key => $"{Owner?.SceneFilePath}:{Name}";

    private FieldSegment? Field()
    {
        for (var up = GetParent(); up != null; up = up.GetParent())
            if (up is FieldSegment field) return field;
        return null;
    }
}
