using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using Godot;

namespace Ungilded.Autoload;

/// <summary>
/// Sets up C# scripts on the main thread as the game starts, before any worker thread loads a file that uses one.
/// Godot 4.6 keeps one plain dictionary of the engine classes that scripts derive from and adds a class the first time a
/// script needs it. Two threads that add at once can break the dictionary, and every script that then fails stays
/// without its base class for the session. One script of each engine class fills it. Scripts of resources are all set
/// up here, since sprite definitions load on worker threads.
/// </summary>
public static class ScriptSetup
{
    /// <summary>Holds the scripts, so the engine does not drop them and set them up again on a worker thread.</summary>
    private static readonly List<Script> Held = new();

    public static void Run()
    {
        if (Held.Count > 0) return;
        var bases = new HashSet<Type>();
        foreach (var type in typeof(ScriptSetup).Assembly.GetTypes().Where(t => typeof(GodotObject).IsAssignableFrom(t) && !t.ContainsGenericParameters))
        {
            if (type.GetCustomAttributes<ScriptPathAttribute>(inherit: false).FirstOrDefault()?.Path is not { } path) continue;
            if (!bases.Add(EngineClass(type)) && !typeof(Resource).IsAssignableFrom(type)) continue;
            if (ResourceLoader.Load<Script>(path) is { } script) Held.Add(script);
        }
    }

    private static Type EngineClass(Type type)
    {
        while (type.Assembly != typeof(GodotObject).Assembly) type = type.BaseType!;
        return type;
    }
}
