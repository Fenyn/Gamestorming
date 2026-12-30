using System;
using Godot;

namespace Ungilded.Homestead;

/// <summary>Lies over the whole farm and draws the grounds that are flat: the road, the old fields' earth, and lines round the squares the held
/// item works on.</summary>
public partial class FarmSheet : Node3D
{
    private static readonly StringName Squares = "squares", Wide = "wide", Leader = "leader";

    [Export] public MeshInstance3D Ground { get; set; } = null!;
    [Export] public MeshInstance3D Lines { get; set; } = null!;

    private const byte Road = 1, Field = 2;
    private Vector2I _size;
    private Image _works = null!;
    private ImageTexture _worksDrawn = null!;

    /// <summary>Learn the ground of the map that was just built.</summary>
    /// <param name="earth">Whether the map has bare earth on the square.</param>
    /// <param name="shut">Whether the square can never be worked.</param>
    public void Open(Vector2I size, Func<int, int, bool> earth, Func<int, int, bool> shut)
    {
        _size = size;
        var kinds = Image.CreateEmpty(size.X, size.Y, false, Image.Format.R8);
        for (int y = 0; y < size.Y; y++)
            for (int x = 0; x < size.X; x++)
                if (earth(x, y)) kinds.SetPixel(x, y, Color.Color8(shut(x, y) ? Road : Field, 0, 0));
        Lay(Ground, ImageTexture.CreateFromImage(kinds));
        _works = Image.CreateEmpty(size.X, size.Y, false, Image.Format.R8);
        Lay(Lines, _worksDrawn = ImageTexture.CreateFromImage(_works));
        Lines.Visible = false;
    }

    /// <summary>Draw the lines round these squares, or take them away with null.</summary>
    public void ShowLines(Func<int, int, bool>? works, Vector3 leader)
    {
        Lines.Visible = works != null;
        if (works == null) return;
        _works.Fill(Colors.Black);
        for (int y = 0; y < _size.Y; y++)
            for (int x = 0; x < _size.X; x++)
                if (works(x, y)) _works.SetPixel(x, y, Colors.White);
        _worksDrawn.Update(_works);
        Follow(leader);
    }

    public void Follow(Vector3 leader) => ((ShaderMaterial)Lines.MaterialOverride).SetShaderParameter(Leader, new Vector2(leader.X, leader.Z));

    private void Lay(MeshInstance3D sheet, Texture2D squares)
    {
        sheet.Mesh = new PlaneMesh { Size = _size, CenterOffset = new Vector3(_size.X / 2f, 0f, _size.Y / 2f) };
        var material = (ShaderMaterial)sheet.MaterialOverride;
        material.SetShaderParameter(Squares, squares);
        material.SetShaderParameter(Wide, (Vector2)_size);
    }
}
