using System;
using System.Linq;
using System.Runtime.InteropServices;
using Godot;

namespace Ungilded.Dev;

/// <summary>A viewport's picture as the window shows it. With hdr_2d on, the viewport texture holds linear half floats.
/// Each goes to sRGB before it becomes a byte. Bytes first would leave a few steps for the darks: rings and coloured patches.</summary>
public static class ScreenPicture
{
    /// <summary>The picture in Rgb8. The caller disposes it.</summary>
    public static Image Take(Viewport viewport)
    {
        var image = viewport.GetTexture().GetImage();
        if (!viewport.UseHdr2D && !ProjectSettings.GetSetting("rendering/viewport/hdr_2d").AsBool())
        {
            image.Convert(Image.Format.Rgb8);
            return image;
        }
        using (image)
        {
            image.Convert(Image.Format.Rgbah);
            var half = MemoryMarshal.Cast<byte, ushort>(image.GetData());
            var bytes = new byte[half.Length / 4 * 3];
            for (int i = 0, o = 0; i < half.Length; i += 4)
                for (int c = 0; c < 3; c++) bytes[o++] = SrgbOfHalf[half[i + c]];
            return Image.CreateFromData(image.GetWidth(), image.GetHeight(), false, Image.Format.Rgb8, bytes);
        }
    }

    /// <summary>The sRGB byte of every half float.</summary>
    private static readonly byte[] SrgbOfHalf = Enumerable.Range(0, 65536).Select(bits =>
    {
        float linear = (float)BitConverter.UInt16BitsToHalf((ushort)bits);
        if (!(linear > 0)) return (byte)0;
        float shown = linear <= 0.0031308f ? linear * 12.92f : 1.055f * MathF.Pow(linear, 1 / 2.4f) - 0.055f;
        return (byte)MathF.Round(Math.Clamp(shown, 0f, 1f) * 255);
    }).ToArray();
}
