using Godot;
using Ungilded.Combat.Presentation;

namespace Ungilded.HostTests;

[TestFixture]
public class BillboardContactHostTests
{
    [TestCase(0f, 0.6f, 0.8f)]
    [TestCase(0.6f, 0.6f, 0.5f)]
    [TestCase(-0.7f, 0.3f, -0.5f)]
    public void ImpactIsOutsideTheSpritePlaneWithoutMovingAcrossIt(float x, float y, float z)
    {
        var normal = new Vector3(x, y, z).Normalized();
        var axis = new Vector3(3, 0.6f, 5);
        var center = new Vector3(3, 1.1f, 5);
        var result = BillboardContact.Position(axis, center, normal, 0.25f);
        Assert.That((result - center).Dot(normal), Is.EqualTo(0.25f).Within(0.00001f));
        Assert.That((result - axis).Cross(normal).Length(), Is.LessThan(0.00001f));
    }

    [Test]
    public void RaisedSpritesUseTheirRaisedSurface()
    {
        var normal = new Vector3(1, 1, 1).Normalized();
        var axis = new Vector3(0, 0.6f, 0);
        var center = new Vector3(0, 1.1f, 0);
        var lift = Vector3.Up * 3;
        var grounded = BillboardContact.Position(axis, center, normal, 0.2f);
        var raised = BillboardContact.Position(axis + lift, center + lift, normal, 0.2f);
        Assert.That(raised.DistanceTo(grounded + lift), Is.LessThan(0.00001f));
    }
}
