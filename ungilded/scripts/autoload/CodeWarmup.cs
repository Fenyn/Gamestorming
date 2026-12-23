using System;
using System.Linq;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Threading;
using PF2e;

namespace Ungilded.Autoload;

/// <summary>
/// Compiles the game's and the rules' methods on background threads as the game starts. .NET compiles a
/// method the first time it runs, so without this the first Strike, spell and enemy turn of a session
/// each held a frame for 60 to 100 ms. Generic methods still compile on first use.
/// </summary>
public static class CodeWarmup
{
    private const int Threads = 3;

    private const BindingFlags Declared = BindingFlags.DeclaredOnly | BindingFlags.Public | BindingFlags.NonPublic
        | BindingFlags.Instance | BindingFlags.Static;

    private static int _started;

    /// <summary>Threads still compiling.</summary>
    public static int Running => _running;
    private static int _running;

    public static void Start()
    {
        if (Interlocked.Exchange(ref _started, 1) != 0) return;
        var types = new[] { typeof(Log).Assembly, typeof(CodeWarmup).Assembly }.SelectMany(assembly => assembly.GetTypes())
            .Where(type => !type.ContainsGenericParameters && type.Namespace?.StartsWith("Ungilded.Dev") != true).ToArray();
        int next = -1;
        _running = Threads;
        for (int i = 0; i < Threads; i++)
            new Thread(() =>
            {
                for (int at; (at = Interlocked.Increment(ref next)) < types.Length;) Compile(types[at]);
                Interlocked.Decrement(ref _running);
            }) { IsBackground = true, Priority = ThreadPriority.BelowNormal, Name = "Code warmup" }.Start();
    }

    private static void Compile(Type type)
    {
        foreach (var method in type.GetMethods(Declared).Cast<MethodBase>().Concat(type.GetConstructors(Declared)))
        {
            if (method.IsAbstract || method.ContainsGenericParameters) continue;
            try { RuntimeHelpers.PrepareMethod(method.MethodHandle); }
            catch (Exception) { /* A method that cannot compile ahead reports its own error when it runs. */ }
        }
    }
}
