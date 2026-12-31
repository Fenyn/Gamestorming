using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.World;

/// <summary>What the people of a <see cref="MapScene"/> do close to the ground, and the plants that would hide them there.</summary>
public partial class FieldScenes
{
    private void Crawl(Node3D person, BillboardSpriteAnimator sprite, SceneMove move)
    {
        if (_scene is not { CrawlSteps.Length: > 0 } scene || sprite.ClipSeconds(move.Clip) <= 0f) return;
        _actors.FinishApproach(person);
        Vector3 start = person.GlobalPosition, end = move.GlobalPosition;
        var steps = scene.CrawlSteps;
        int pulls = Mathf.Max(1, move.EndsOn), done = 0, picture = 0;
        void Shift(float share)
        {
            var at = start.Lerp(end, share);
            person.GlobalPosition = at with { Y = _floor.Ground?.HeightAt(at) ?? at.Y };
        }
        sprite.HoldPose(move.Clip, stays: true);
        var crawl = CreateTween();
        crawl.TweenMethod(Callable.From<float>(_ =>
        {
            if (sprite.DrawnClip != move.Clip || done >= pulls) return;
            if (sprite.DrawnFrame < picture) done++;
            picture = sprite.DrawnFrame;
            Shift(Mathf.Min(1f, (done + steps[Mathf.Min(picture, steps.Length - 1)] / steps[^1]) / pulls));
            if (done >= pulls) sprite.HoldPose(move.Then, stays: true, move.StartsOn);
        }), 0f, 1f, sprite.ClipSeconds(move.Clip) * pulls + 0.2f);
        crawl.TweenCallback(Callable.From(() =>
        {
            Shift(1f);
            if (sprite.HeldPose == move.Clip) sprite.HoldPose(move.Then, stays: true, move.StartsOn);
        }));
    }

    private void ClearPlants(Vector3 mark, float aside, MapScene scene)
    {
        foreach (var found in new Node[] { _inputs.Stage, _inputs.RoomLayer }.SelectMany(root => root.FindChildren("*", nameof(MultiMeshInstance3D), recursive: true, owned: false)))
        {
            if (found is not MultiMeshInstance3D { Multimesh: { Mesh: { } mesh, TransformFormat: MultiMesh.TransformFormatEnum.Transform3D } plants } drawn) continue;
            float tall = mesh.GetAabb().Size.Y;
            for (int i = 0; i < plants.InstanceCount; i++)
            {
                var own = plants.GetInstanceTransform(i);
                var off = drawn.GlobalTransform * own.Origin - mark;
                if (Mathf.Abs(off.X) > aside || off.Z < 0f || off.Z > scene.PlantsBefore || tall * own.Basis.Scale.Y > scene.PlantsTall) continue;
                plants.SetInstanceTransform(i, own with { Basis = Basis.FromScale(Vector3.One * 0.0001f) });
            }
        }
    }
}
