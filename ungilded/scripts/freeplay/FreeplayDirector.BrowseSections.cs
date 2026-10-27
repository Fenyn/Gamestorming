using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private void CampBrowseSections<T>(Node parent, IEnumerable<T> items, Func<T, bool> available,
        Action<T> render, Func<T, bool>? locked = null, string availableHeading = "Available")
    {
        var sections = items.GroupBy(item => available(item) ? 0 : locked?.Invoke(item) == true ? 2 : 1)
            .OrderBy(section => section.Key);
        bool first = true;
        foreach (var section in sections)
        {
            if (!first) parent.AddChild(new HSeparator());
            var heading = CampContext(parent, section.Key == 0 ? availableHeading : section.Key == 2 ? "Locked" : "Unavailable");
            heading.ThemeTypeVariation = "BrowseSectionHeading";
            foreach (var item in section) render(item);
            first = false;
        }
    }
}
