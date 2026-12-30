using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>A party hero who died in a fight.</summary>
/// <param name="Killer">The creature that dealt the last blow, or empty.</param>
public sealed record FallenHero(string Name, Texture2D? Portrait, string Killer = "");

/// <summary>A dead hero on the results screen: the gray face of the corner strip, the name and what killed them.</summary>
public partial class FallenHeroCard : VBoxContainer
{
    [Export] public HeroFace Face { get; set; } = null!;
    [Export] public Label HeroName { get; set; } = null!;
    [Export] public Label Cause { get; set; } = null!;

    public void Render(FallenHero hero)
    {
        Face.Render(new HeroFaceView(0, hero.Name, hero.Portrait, 0, 1, false, true, 0), locked: true);
        HeroName.Text = hero.Name;
        Cause.Text = hero.Killer.Length > 0 ? $"Killed by {CombatLogFormat.ShortName(hero.Killer)}" : "Died";
    }
}
