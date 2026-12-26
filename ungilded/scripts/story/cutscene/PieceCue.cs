using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Shows, hides, moves or lights a piece of a <see cref="RoomSet"/>. Every value counts from
/// the piece's authored pose, so a cue with none puts it back.</summary>
[GlobalClass]
public partial class PieceCue : StageCue
{
    /// <summary>A child of the set's Pieces node.</summary>
    [Export] public StringName Piece { get; set; } = "";

    [Export] public bool Show { get; set; } = true;

    /// <summary>Metres from the authored place.</summary>
    [Export] public Vector3 Move { get; set; }

    /// <summary>Degrees from the authored turn.</summary>
    [Export] public Vector3 Turn { get; set; }

    [Export] public float Seconds { get; set; }

    [Export] public Tween.TransitionType Transition { get; set; } = Tween.TransitionType.Cubic;

    /// <summary>A light's energy to blend to. Below zero leaves it.</summary>
    [Export] public float Energy { get; set; } = -1f;

    /// <summary>Metres the piece trembles where it stands for <see cref="Seconds"/>, in place of a move.</summary>
    [Export] public float Tremble { get; set; }

    [Export] public float TrembleHertz { get; set; } = 7f;

    /// <summary>Degrees the piece swings about its own z axis, dying away over <see cref="Seconds"/>, in place of a move.</summary>
    [Export] public float Swing { get; set; }

    [Export] public float SwingHertz { get; set; } = 0.65f;

    public override Task Play(CutsceneSet set)
    {
        if (set is not RoomSet room) return Task.CompletedTask;
        var piece = room.Piece(Piece);
        piece.Show(Show);
        if (Energy >= 0f) return piece.Light(Energy, Seconds);
        if (Swing != 0f)
        {
            piece.Swing(Swing, Seconds, SwingHertz);
            return Task.CompletedTask;
        }
        if (Tremble <= 0f) return piece.Move(Move, Turn, Seconds, Transition);
        piece.Tremble(Tremble, Seconds, TrembleHertz);
        return Task.CompletedTask;
    }
}
