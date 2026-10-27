using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>Checks the authored starter frames and the portraits cut from them.</summary>
public partial class StarterSpriteSpike : SpikeBase
{
    private static readonly string[] StarterIds = ["player", "elara", "fenwick", "tharr", "arkus", "flick"];

    protected override async Task RunSpikeAsync(DataManager data)
    {
        var unlocked = new FreeplayProgress().Heroes;
        Check("six named starters remain unlocked",
            FreeplayRoster.All.Where(hero => hero.Starter).Select(hero => hero.Id).Order()
                .SequenceEqual(StarterIds.Order())
            && unlocked.Order().SequenceEqual(StarterIds.Order()));
        Check("Prologue Friend keeps her authored sprite",
            HeroSpriteMap.FolderFor(PrologueCast.FriendId).GetFile() == "friend");

        foreach (string id in StarterIds)
        {
            var hero = FreeplayRoster.Find(id);
            string folder = HeroSpriteMap.FolderFor(id);
            Check($"{hero.Name} uses a dedicated authored folder",
                folder.GetFile() == id && HeroSpriteMap.IsAuthored(folder));
            var art = EnemySpriteMap.Definition(folder);
            Check($"{hero.Name} authored resource loads", art?.Frames != null);
            if (art?.Frames == null) continue;
            var frames = art.Frames;
            Check($"{hero.Name} idle clip has a frame",
                frames.HasAnimation(art.IdleAnimation) && frames.GetFrameCount(art.IdleAnimation) > 0);
            if (!frames.HasAnimation(art.IdleAnimation) || frames.GetFrameCount(art.IdleAnimation) == 0) continue;
            var frame = frames.GetFrameTexture(art.IdleAnimation, 0);
            Check($"{hero.Name} idle texture loads", frame != null && frame.GetWidth() > 0 && frame.GetHeight() > 0);
            if (frame == null) continue;
            var faceRect = art.FaceRect;
            Check($"{hero.Name} face crop fits its frame",
                faceRect.Size.X > 0 && faceRect.Size.Y > 0
                && faceRect.Position.X >= 0 && faceRect.Position.Y >= 0
                && faceRect.End.X <= frame.GetWidth() && faceRect.End.Y <= frame.GetHeight());
            var face = HeroPortraits.Face(id);
            Check($"{hero.Name} face portrait uses its idle frame", face != null && face.GetWidth() > 0 && face.GetHeight() > 0);
            var figure = HeroPortraits.For(id);
            Check($"{hero.Name} figure portrait uses its idle frame", figure != null && figure.GetWidth() > 0 && figure.GetHeight() > 0);
        }

        if (!Headless)
        {
            BuildRosterStage();
            await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
            Check("six-starter sprite and portrait lineup captured", SaveViewportCapture("res://dev_shots/starter_roster.png") == Error.Ok);
        }
    }

    private void BuildRosterStage()
    {
        Vector2 size = GetViewport().GetVisibleRect().Size;
        var background = new ColorRect
        {
            Color = new Color("29313b"),
            Position = Vector2.Zero,
            Size = size,
            ZIndex = -10,
        };
        AddChild(background);

        string[] classes = ["Aldric · Fighter", "Elara · Rogue", "Fenwick · Wizard", "Tharr · Cleric", "Arkus · Barbarian", "Flick · Sorcerer"];
        for (int i = 0; i < StarterIds.Length; i++)
        {
            string id = StarterIds[i];
            float centre = size.X * (i + 0.5f) / StarterIds.Length;
            string folder = HeroSpriteMap.FolderFor(id);
            var definition = EnemySpriteMap.Definition(folder);
            var frame = definition?.Frames?.GetFrameTexture(definition.IdleAnimation, 0);
            if (frame != null)
            {
                AddChild(new Sprite2D
                {
                    Texture = frame,
                    Position = new Vector2(centre, 190),
                    Scale = new Vector2(2.5f, 2.5f),
                    TextureFilter = CanvasItem.TextureFilterEnum.Nearest,
                });
            }

            AddChild(new Label
            {
                Text = classes[i],
                Position = new Vector2(centre - 95, 300),
                Size = new Vector2(190, 34),
                HorizontalAlignment = HorizontalAlignment.Center,
                ThemeTypeVariation = "HeaderSmall",
            });
            AddChild(new Label
            {
                Text = "Face",
                Position = new Vector2(centre - 92, 365),
                Size = new Vector2(80, 24),
                HorizontalAlignment = HorizontalAlignment.Center,
            });
            AddChild(new Label
            {
                Text = "Figure",
                Position = new Vector2(centre + 12, 365),
                Size = new Vector2(80, 24),
                HorizontalAlignment = HorizontalAlignment.Center,
            });
            var face = HeroPortraits.Face(id);
            if (face != null)
                AddChild(new TextureRect
                {
                    Texture = face,
                    Position = new Vector2(centre - 78, 394),
                    Size = new Vector2(52, 52),
                    ExpandMode = TextureRect.ExpandModeEnum.FitWidthProportional,
                    StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
                    TextureFilter = CanvasItem.TextureFilterEnum.Nearest,
                });
            var figure = HeroPortraits.For(id);
            if (figure != null)
                AddChild(new TextureRect
                {
                    Texture = figure,
                    Position = new Vector2(centre + 22, 394),
                    Size = new Vector2(52, 90),
                    ExpandMode = TextureRect.ExpandModeEnum.FitWidthProportional,
                    StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
                    TextureFilter = CanvasItem.TextureFilterEnum.Nearest,
                });
        }
    }
}
