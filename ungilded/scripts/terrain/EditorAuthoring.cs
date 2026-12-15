using Godot;

namespace Ungilded.Terrain;

/// <summary>
/// Tells a [Tool] node whether it is authored content in the scene open in the editor. Such a node
/// must not change itself, because the editor would save the change. A node a build adds in the
/// editor (a terrain preview) has no owner chain to the edited scene and may run as at runtime.
/// </summary>
public static class EditorAuthoring
{
    /// <summary>True in the editor when <paramref name="node"/> is the edited scene root or saved in it.</summary>
    public static bool IsAuthored(Node node)
    {
        if (!Engine.IsEditorHint() || !node.IsInsideTree()) return false;
        var root = node.GetTree().EditedSceneRoot;
        if (root == null) return false;
        for (Node? n = node; n != null; n = n.Owner)
            if (n == root) return true;
        return false;
    }
}
