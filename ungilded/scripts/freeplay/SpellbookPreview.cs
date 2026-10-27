using Godot;
using Ungilded.Data;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>Spell identity, current target and its explicit assignment action.</summary>
public partial class SpellbookPreview : VBoxContainer
{
    public Button Assign => GetNode<Button>("%AssignSpell");
    public Label Context => GetNode<Label>("%SpellTargetContext");
    public ActionDetailCard Card => GetNode<ActionDetailCard>("%SpellDetail");

    public void Present(ActionDetail detail, Texture2D? icon, bool showAssignment)
    {
        ActionDetailCard.PresentIdentity(this, detail);
        GetNode<TextureRect>("%SpellPreviewIcon").Texture = icon;
        GetNode<Control>("%Assignment").Visible = showAssignment;
        Assign.Visible = showAssignment;
        Card.Present(detail);
    }
}
