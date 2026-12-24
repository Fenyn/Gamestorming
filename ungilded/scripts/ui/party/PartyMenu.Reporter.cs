using Godot;

namespace Ungilded.UI;

/// <summary>The F1 bug reporter over the menu. Godot offers input to autoloads last, so the menu has to
/// stand aside while the reporter is open. The options page gets its focus back when it closes.</summary>
public partial class PartyMenu
{
    private static readonly NodePath ReporterPath = "/root/BugReporter";
    private static readonly StringName ReporterIsOpen = "is_open";

    private Control? _focusBefore;
    private bool _aside;

    /// <summary>False in a release build, where the reporter frees itself.</summary>
    private bool ReporterOpen => GetNodeOrNull(ReporterPath)?.Call(ReporterIsOpen).AsBool() == true;

    public override void _Process(double delta)
    {
        if (!Visible || ReporterOpen == _aside) return;
        _aside = !_aside;
        _options.SetProcessUnhandledInput(!_aside);
        _options.FocusBehaviorRecursive = _aside ? Control.FocusBehaviorRecursiveEnum.Disabled : Control.FocusBehaviorRecursiveEnum.Inherited;
        if (_aside) return;
        if (IsInstanceValid(_focusBefore) && _focusBefore!.IsVisibleInTree()) _focusBefore.GrabFocus();
        _focusBefore = null;
    }
}
