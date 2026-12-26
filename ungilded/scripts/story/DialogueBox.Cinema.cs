using Godot;

namespace Ungilded.Story;

/// <summary>Picks the panel a line shows in: the normal box, or the <see cref="CinemaTextBox"/> for a
/// line with a <see cref="TextPlacement"/>.</summary>
public partial class DialogueBox
{
    private CinemaTextBox _cinema = null!;
    private (Control Box, Label Name, RichTextLabel Text, Control Mark) _normal;

    private void ReadyBoxes()
    {
        _cinema = GetNode<CinemaTextBox>("%Cinema");
        _normal = (_box, _name, _text, _advanceMark);
    }

    /// <summary>Show the panel for <paramref name="place"/>. True for the cinema box.</summary>
    private bool UseBox(TextPlacement? place, bool hasFace)
    {
        bool cinema = place is { IsCinema: true };
        _advanceMark.Visible = false;
        (_box, _name, _text, _advanceMark) = cinema ? (_cinema, _cinema.NameLabel, _cinema.Text, _cinema.Mark) : _normal;
        _normal.Box.Visible = !cinema;
        _cinema.Visible = cinema;
        if (cinema) _cinema.Place(place!, hasFace && place!.ShowPortrait);
        return cinema;
    }

    private void ClearOtherPortraits()
    {
        foreach (var other in new[] { _leftPortrait, _rightPortrait, _cinema.Portrait })
        {
            if (other == _portrait) continue;
            other.SetAccessory(null);
            other.Play(null, "");
        }
    }
}
