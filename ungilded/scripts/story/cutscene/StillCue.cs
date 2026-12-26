using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>The line's text waits until everyone on the field has ended their walks and clips. It needs no <see cref="StageCue.Wait"/>.</summary>
[GlobalClass]
public partial class StillCue : StageCue
{
    /// <summary>Longest wait in seconds.</summary>
    [Export] public float AtMost { get; set; } = 25f;

    public override bool PlayOnField(IFieldCast cast) => true;
}
