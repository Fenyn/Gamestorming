using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>The names of the steps in a row: the ones done, the one now and the ones to come.</summary>
public partial class StepTrack : HBoxContainer
{
    /// <returns>Where the name of the step now ends, in pixels from the left.</returns>
    public float Show(IReadOnlyList<string> steps, int now)
    {
        float end = 0;
        foreach (var child in GetChildren())
        {
            RemoveChild(child);
            child.QueueFree();
        }
        for (int i = 0; i < steps.Count; i++)
        {
            var name = new Label
            {
                Text = steps[i],
                ThemeTypeVariation = i < now ? ThemeNames.PartyStepDone : i == now ? ThemeNames.PartyText : ThemeNames.PartyStepNext,
            };
            AddChild(name);
            if (i <= now) end += name.GetMinimumSize().X + (i > 0 ? GetThemeConstant("separation") : 0);
        }
        return end;
    }
}
