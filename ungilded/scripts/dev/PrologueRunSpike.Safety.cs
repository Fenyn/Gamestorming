using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.Tutorial.Encounters;

namespace Ungilded.Dev;

/// <summary>
/// The safety net in the tutorial run: no taught step of Encounters 1 to 3 drops a hero, so no
/// rescue fires there; the Encounter 4 wipe shows its post-mortem popup in place of the Defeat banner;
/// both heroes carry the dying cap. The Encounter 4 win leaves the Player hurt, and he
/// returns to full HP only after the last closing line starts.
/// </summary>
public partial class PrologueRunSpike
{
    /// <summary>HP below max the Player is left on as Encounter 4 is won, so the heal shows.</summary>
    [Export] public int FinalWinShortfall { get; set; } = 3;

    private int _defeatBanners;
    private readonly List<(int Encounter, ICharacter Fallen, ICharacter Rescuer)> _rescues = new();
    private int _hpAtClosing = -1, _hpAtEnd = -1;

    private void WatchSafety()
    {
        _runner.HeroRescued += (fallen, rescuer, _) => _rescues.Add((_runner.CurrentEncounter, fallen, rescuer));
        _director.Dialogue.LineStarted += line =>
        {
            if (_runner.VictoryLines?.Lines.LastOrDefault() is { } last && line.Text == last.Text) _hpAtClosing = _runner.Player!.Health.CurrentHP;
        };
        _director.Finished += () => _hpAtEnd = _runner.Player!.Health.CurrentHP;
    }

    private void HurtAtFinalWin(int index, int attempt)
    {
        if (index != 4 || attempt < 2) return;
        _runner.Hooks.OnEncounterFinished(result =>
        {
            var player = _runner.Player!;
            if (result == BattleResult.Team1Wins)
                _runner.Scene!.Session!.Run(() => player.Health.SetCurrentHP(player.Health.MaxHP - FinalWinShortfall));
            return Task.CompletedTask;
        });
    }

    private void CheckSafety()
    {
        string rescues = string.Join(", ", _rescues.Select(r => $"E{r.Encounter} {r.Rescuer.Name} > {r.Fallen.Name}"));
        Check($"no rescue fired in the scripted steps of Encounters 1 to 3 ({rescues})", _rescues.All(r => r.Encounter == 4));
        Check($"the Encounter 4 wipe showed its post-mortem popup and no Defeat banner ({_defeatBanners} banners)",
            _defeatBanners == 0 && _runner.PopupLog.Contains(Encounter4Script.PostMortem));
        Check("both heroes carry the dying cap",
            _runner.Player?.Health.MaxDyingValue == _runner.Safety?.MaxDying && _runner.Friend?.Health.MaxDyingValue == _runner.Safety?.MaxDying
            && _runner.Safety?.MaxDying > 0);
        Check($"Encounter 4's heal to full ran after the victory lines (HP {_hpAtClosing} at the last victory line, {_hpAtEnd} at the end)",
            _hpAtClosing >= 0 && _hpAtClosing < _hpAtEnd && _hpAtEnd == _runner.Player?.Health.MaxHP);
    }
}
