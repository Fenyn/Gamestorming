using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>
/// A scene acted out on a map, for a story beat whose people move between the lines. <see cref="FieldSegment"/> plays it: the
/// opening step while the screen is black, a step for each <see cref="Story.Cutscene.SceneStepCue"/> of the lines, and the
/// closing step after the last line, whichever line that is.
/// </summary>
public partial class MapScene : Node3D
{
    /// <summary>The beat id of the story spot. "beat:after" is the scene that follows the beat's fight.</summary>
    [Export] public string Beat { get; set; } = "";
    [Export] public SceneStep[] Steps { get; set; } = System.Array.Empty<SceneStep>();
    [Export] public SceneStep? Opening { get; set; }
    [Export] public SceneStep? Closing { get; set; }

    /// <summary>Seconds the black stays on the opening while everyone takes their pose and the camera settles.</summary>
    [Export] public float OpeningSeconds { get; set; } = 1f;

    /// <summary>Seconds the camera takes from the last picture of the fight before the scene to the scene's own, where no black lies between them.</summary>
    [Export] public float JoinSeconds { get; set; } = 1.1f;

    /// <summary>Seconds of the closing step before the screen fades.</summary>
    [Export] public float ClosingSeconds { get; set; } = 3f;

    /// <summary>Seconds a blow drives a hero to its mark, and the effect of the hit with its scale.</summary>
    [Export] public float KnockSeconds { get; set; } = 0.35f;

    /// <summary>For a hero with a clip of the fall: metres forward in each of its pictures, so that the feet stand still.</summary>
    [Export] public float[] FallSteps { get; set; } = { 0f, 0.04f, 0.08f, 0.14f, 0.18f, 0.24f, 0.28f, 0.34f, 0.38f, 0.44f, 0.5f, 0.54f, 0.6f, 0.66f, 0.7f, 0.76f, 0.78f, 0.82f };

    /// <summary>Metres forward in each picture of the crawl, so that the planted hand stands still.</summary>
    [Export] public float[] CrawlSteps { get; set; } = { 0f, 0f, 0f, 0f, 0.04f, 0.08f, 0.14f, 0.22f, 0.24f };

    /// <summary>For <see cref="SceneAct.ClearPlants"/>: metres towards the camera, and how tall a plant of the map may be to go.</summary>
    [Export] public float PlantsBefore { get; set; } = 2.6f;
    [Export] public float PlantsTall { get; set; } = 1f;

    [Export] public PackedScene? HitFx { get; set; }
    [Export] public float HitFxScale { get; set; } = 0.8f;

    /// <summary>The shake of a bite, and the seconds from the bite until the bitten one falls.</summary>
    [Export] public float ShakeMetres { get; set; } = 0.12f;
    [Export] public float ShakeSeconds { get; set; } = 0.45f;
    [Export] public float FallSeconds { get; set; } = 0.35f;

    /// <summary>How far pale skin and cloth are held back in this scene's light, and the share of the look's rim that everyone in it takes
    /// (<see cref="Ungilded.Combat.BillboardSpriteAnimator.SetPale"/>).</summary>
    [Export] public float PaleEase { get; set; }
    [Export] public float KeyRimShare { get; set; } = 1f;

    /// <summary>The scene is about to open. <paramref name="end"/> is how the fight before it left everyone, if there was one.
    /// <paramref name="clear"/> tells whether a hero can walk straight from one point to another.
    /// <paramref name="friend"/> and <paramref name="player"/> are the pictures of the two.</summary>
    public virtual void Prepare(Ungilded.Content.WaveFightEnd? end, System.Func<Vector3, float> heightAt, System.Func<Vector3, Vector3, bool> clear,
        SpriteFrames? friend, SpriteFrames? player) { }

    public SceneStep? Step(StringName id) => Steps.FirstOrDefault(s => s.Id == id);
}
