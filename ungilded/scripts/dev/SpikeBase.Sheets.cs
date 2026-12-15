using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Dev;

/// <summary>Captures kept in memory and laid out as a contact sheet, for spikes that compare frames.</summary>
public abstract partial class SpikeBase
{
    /// <summary>The viewport as an sRGB image.</summary>
    protected Image Grab()
    {
        var image = GetViewport().GetTexture().GetImage();
        image.Convert(Image.Format.Rgba8);
        if (GetViewport().UseHdr2D || ProjectSettings.GetSetting("rendering/viewport/hdr_2d").AsBool()) image.LinearToSrgb();
        return image;
    }

    /// <summary>Save <paramref name="image"/> as <paramref name="file"/> in <paramref name="directory"/>,
    /// or in UNGILDED_SHOT_DIRECTORY when it is set. Counts a check.</summary>
    protected void SaveImage(Image image, string directory, string file)
    {
        string over = OS.GetEnvironment("UNGILDED_SHOT_DIRECTORY");
        string path = (string.IsNullOrEmpty(over) ? directory : over).PathJoin(file);
        DirAccess.MakeDirRecursiveAbsolute(ProjectSettings.GlobalizePath(path.GetBaseDir()));
        var error = image.SavePng(path);
        GD.Print($"[capture] {file}: {error} ({ProjectSettings.GlobalizePath(path)})");
        Check($"{file} saved", error == Error.Ok);
    }

    /// <summary>Luminance, 0 to 255, of every 4th pixel of every 4th row, sorted.</summary>
    protected static List<float> Luminances(Image image)
    {
        var levels = new List<float>();
        for (int y = 0; y < image.GetHeight(); y += 4)
            for (int x = 0; x < image.GetWidth(); x += 4)
            {
                var c = image.GetPixel(x, y);
                levels.Add((0.299f * c.R + 0.587f * c.G + 0.114f * c.B) * 255f);
            }
        levels.Sort();
        return levels;
    }

    /// <summary>The 5th percentile of the image's luminance, 0 to 255.</summary>
    protected static float DarkLevel(Image image)
    {
        var levels = Luminances(image);
        return levels[levels.Count / 20];
    }

    /// <summary>Share of the image's pixels darker than <paramref name="luminance"/> (0 to 255).</summary>
    protected static float ShareBelow(Image image, float luminance)
    {
        var levels = Luminances(image);
        return levels.Count(l => l < luminance) / (float)levels.Count;
    }

    /// <summary>The frames side by side, <paramref name="columns"/> to a row, each <paramref name="cell"/>
    /// pixels under its label, saved as <paramref name="file"/>.</summary>
    protected async Task SaveSheet(IReadOnlyList<(string Label, Image Frame)> frames, string directory, string file,
        int columns, Vector2I cell, int labelHeight = 28, int gap = 8)
    {
        int rows = (frames.Count + columns - 1) / columns;
        var size = new Vector2I(columns * (cell.X + gap) + gap, rows * (cell.Y + labelHeight + gap) + gap);
        var sheet = new SubViewport { Size = size, TransparentBg = false, RenderTargetUpdateMode = SubViewport.UpdateMode.Always };
        AddChild(sheet);
        sheet.AddChild(new ColorRect { Color = Colors.Black, Size = size });
        for (int i = 0; i < frames.Count; i++)
        {
            var corner = new Vector2(gap + i % columns * (cell.X + gap), gap + i / columns * (cell.Y + labelHeight + gap));
            var small = (Image)frames[i].Frame.Duplicate();
            small.Resize(cell.X, cell.Y, Image.Interpolation.Lanczos);
            sheet.AddChild(new Label
            {
                Text = frames[i].Label,
                Position = corner,
                Size = new Vector2(cell.X, labelHeight),
                VerticalAlignment = VerticalAlignment.Center,
            });
            sheet.AddChild(new TextureRect
            {
                Texture = ImageTexture.CreateFromImage(small),
                Position = corner + new Vector2(0, labelHeight),
                Size = cell,
                ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
                StretchMode = TextureRect.StretchModeEnum.Scale,
            });
        }
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        using var image = sheet.GetTexture().GetImage();
        image.Convert(Image.Format.Rgba8);
        SaveImage(image, directory, file);
        sheet.QueueFree();
    }
}
