using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>A house in the street ends in a closed top where it is cut. The rooms the scene has under its lids are not shown. A wall of
/// a room the party walks into has no lids of its own, and nothing changes there.</summary>
public partial class CutHouse
{
    private static readonly StringName Closed = "closed";

    private bool _topsClosed;

    /// <summary>True for a house in the street, and false for a wall of a room.</summary>
    private bool EndsClosed => Lids.Any(lid => !Floors.Contains(lid));

    /// <summary>Put the closed tops in the place of the rooms. Once is enough.</summary>
    private void CloseTops()
    {
        if (_topsClosed) return;
        _topsClosed = true;
        for (int i = 0; i < Lids.Length; i++)
        {
            var lid = Lids[i];
            if (Floors.Contains(lid)) continue;
            var rooms = Meshes(lid).OfType<MeshInstance3D>().Where(mesh => mesh.Mesh != null).ToList();
            if (rooms.Count == 0 || rooms[0].GetActiveMaterial(0) is not ShaderMaterial boards) continue;
            var into = lid.GlobalTransform.AffineInverse();
            // The walls of the foot end over its boards. Every other floor ends where the boards on it lie.
            float height = i == 0 ? (into * ToGlobal(Vector3.Up * Tops[0])).Y : rooms.Min(mesh => (into * mesh.GlobalTransform * mesh.GetAabb()).Position.Y);
            var walls = Meshes(Floors[i]).OfType<MeshInstance3D>().Where(mesh => mesh.Mesh != null).Select(mesh => (mesh.Mesh, into * mesh.GlobalTransform));
            // The scene's low blocks under the houses of the road wear the same material, and change with it.
            boards.SetShaderParameter(Closed, true);
            // The town wall is a facing with one plain lid, and has nothing behind it at any height.
            bool open = i == 0 || lid is MeshInstance3D;
            var corner = into * GlobalPosition;
            var top = HouseTop.Build(walls, height, new Rect2(corner.X, corner.Z, Size.X, Size.Z), boards, open ? corner.Y : null);
            foreach (var child in lid.GetChildren())
            {
                lid.RemoveChild(child);
                child.QueueFree();
            }
            if (lid is MeshInstance3D self) self.Mesh = top;
            else lid.AddChild(new MeshInstance3D { Name = "Top", Mesh = top });
            _meshes.Remove(lid);
        }
    }
}
