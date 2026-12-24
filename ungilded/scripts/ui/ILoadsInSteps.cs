using System;
using System.Threading.Tasks;

namespace Ungilded.UI;

/// <summary>A scene with more to build once it is in the tree, which <see cref="LoadingScreen"/> covers.</summary>
public interface ILoadsInSteps
{
    /// <summary>Called before the scene enters the tree. <paramref name="progress"/> takes the share done,
    /// 0 to 1. The task completes when the scene is ready to be seen.</summary>
    Task LoadBehind(Action<float> progress);
}
