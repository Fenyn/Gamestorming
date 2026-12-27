using System.Collections.Generic;
using Godot;

namespace Ungilded.World;

/// <summary>The shape of a mesh with one normal at each corner, so that it grows without tearing apart at its hard edges.</summary>
public static class ShellMesh
{
    /// <summary>Corners this near each other are one, metres.</summary>
    private const float Weld = 0.0005f;

    public static ArrayMesh Of(Mesh mesh)
    {
        var faces = mesh.GetFaces();
        var cornerAt = new Dictionary<Vector3I, int>();
        var corners = new List<Vector3>();
        var normals = new List<Vector3>();
        var indices = new int[faces.Length];
        for (int i = 0; i < faces.Length; i++)
        {
            var key = (Vector3I)(faces[i] / Weld).Round();
            if (!cornerAt.TryGetValue(key, out int corner))
            {
                cornerAt[key] = corner = corners.Count;
                corners.Add(faces[i]);
                normals.Add(Vector3.Zero);
            }
            indices[i] = corner;
        }
        for (int i = 0; i + 2 < faces.Length; i += 3)
        {
            // A front face winds clockwise.
            var normal = (faces[i] - faces[i + 2]).Cross(faces[i] - faces[i + 1]);
            for (int c = 0; c < 3; c++) normals[indices[i + c]] += normal;
        }
        var middle = mesh.GetAabb().GetCenter();
        for (int i = 0; i < normals.Count; i++)
            normals[i] = normals[i].IsZeroApprox() ? (corners[i] - middle).Normalized() : normals[i].Normalized();

        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = corners.ToArray();
        arrays[(int)Mesh.ArrayType.Normal] = normals.ToArray();
        arrays[(int)Mesh.ArrayType.Index] = indices;
        var shell = new ArrayMesh();
        if (corners.Count > 0) shell.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, arrays);
        return shell;
    }
}
