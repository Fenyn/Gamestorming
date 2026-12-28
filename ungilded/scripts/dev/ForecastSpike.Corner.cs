using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class ForecastSpike
{
    private static readonly string[] CornerSpells = { Fear, "electric-arc", "detect-magic", "void-warp", "vitality-lash", "force-barrage", "breathe-fire", "blazing-bolt" };

    /// <summary>UNGILDED_FORECAST_ONLY=corner: the log in the lower right corner beside an aimed Strike, the menu with
    /// the target card, the Spells and Skills sub-menus, a wide window, and opened.</summary>
    private async Task CornerLook(CombatScene scene)
    {
        var log = scene.GetNode<CombatLogPanel>("%CombatLog");
        var bar = scene.CommandBar;
        var hints = scene.GetNode<CommandPromptView>("%CommandPrompt").Hints;
        var session = scene.Session!;
        // Autobattle fills the log, then hands a hero's turn back.
        foreach (var unit in session.Team1) session.SetAiToggle(unit, true);
        await WaitFor(() => log.Rows.Count(row => row.PrintedLines.Any(line => line.Contains(" for "))) >= 2);
        foreach (var unit in session.Team1) session.SetAiToggle(unit, false);
        await WaitFor(() => scene.IsPlayerTurn && scene.Controller?.Busy == false && ReferenceEquals(scene.Controller.ActingCreature, session.CurrentActor));
        var hero = session.CurrentActor!;
        var ally = session.Team1.First(c => !ReferenceEquals(c, hero));
        var rat = session.Team2.First(r => r.Health?.IsAlive == true);
        Check("the hero can stand next to the rat", session.PlayerActions.Query(() => ForecastHarness.PlaceForStrike(scene, hero, ally, rat)));

        async Task Look(string name)
        {
            await WaitSeconds(SettleSeconds);
            var screen = GetViewport().GetVisibleRect();
            Check($"{name}: the log {log.ShownRect} ends 16 px from the corner of {screen.Size}", log.ShownRect.End.IsEqualApprox(screen.End - Vector2.One * 16));
            var parts = new (string Name, Control Part)[]
            {
                ("faces", scene.HeroFaces), ("hero card", scene.InspectPanel), ("target card", scene.TargetCard), ("menu", bar.BarPanel),
                ("sub-menu", bar.GetNode<Control>("%Flyout")), ("hints", hints),
            }.Where(p => p.Part.IsVisibleInTree()).Select(p => (p.Name, Rect: p.Part.GetGlobalRect())).Append(("log", log.ShownRect)).ToArray();
            for (int a = 0; a < parts.Length; a++)
                for (int b = a + 1; b < parts.Length; b++)
                    Check($"{name}: {parts[a].Item1} {parts[a].Item2} and {parts[b].Item1} {parts[b].Item2} stay apart", !parts[a].Item2.Intersects(parts[b].Item2));
            if (Capturing) Save("corner", name, screen);
        }

        ForecastHarness.RevealAll(scene.Journal, rat);
        await Aim(scene, hero, rat, () => bar.GetNode<CaptionButton>("%StrikeButton").EmitSignal(BaseButton.SignalName.Pressed));
        await Look("aim");
        await EndAim(scene);
        scene.HoverTile(rat.GridPosition);
        await Look("menu");
        async Task Sheet(string name)
        {
            var button = bar.GetNode<CaptionButton>($"%{name}Button");
            button.ButtonPressed = true;
            scene.HoverTile(rat.GridPosition);
            await Look(name.ToLowerInvariant());
            button.ButtonPressed = false;
        }
        await Sheet("Skills");
        var caster = (PF2eCharacter)hero;
        var spells = CornerSpells.Select(PF2e.Spellcasting.Catalog.SpellCatalog.Create).ToList();
        await ForecastHarness.WithLentSpell(session.PlayerActions, caster, spells[0], async () =>
        {
            session.PlayerActions.Run(() => caster.Spellcasting!.Cantrips.AddRange(spells.Skip(1)));
            await Aim(scene, hero, rat, () => scene.Controller!.BeginSpell(Fear, -1));
            await EndAim(scene);
            await Sheet("Spells");
            session.PlayerActions.Run(() => caster.Spellcasting!.Cantrips.RemoveAll(spells.Skip(1).Contains));
        });
        log.ToggleExpanded();
        await Look("open");
        log.ToggleExpanded();
        var window = GetWindow();
        var size = window.Size;
        window.Size = new Vector2I(1720, 720);
        await Look("wide");
        window.Size = size;
    }
}
