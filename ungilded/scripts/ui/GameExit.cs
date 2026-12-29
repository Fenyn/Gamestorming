using System;
using Godot;

namespace Ungilded.UI;

/// <summary>Closes the game.</summary>
public static class GameExit
{
    /// <summary>Let go of C# objects that wrap engine ones while the engine is still there. A finalizer that ran after it was gone
    /// crashed the game on closing with 0xC0000005.</summary>
    public static void Settle()
    {
        GC.Collect();
        GC.WaitForPendingFinalizers();
    }

    public static void Quit(SceneTree tree)
    {
        Settle();
        tree.Quit();
    }
}
