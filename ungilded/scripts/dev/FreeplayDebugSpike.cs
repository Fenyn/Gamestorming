using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Freeplay;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class FreeplayDebugSpike : SpikeBase
{
    [Export] public PackedScene FreeplayScene { get; set; } = null!;
    [Export] public string SavePath { get; set; } = "";
    [Export] public string ShotPath { get; set; } = "";

    protected override async Task RunSpikeAsync(DataManager data)
    {
        string path = ProjectSettings.GlobalizePath(SavePath);
        var save = new FreeplaySave(path);
        save.Write(new());
        var director = FreeplayScene.Instantiate<FreeplayDirector>();
        director.SavePath = SavePath;
        AddChild(director);
        var menu = DevJumpMenu.Instance!;
        var panel = menu.GetNode<FreeplayDebugPanel>("%FreeplayPanel");
        menu.Open();
        Check("F9 menu pauses and binds the current freeplay host", menu.IsOpen && GetTree().Paused && director.DebugState().CanEdit);
        panel.GetNode<SpinBox>("%GrantAmount").Value = 37;
        panel.GetNode<Button>("%AddPoints").EmitSignal(Button.SignalName.Pressed);
        Check("point button grants the chosen amount and saves", director.Session.Progress.Points == 37 && save.Load().Points == 37);
        panel.GetNode<SpinBox>("%StartingLevel").Value = 2;
        panel.GetNode<Button>("%SetStartingLevel").EmitSignal(Button.SignalName.Pressed);
        Check("starting level button persists", save.Load().StartingLevel == 2);
        director.ExecuteDebugCommand(FreeplayDebugCommand.AddRosterXp, director.StartingLevelXp * 2);
        Check("roster XP uses normal starting-level thresholds", director.Session.Progress.StartingLevel == 3 && director.Session.Progress.Experience == 0);
        director.ExecuteDebugCommand(FreeplayDebugCommand.SetStartingLevel, 100);
        Check("starting level respects configured cap", director.Session.Progress.StartingLevel == director.MaximumLevel);
        director.ExecuteDebugCommand(FreeplayDebugCommand.SetStartingLevel, 1);
        director.ExecuteDebugCommand(FreeplayDebugCommand.UnlockHeroes);
        director.ExecuteDebugCommand(FreeplayDebugCommand.UnlockOptions);
        director.ExecuteDebugCommand(FreeplayDebugCommand.UnlockBlueprints);
        var loaded = save.Load();
        Check("character and option unlocks persist", loaded.Heroes.SetEquals(FreeplayRoster.All.Select(h => h.Id))
            && FreeplayOptions.All.All(o => loaded.Unlocked.Contains(o.Id)));
        Check("weapon and armor blueprints persist", FreeplayEquipment.Blueprints.All(b => loaded.Blueprints.Contains(b.Id))
            && FreeplayEquipment.ArmorBlueprints.All(b => loaded.ArmorBlueprints.Contains(b.Id)));
        menu.Close();
        Check("closing restores the running tree", !GetTree().Paused);
        PauseMenu.Instance!.Open();
        menu.Open();
        Check("developer tools replace the pause overlay", !PauseMenu.Instance.IsOpen && menu.IsOpen && GetTree().Paused);
        Input.ParseInputEvent(new InputEventAction { Action = InputNames.UiCancel, Pressed = true });
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Check("Escape closes developer tools and resumes", !menu.IsOpen && !GetTree().Paused);
        director.Session.Start(1701); director.Save(); director.ShowRun();
        director.ExecuteDebugCommand(FreeplayDebugCommand.SetStartingLevel, 3);
        Check("starting-level edits leave the current expedition unchanged", director.Session.Run.Level == 1);
        director.ExecuteDebugCommand(FreeplayDebugCommand.AddGold, 51);
        director.ExecuteDebugCommand(FreeplayDebugCommand.AddPotions, 7);
        Check("run supplies persist", save.Load().Run is { Gold: 51, Potions: 7 });
        director.Session.Heroes[0].Health.SetCurrentHP(1);
        var wizard = director.Session.Heroes.First(h => h.Id == "fenwick");
        int spells = wizard.Spellcasting.LeveledSpells.Count;
        wizard.Spellcasting.ConsumePreparedSpell(wizard.Spellcasting.LeveledSpells.First(s => !s.Spell.IsFocusSpell));
        int hours = director.Session.Run.Hours;
        director.ExecuteDebugCommand(FreeplayDebugCommand.RestoreParty);
        Check("resource restore replenishes HP and spell preparations without time passing", director.Session.Heroes.All(h => h.Health.IsFullHealth)
            && wizard.Spellcasting.LeveledSpells.Count == spells && director.Session.Run.Hours == hours);
        director.ExecuteDebugCommand(FreeplayDebugCommand.AdvancePartyLevel);
        Check("party level rebuilds all heroes and queues real choices", director.Session.Run.Level == 2
            && director.Session.Heroes.All(h => h.Stats.Level == 2) && director.Session.Run.Drafts.Count > 0);
        director.ExecuteDebugCommand(FreeplayDebugCommand.AdvancePartyLevel);
        Check("pending drafts prevent skipping another level", director.Session.Run.Level == 2);
        while (director.Session.PrepareDraft() is { } draft)
            director.Session.Choose(draft.Options[0]);
        Check("granted level choices resolve normally", director.Session.Run.Drafts.Count == 0);
        director.Save();
        menu.Open();
        await WaitSeconds(0.3f);
        if (!Headless)
        {
            Check("rendered menu capture", SaveViewportCapture(ShotPath) == Error.Ok);
            DisplayServer.WindowSetSize(new Vector2I(1280, 720));
            await WaitSeconds(0.3f);
            Check("small-window capture", SaveViewportCapture(ShotPath.GetBaseDir().PathJoin("menu-720p.png")) == Error.Ok);
        }
        var confirm = panel.GetNode<ConfirmationDialog>("%DebugConfirm");
        panel.GetNode<Button>("%ResetProgress").EmitSignal(Button.SignalName.Pressed);
        Check("reset requires confirmation", confirm.Visible && director.Session.Progress.Points == 37);
        confirm.EmitSignal(ConfirmationDialog.SignalName.Canceled); confirm.Hide();
        Check("cancel leaves saved progress intact", save.Load().Points == 37 && save.Load().Run != null);
        panel.GetNode<Button>("%ResetProgress").EmitSignal(Button.SignalName.Pressed);
        confirm.EmitSignal(ConfirmationDialog.SignalName.Confirmed); confirm.Hide();
        var fresh = new FreeplayProgress();
        loaded = save.Load();
        Check("confirmed reset returns to the initial roster", loaded.Points == 0 && loaded.Experience == 0 && loaded.StartingLevel == 1
            && loaded.Run == null && loaded.Heroes.SetEquals(fresh.Heroes) && loaded.Unlocked.SetEquals(fresh.Unlocked)
            && loaded.Blueprints.Count == 0 && loaded.ArmorBlueprints.SetEquals(fresh.ArmorBlueprints)
            && loaded.Achievements.Count == 0 && loaded.Bestiary.Count == 0);
        Check("reset retains a recoverable copy", new FreeplaySave(path + ".debug-reset-backup").Load().Run is { Level: 2, Gold: 51 });
        panel.GetNode<Button>("%RestoreBackup").EmitSignal(Button.SignalName.Pressed);
        Check("restore requires confirmation", confirm.Visible && director.Session.Progress.Run == null);
        confirm.EmitSignal(ConfirmationDialog.SignalName.Confirmed); confirm.Hide();
        Check("restore replaces the live session and save", director.Session.Progress.Points == 37 && director.Session.Run.Level == 2
            && director.Session.Heroes.Count == 4 && save.Load().Run?.Gold == 51);
        menu.Close();
        // A corrupt backup must leave both the running session and its save usable.
        string backup = File.ReadAllText(path + ".debug-reset-backup");
        File.WriteAllText(path + ".debug-reset-backup", "{\"Version\":99}");
        string result = director.ExecuteDebugCommand(FreeplayDebugCommand.RestoreBackup);
        Check("invalid backup leaves live progress and save intact", result.StartsWith("Could not complete")
            && director.Session.Progress.Points == 37 && save.Load().Points == 37);
        File.WriteAllText(path + ".debug-reset-backup", backup);
        director.Travel(director.Session.Run.Frontier.First(n => n.Kind == FreeplayNodeKind.Battle).Id);
        Check("hosted combat disables progression edits", director.ActiveCombat != null && !director.DebugState().CanEdit);
        director.ExecuteDebugCommand(FreeplayDebugCommand.ResetProgress);
        Check("reset is rejected during combat", director.Session.Progress.Points == 37 && director.Session.Progress.Run != null);
        director.AbandonFromCombat();
        Check("controls return after leaving combat", director.DebugState().CanEdit);
        director.ExecuteDebugCommand(FreeplayDebugCommand.RestoreBackup);
        director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        menu.Open();
        Check("leaving freeplay clears the menu target", panel.GetNode<Button>("%AddPoints").Disabled);
        menu.Close();
        var reopened = FreeplayScene.Instantiate<FreeplayDirector>(); reopened.SavePath = SavePath; AddChild(reopened);
        Check("reloaded director resumes restored party", reopened.Session.Run.Level == 2 && reopened.Session.Progress.Points == 37);
        reopened.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
}
