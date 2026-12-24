using System;
using System.Threading.Tasks;
using Ungilded.UI;

namespace Ungilded.Story;

/// <summary>Behind the loading screen the first floor is built before the intro's first page, so no page
/// shares its frames with the build. A run that opens another way builds it behind the pages
/// (PrologueDirector.Intro.cs).</summary>
public partial class PrologueDirector : ILoadsInSteps
{
    /// <summary>Milliseconds of a frame the build may use while only the loading screen shows.</summary>
    private const double LoadingFrameMs = 25;

    /// <summary>Share of the bar still open that each step of the build takes. The steps are not known ahead.</summary>
    private const float StepShare = 0.03f;

    private readonly TaskCompletionSource _loaded = new();
    private Action<float>? _loading;

    public Task LoadBehind(Action<float> progress)
    {
        _loading = progress;
        return _loaded.Task;
    }

    /// <summary>Build and pose the planned field when a loading screen covers the start.</summary>
    private async Task LoadIntroField()
    {
        if (_loading is not { } progress) return;
        _loading = null;
        BuildIntroField(overPages: false);
        if (_intro is { } stage)
        {
            var building = stage.Segment.Building;
            await building.OverFrames(stage.Segment, LoadingFrameMs,
                () => progress(building.Done ? 1f : 1f - MathF.Pow(1f - StepShare, building.Ran)));
            if (!IsInsideTree()) return;
            PoseIntroField();
        }
        _loaded.TrySetResult();
    }
}
