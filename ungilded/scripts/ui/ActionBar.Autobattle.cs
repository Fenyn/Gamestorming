using System;

namespace Ungilded.UI;

/// <summary>The Autobattle row: it leaves the acting hero to the AI. While the AI plays, this menu is
/// closed and <see cref="AutobattlePanel"/> stops it.</summary>
public partial class ActionBar
{
    public event Action? AutobattlePressed;

    private CaptionButton _autoBtn = null!;
    private bool _autobattleOffered = true;

    /// <summary>False takes the row off the menu, for a scripted fight that never allows autobattle.</summary>
    public bool AutobattleOffered
    {
        get => _autobattleOffered;
        set
        {
            _autobattleOffered = value;
            _autoBtn.Visible = value;
        }
    }

    private const string AutobattleTooltip = "The AI plays this hero's turns and picks its reactions until you stop it.";

    private void WireAutobattle()
        => _autoBtn.Pressed += () => { if (!Blocked) AutobattlePressed?.Invoke(); };

    private void RefreshAutobattle()
    {
        _autoBtn.Disabled = !_interactable || !Allowed(_autoBtn);
        if (_interactable) _autoBtn.TooltipText = AutobattleTooltip;
    }
}
