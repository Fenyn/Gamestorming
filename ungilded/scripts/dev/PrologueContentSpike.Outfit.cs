using System.Linq;
using Godot;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>The Player wears his homemade gear only while a Prologue is up. The later look, the Friend
/// and the card faces must be back the moment the last one ends.</summary>
public partial class PrologueContentSpike
{
    private const string PrologueFolder = "player_prologue";

    private void CheckOutfit()
    {
        string Player() => HeroSpriteMap.FolderFor(PrologueCast.PlayerId).GetFile();
        string later = Player(), friend = HeroSpriteMap.FolderFor(PrologueCast.FriendId);
        var laterFace = HeroPortraits.Face(PrologueCast.PlayerId);
        Check($"outfit: outside a Prologue the Player wears {later}", later != PrologueFolder);
        object first = new(), second = new();
        HeroSpriteMap.BeginPrologueOutfit(first);
        try
        {
            Check($"outfit: in a Prologue the Player wears {Player()} and the Friend keeps her own",
                Player() == PrologueFolder && HeroSpriteMap.FolderFor(PrologueCast.FriendId) == friend);
            var art = EnemySpriteMap.Definition(HeroSpriteMap.FolderFor(PrologueCast.PlayerId));
            var strays = art?.Frames?.GetAnimationNames().SelectMany(clip => Enumerable.Range(0, art.Frames.GetFrameCount(clip))
                .Select(i => art.Frames.GetFrameTexture(clip, i).ResourcePath)).Where(p => !p.Contains(PrologueFolder + "/")
                || !ResourceLoader.Exists(p.GetBaseName() + "_n.png")).ToArray();
            Check($"outfit: every frame is from {PrologueFolder} and has a normal page ({strays?.Length} do not)", strays is { Length: 0 });
            Check("outfit: the card face follows the outfit", HeroPortraits.Face(PrologueCast.PlayerId) is { } face && face != laterFace);
            CheckHeroSprites();
            CheckAtEase();
            HeroSpriteMap.BeginPrologueOutfit(second);
            HeroSpriteMap.EndPrologueOutfit(first);
            Check("outfit: an old Prologue that ends late does not undress a new one", Player() == PrologueFolder);
        }
        finally
        {
            HeroSpriteMap.EndPrologueOutfit(first);
            HeroSpriteMap.EndPrologueOutfit(second);
        }
        Check("outfit: the later look and its face are back", Player() == later && HeroPortraits.Face(PrologueCast.PlayerId) == laterFace);
    }
}
