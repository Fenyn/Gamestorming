using Godot;
using Ungilded.Terrain;

namespace Ungilded.Props;

public partial class SewerDressing
{
    /// <summary>Height from which a piece of an authored room hides the wall behind it, metres.</summary>
    [Export] public float HidingHeight { get; set; } = 0.7f;

    /// <summary>Counts the tall pieces of a <see cref="RoomDressing"/> as taken, so no pipe or grate hangs behind one.</summary>
    private void KeepOffPieces(Pass pass)
    {
        if (RoomDressing.For(pass.Layout.RoomId) is not { } dressing) return;
        foreach (var pieces in dressing.Pieces)
            foreach (var place in pass.Layout.Mirrored ? pieces.MirroredPlaces : pieces.Places)
                if ((place * pieces.Mesh.GetAabb()).End.Y >= HidingHeight)
                    pass.Taken.Add(new Vector3(place.Origin.X + pass.Margin, 0f, place.Origin.Z + pass.Margin));
    }
}
