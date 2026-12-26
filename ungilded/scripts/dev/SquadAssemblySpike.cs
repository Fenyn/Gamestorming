using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike : SpikeBase
{
    private static readonly Vector2I[] DetailResolutions = [new(1280, 720), new(1280, 960), new(1920, 1080)];
    [Export] public PackedScene FreeplayScene { get; set; } = null!;
    [Export] public string SavePath { get; set; } = "";
    [Export] public string ShotPath { get; set; } = "";
    private void CheckArkusStature(SquadAssembly assembly)
    {
        var figures = assembly.Stage.GetChildren().TakeLast(4).Cast<Node3D>().ToArray();
        var heights = figures.Select(figure => figure.Scale.Y * figure.GetChild<BillboardSpriteAnimator>(0).BodyHeight).ToArray();
        Check("Arkus stands modestly taller than the Player", heights[3] / heights[0] is > 1.06f and < 1.10f);
        Check("Arkus keeps uniform proportions", Mathf.IsEqualApprox(figures[3].Scale.X, figures[3].Scale.Y)
            && Mathf.IsEqualApprox(figures[3].Scale.Y, figures[3].Scale.Z));
        assembly.Stage.Focus("arkus");
        var focused = (Node3D)assembly.Stage.GetChildren().Last();
        float focusedHeight = focused.Scale.Y * focused.GetChild<BillboardSpriteAnimator>(0).BodyHeight;
        assembly.Stage.Focus("player");
        var focusedPlayer = (Node3D)assembly.Stage.GetChildren().Last();
        float focusedPlayerHeight = focusedPlayer.Scale.Y * focusedPlayer.GetChild<BillboardSpriteAnimator>(0).BodyHeight;
        Check("focused Arkus keeps lineup height ratio", Mathf.IsEqualApprox(focusedHeight / focusedPlayerHeight, heights[3] / heights[0]));
        assembly.Stage.ShowParty(["player", "flick", "tharr", "arkus"]);
    }
    private void CheckMixedStatures(SquadAssembly assembly)
    {
        string[] party = ["player", "elara", "flick", "tharr"];
        assembly.Stage.ShowParty(party);
        var figures = assembly.Stage.GetChildren().TakeLast(4).Cast<Node3D>().ToArray();
        var heights = figures.Select(figure => figure.Scale.Y * figure.GetChild<BillboardSpriteAnimator>(0).BodyHeight).ToArray();
        Check("Player and Elara keep one stage pixel scale", Mathf.IsEqualApprox(figures[0].Scale.Y, figures[1].Scale.Y));
        Check("Flick and Tharr have distinct short statures", heights[2] / heights[0] is > 0.60f and < 0.65f
            && heights[3] / heights[0] is > 0.70f and < 0.75f);
        Check("stage figures keep uniform proportions", figures.All(figure => Mathf.IsEqualApprox(figure.Scale.X, figure.Scale.Y)
            && Mathf.IsEqualApprox(figure.Scale.Y, figure.Scale.Z)));
        float[] focusedHeights = new float[party.Length];
        for (int i = 0; i < party.Length; i++)
        {
            assembly.Stage.Focus(party[i]);
            var figure = (Node3D)assembly.Stage.GetChildren().Last();
            focusedHeights[i] = figure.Scale.Y * figure.GetChild<BillboardSpriteAnimator>(0).BodyHeight;
        }
        Check("focused figures keep lineup height ratios", Enumerable.Range(0, party.Length)
            .All(i => Mathf.IsEqualApprox(focusedHeights[i] / focusedHeights[0], heights[i] / heights[0])));
        assembly.Stage.ShowParty(party);
    }
    protected override async Task RunSpikeAsync(DataManager data)
    {
        var store = new FreeplaySave(ProjectSettings.GlobalizePath(SavePath));
        bool mixedParty = OS.GetEnvironment("UNGILDED_MIXED_PARTY_ONLY") == "1";
        bool arkusParty = OS.GetEnvironment("UNGILDED_ARKUS_PARTY_ONLY") == "1";
        store.Write(arkusParty
            ? new FreeplayProgress { Party = ["player", "flick", "tharr", "arkus"] }
            : mixedParty ? new FreeplayProgress { Party = ["player", "elara", "flick", "tharr"] }
            : new FreeplayProgress { StartingLevel = 3, Points = 12, Experience = 420 });
        var screen = FreeplayScene.Instantiate<FreeplayDirector>();
        screen.SavePath = SavePath; AddChild(screen);
        await WaitSeconds(1);
        var assembly = screen.GetNode<SquadAssembly>("%SquadAssembly");
        if (OS.GetEnvironment("UNGILDED_CANTRIPS_ONLY") == "1")
        {
            await CheckCombatCantripSelection(screen, assembly, store);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame); return;
        }
        if (OS.GetEnvironment("UNGILDED_FAITH_ONLY") == "1")
        {
            await CheckFaithSelection(screen, assembly, store);
            await CheckFalseFaithSelection(screen, assembly, store);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame); return;
        }
        if (arkusParty)
        {
            Check("Arkus party uses four saved heroes", screen.Session.Progress.Party.SequenceEqual(new[] { "player", "flick", "tharr", "arkus" }));
            CheckArkusStature(assembly);
            var arkusCards = assembly.GetNode<HBoxContainer>("%Cards");
            Check("Arkus party shows four cards", arkusCards.GetChildCount() == 4);
            string[] names = ["Aldric", "Flick", "Tharr", "Arkus"];
            for (int i = 0; i < Mathf.Min(4, arkusCards.GetChildCount()); i++)
            {
                var card = arkusCards.GetChild<SquadCard>(i);
                Check($"Arkus party card {i + 1} identity", card.GetNode<Label>("%HeroName").Text == names[i]);
                Check($"Arkus party card {i + 1} loadout", card.GetNode<Button>("%Weapon").TooltipText.Contains("Primary weapon")
                    && card.GetNode<Label>("%Health").Text.EndsWith(" HP"));
            }
            if (!DisplayServer.GetName().Equals("headless"))
                SaveViewportCapture(ShotPath.PathJoin("squad_arkus_party.png"));
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (mixedParty)
        {
            CheckMixedStatures(assembly);
            var mixedCards = assembly.GetNode<HBoxContainer>("%Cards");
            Check("mixed party shows four cards", mixedCards.GetChildCount() == 4);
            string[] names = ["Aldric", "Elara", "Flick", "Tharr"];
            for (int i = 0; i < Mathf.Min(4, mixedCards.GetChildCount()); i++)
            {
                var card = mixedCards.GetChild<SquadCard>(i);
                Check($"mixed party card {i + 1} identity", card.GetNode<Label>("%HeroName").Text == names[i]);
                Check($"mixed party card {i + 1} loadout", card.GetNode<Button>("%Weapon").TooltipText.Contains("Primary weapon")
                    && card.GetNode<Label>("%Health").Text.EndsWith(" HP"));
            }
            if (!DisplayServer.GetName().Equals("headless"))
                SaveViewportCapture(ShotPath.PathJoin("squad_mixed_party.png"));
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_ASSEMBLY_UI_ONLY") == "1")
        {
            await CheckAssemblyEditor(screen, assembly, store);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_SECTIONS_ONLY") == "1")
        {
            await CheckBrowseSections(screen, assembly, store);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_TAGS_ONLY") == "1")
        {
            await CheckTagPanels(screen, assembly);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_AVAILABILITY_ONLY") == "1")
        {
            await CheckBrowseAvailability(screen, assembly);
            await CheckSpellRankInteraction(screen, assembly);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_SPELL_DRAG_ONLY") == "1")
        {
            await CheckLockedCharacterPreview(screen, assembly);
            await CheckSpellSlotInteraction(screen, assembly, store);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_OPTION_RUN_ONLY") == "1")
        {
            CheckEquipmentPreviewData(screen, assembly);
            await CheckLockedCharacterPreview(screen, assembly);
            await CheckOptionRun(screen, assembly, store);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_OPTION_STATES_ONLY") == "1")
        {
            CheckOptionEligibilityParity();
            CheckOptionStateModel(screen.Session.Rules);
            CheckFreeplayAchievements(screen.Session.Rules);
            await CheckOptionCamp(screen, assembly, store);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_OPTION_RULES_ONLY") == "1")
        {
            CheckOptionEligibilityParity();
            CheckOptionStateModel(screen.Session.Rules);
            CheckFreeplayAchievements(screen.Session.Rules);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_OPTION_STATES_BEFORE") == "1")
        {
            await CaptureOptionStateBaseline(screen, assembly);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_SPELL_NATIVE_ONLY") == "1")
        {
            await CheckSpellRankInteraction(screen, assembly);
            await CheckSpellSlotInteraction(screen, assembly, store);
            foreach (var resolution in DetailResolutions)
            {
                GetWindow().Size = resolution; await WaitSeconds(.15f);
                await CheckSpellDescriptionLayout(screen, assembly, resolution);
                await CheckDetailLayout(screen, assembly, resolution);
                await CheckActionCardLayout(screen, assembly, resolution);
            }
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_SPELL_PALETTE_ONLY") == "1")
        {
            await CheckCompactSpellPalette(screen, assembly);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_SPELL_RANKS_ONLY") == "1")
        {
            CheckSpellRankRules();
            await CheckSpellRankInteraction(screen, assembly);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_SPELL_DESCRIPTIONS_ONLY") == "1")
        {
            CheckSpellDescriptions();
            foreach (var resolution in DetailResolutions)
            {
                GetWindow().Size = resolution; await WaitSeconds(.3f);
                await CheckSpellDescriptionLayout(screen, assembly, resolution);
                await CheckActionCardLayout(screen, assembly, resolution);
            }
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_SPELL_SLOTS_ONLY") == "1")
        {
            CheckSpellSlotRules();
            CheckSpellRankRules();
            await CheckSpellRankInteraction(screen, assembly);
            await CheckSpellSlotInteraction(screen, assembly, store);
            await CheckCompactSpellPalette(screen, assembly);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_DETAILS_ONLY") == "1")
        {
            foreach (var resolution in DetailResolutions)
            {
                GetWindow().Size = resolution; await WaitSeconds(.3f);
                await CheckDetailLayout(screen, assembly, resolution);
                await CheckActionCardLayout(screen, assembly, resolution);
            }
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        if (OS.GetEnvironment("UNGILDED_RULES_ONLY") == "1")
        {
            await CheckOptionRules(screen, assembly);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            return;
        }
        var cards = assembly.GetNode<HBoxContainer>("%Cards");
        Check("four squad cards fill four slots", cards.GetChildCount() == 4);
        Check("assembly hides the run menu", assembly.Visible && !screen.GetNode<Control>("%Screen").Visible);
        var before = screen.Session.Progress.Party.ToArray();
        CheckMixedStatures(assembly);
        await WaitSeconds(.25f);
        SaveViewportCapture(ShotPath.PathJoin("squad_mixed_statures.png"));
        assembly.Stage.ShowParty(["player", "elara", "arkus", "tharr"]);
        await WaitSeconds(.25f);
        SaveViewportCapture(ShotPath.PathJoin("squad_wide_arkus.png"));
        assembly.Stage.ShowParty(before);
        cards.GetChild<SquadCard>(1).GetNode<Button>("%Replace").EmitSignal(Button.SignalName.Pressed);
        Check("replace opens selection without changing the party", assembly.IsDetail && before.SequenceEqual(screen.Session.Progress.Party));
        assembly.GetNode<Button>("%Back").EmitSignal(Button.SignalName.Pressed);
        Check("cancel preserves all four slots", !assembly.IsDetail && before.SequenceEqual(screen.Session.Progress.Party));
        Check("duplicate replacement rejected", !screen.ReplacePartyMember(1, before[0]));
        string locked = FreeplayRoster.All.First(h => !screen.Session.Progress.Heroes.Contains(h.Id)).Id;
        Check("locked replacement rejected", !screen.ReplacePartyMember(1, locked));
        Check("replacement changes only one slot", screen.ReplacePartyMember(1, "arkus")
            && screen.Session.Progress.Party.SequenceEqual(new[] { before[0], "arkus", before[2], before[3] }));
        Check("replacement saved", store.Load().Party[1] == "arkus");
        screen.ReplacePartyMember(1, before[1]);
        screen.Session.Progress.Party.RemoveAt(3); screen.ShowCamp();
        Check("incomplete party cannot depart", assembly.GetNode<Button>("%Depart").Disabled);
        cards.GetChild<SquadCard>(3).GetNode<Button>("%Identity").EmitSignal(Button.SignalName.Pressed);
        Check("empty slot opens character selection", assembly.IsDetail);
        Check("empty slot can be filled", screen.ReplacePartyMember(3, before[3]) && screen.Session.Progress.Party.Count == 4);
        await Capture("squad_assembly.png");
        cards.GetChild<SquadCard>(0).GetNode<Button>("%Identity").EmitSignal(Button.SignalName.Pressed);
        Check("identity opens character loadout", assembly.IsDetail && assembly.GetNode<Label>("%DetailTitle").Text == "Aldric");
        await Capture("squad_loadout.png");
        assembly.GetNode<Button>("%SlotOffHand").EmitSignal(Button.SignalName.Pressed);
        var dagger = assembly.Left.GetChildren().OfType<Button>().First(b => Caption(b) == "Dagger");
        Press(dagger);
        assembly.Right.GetChildren().OfType<Button>().First(b => Caption(b) == "Equip").EmitSignal(Button.SignalName.Pressed);
        Check("loadout edits stay on the selected character", screen.Session.Progress.BuildFor("player").OffHand == "dagger"
            && assembly.IsDetail && assembly.GetNode<Label>("%DetailTitle").Text == "Aldric");
        assembly.GetNode<Button>("%TabFeats").EmitSignal(Button.SignalName.Pressed);
        var feat = assembly.Left.GetChildren().OfType<AssemblyChoice>().First(b => b.GetNode<Label>("%ChoiceContext").Text.StartsWith("L1 "));
        var initialPicks = screen.Session.Progress.BuildFor("player").Picks.ToArray();
        Press(feat);
        Check("loadout feat preview does not change picks", screen.Session.Progress.BuildFor("player").Picks.SequenceEqual(initialPicks));
        assembly.Right.GetChildren().OfType<Button>().First(b => Caption(b) is "Choose feat" or "Change feat").EmitSignal(Button.SignalName.Pressed);
        var picksBefore = screen.Session.Progress.BuildFor("player").Picks.ToArray();
        var savedPicksBefore = store.Load().BuildFor("player").Picks.ToArray();
        var option = assembly.Left.GetChildren().OfType<AssemblyChoice>().First(b => b.GetNode<Label>("%ChoiceState").Text == "Available");
        string selectedFeat = Caption(option);
        Press(option);
        Check("feat preview preserves the build and save", screen.Session.Progress.BuildFor("player").Picks.SequenceEqual(picksBefore)
            && store.Load().BuildFor("player").Picks.SequenceEqual(savedPicksBefore));
        Check("feat preview has one selected choice", assembly.Left.GetChildren().OfType<Button>().Count(b => b.ButtonPressed) == 1);
        await Capture("squad_feat.png");
        assembly.Right.GetChildren().OfType<Button>().First(b => Caption(b) == "Assign").EmitSignal(Button.SignalName.Pressed);
        Check("feat selection returns to character loadout", assembly.IsDetail
            && assembly.GetNode<Label>("%DetailSubtitle").Text.Contains("Starting loadout"));
        Check("feat assignment is saved", store.Load().BuildFor("player").Picks.Any(p => FreeplayOptions.Find(p.Option).Name == selectedFeat));
        Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().First(b => b.GetNode<Label>("%ChoiceContext").Text.StartsWith("L1 ")));
        assembly.Right.GetChildren().OfType<Button>().First(b => Caption(b) == "Change feat").EmitSignal(Button.SignalName.Pressed);
        var assignedPicks = screen.Session.Progress.BuildFor("player").Picks.ToArray();
        Press(assembly.Left.GetChildren().OfType<Button>().Last());
        assembly.GetNode<Button>("%Back").EmitSignal(Button.SignalName.Pressed);
        Check("cancelled feat preview retains the assignment", assignedPicks.SequenceEqual(screen.Session.Progress.BuildFor("player").Picks)
            && assembly.GetNode<Label>("%DetailSubtitle").Text.Contains("Starting loadout"));
        await CheckLoadoutMenus(screen, assembly, cards, store);
        await CheckRacketSelection(screen, assembly, store);
        await CheckInstinctSelection(screen, assembly, store);
        await CheckDoctrineSelection(screen, assembly, store);
        await CheckFaithSelection(screen, assembly, store);
        await CheckEmblazonSelection(screen, assembly, store);
        await CheckTreatWoundsSelection(screen, assembly, store);
        await CheckSacredGroundSelection(screen, assembly, store);
        await CheckFalseFaithSelection(screen, assembly, store);
        await CheckMinorMagicSelection(screen, assembly, store);
        await CheckCombatCantripSelection(screen, assembly, store);
        screen.ShowRoster(1); await Capture("squad_roster.png");
        screen.ShowUnlocks(); await Capture("squad_unlocks.png");
        await CheckOptionRules(screen, assembly);
        screen.ShowCamp(); await WaitSeconds(.2f);
        if (!Headless)
        {
            foreach (Vector2I resolution in DetailResolutions)
            {
                GetWindow().Size = resolution; await WaitSeconds(.3f);
                var rects = cards.GetChildren().Cast<Control>().Select(c => c.GetGlobalRect()).ToArray();
                Check($"cards remain separate at {resolution}", rects.Zip(rects.Skip(1)).All(p => p.First.End.X <= p.Second.Position.X));
                Check($"cards remain above navigation at {resolution}", rects.All(r => r.End.Y <= assembly.GetNode<Button>("%CampTitle").GlobalPosition.Y));
                SaveViewportCapture(ShotPath.PathJoin($"squad_{resolution.X}x{resolution.Y}.png"));
                await CheckDetailLayout(screen, assembly, resolution);
                await CheckActionCardLayout(screen, assembly, resolution);
                screen.ShowCamp(); await WaitSeconds(.1f);
            }
        }
        screen.Embark();
        Check("the dungeon opens", await screen.FieldOpen());
        Check("departure switches to the run menu", !assembly.Visible && screen.GetNode<Control>("%Screen").Visible
            && assembly.GetNode<SubViewport>("%StageViewport").RenderTargetUpdateMode == SubViewport.UpdateMode.Disabled);
        screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
    private async Task Capture(string name)
    {
        if (Headless) return;
        await WaitSeconds(.4f);
        SaveViewportCapture(ShotPath.PathJoin(name), new(1600, 900));
    }
    private static string Caption(Button button) => button switch
    {
        AssemblyChoice choice => choice.Title,
        SpellbookPaletteRow spell => spell.Title,
        SpellbookSlot slot => slot.Title,
        _ => button.Text
    };
    private static void Press(Button button)
    {
        if (button.ToggleMode) button.ButtonPressed = true;
        button.EmitSignal(Button.SignalName.Pressed);
    }
}
