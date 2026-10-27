using System.Collections.Generic;
using Godot;
using Ungilded.Data;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private ActionDetailCard CampAction(Node parent, ActionDetail detail)
    {
        var card = ActionDetailScene.Instantiate<ActionDetailCard>();
        card.Present(detail);
        parent.AddChild(card);
        return card;
    }

    private IReadOnlyList<ActionDetail> CampOption(Node parent, FreeplayOption option)
    {
        var details = ActionDetails.ForOption(option);
        ActionDetailCard? feat = null;
        foreach (var detail in details)
        {
            if (feat != null)
            {
                CampNestedAction(feat, detail);
            }
            else
            {
                feat = CampAction(parent, detail);
            }
        }
        return details;
    }
    private void CampNestedAction(Node parent, ActionDetail detail)
    {
        var inset = GrantedDetailScene.Instantiate<GrantedDetailPanel>();
        inset.Present(detail);
        parent.AddChild(inset);
    }
}
