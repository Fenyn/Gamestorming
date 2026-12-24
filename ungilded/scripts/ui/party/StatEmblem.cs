using Godot;

namespace Ungilded.UI;

/// <summary>A number with its picture and name, in one column of the status page.</summary>
public partial class StatEmblem : VBoxContainer
{
    [Export] public string Caption { get; set; } = "";
    [Export] public Texture2D? Picture { get; set; }

    public string Value { set => GetNode<Label>("%Value").Text = value; }

    public override void _Ready()
    {
        GetNode<Label>("%Caption").Text = Caption;
        if (Picture != null) GetNode<TextureRect>("%Picture").Texture = Picture;
    }
}
