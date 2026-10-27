using Godot;
using Ungilded.Data;

namespace Ungilded.UI;

/// <summary>An inset card for an action or spell displayed under another detail.</summary>
public partial class GrantedDetailPanel : MarginContainer
{
    public ActionDetailCard Card => GetNode<ActionDetailCard>("%GrantedCard");
    public void Present(ActionDetail detail) => Card.Present(detail);
}
