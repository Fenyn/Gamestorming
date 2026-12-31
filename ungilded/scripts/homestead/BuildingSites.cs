using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Puts the buildings on the map the party is on as far as they are built, in place of the ruins and the growth.</summary>
public partial class BuildingSites : Node
{
    /// <summary>The godot group of the parts of the map a building can clear away.</summary>
    [Export] public StringName YardPart { get; set; } = "";

    /// <summary>The parts with loose plants.</summary>
    [Export] public string[] Plants { get; set; } = Array.Empty<string>();

    [Export] public FieldSegment Field { get; set; } = null!;
    [Export] public BuildingSite[] Sites { get; set; } = Array.Empty<BuildingSite>();

    /// <summary>Lamps are lit from this minute of the day on, and until this one.</summary>
    [Export] public int LampsFrom { get; set; } = 1110;
    [Export] public int LampsUntil { get; set; } = 390;

    private readonly Dictionary<BuildingSite, (int Stage, bool Underway)> _drawn = new();
    private readonly Dictionary<BuildingSite, List<BuildingStage>> _standing = new();
    private bool? _dark;

    /// <summary>The lamps are lit.</summary>
    public bool Dark => _dark == true;

    public IEnumerable<FarmPlace> Places => _standing.Values.SelectMany(s => s).SelectMany(s => s.Places);

    /// <summary>The beds of a finished house, or none.</summary>
    public Node3D[] Beds => _standing.Values.SelectMany(s => s).Select(s => s.Beds).FirstOrDefault(b => b.Length > 0) ?? Array.Empty<Node3D>();

    /// <summary>Whether a building or its scaffold stands here.</summary>
    public bool Covers(Vector3 at) => _drawn.Any(d => d.Value != default && d.Key.Holds(Ground.ToLocal(at)));

    /// <summary>The map that was drawn is gone, and the buildings on it with it.</summary>
    public void Forget()
    {
        _drawn.Clear();
        _standing.Clear();
    }

    private IEnumerable<BuildingSite> Here => Sites.Where(site => site.Screen == Field.Floor.ActiveScreen);

    public bool NeedsDraw(Buildings buildings) => Here.Any(site => _drawn.GetValueOrDefault(site) != Now(site, buildings));

    public void Draw(Buildings buildings)
    {
        bool changed = false;
        foreach (var site in Here)
        {
            var now = Now(site, buildings);
            if (_drawn.GetValueOrDefault(site) == now) continue;
            if (_drawn.GetValueOrDefault(site) == default) Clear(site);
            if (now.Stage > 0 && _drawn.GetValueOrDefault(site).Stage == 0) Free(site.ClearsWhenDone);
            _drawn[site] = now;
            foreach (var old in _standing.GetValueOrDefault(site) ?? new()) old.Free();
            _standing[site] = site.SceneOf(buildings[site.Project]).Select(scene => scene.Instantiate<BuildingStage>()).ToList();
            foreach (var stage in _standing[site])
            {
                Ground.AddChild(stage);
                stage.Dark = Dark;
            }
            changed = true;
        }
        if (changed) Field.Overhead.WireOverhead();
        ShowWaiting(buildings);
    }

    public void ShowWaiting(Buildings buildings)
    {
        foreach (var (site, stages) in _standing)
            foreach (var stage in stages) stage.ShowWaiting(buildings[site.Project].Waiting);
    }

    public void ShowMinute(int minute)
    {
        bool dark = minute >= LampsFrom || minute < LampsUntil;
        if (dark == _dark) return;
        _dark = dark;
        foreach (var stage in _standing.Values.SelectMany(s => s)) stage.Dark = dark;
    }

    private static (int Stage, bool Underway) Now(BuildingSite site, Buildings buildings) => (buildings[site.Project].Stage, buildings[site.Project].Underway);

    /// <summary>The parts of the map that stands.</summary>
    public IEnumerable<Node3D> Parts => GetTree().GetNodesInGroup(YardPart).OfType<Node3D>();

    /// <summary>The map's own things, so the field finds the houses among them and opens them round whoever they hide.</summary>
    private Node3D Ground => Parts.First().GetParent<Node3D>();

    private void Clear(BuildingSite site)
    {
        Free(site.Clears);
        foreach (var part in Parts.Where(part => Plants.Contains(part.Name.ToString())).ToList())
            foreach (var plant in part.GetChildren().OfType<MeshInstance3D>().Where(p => site.Holds(p.Position)).ToList()) plant.Free();
    }

    private void Free(string[] groups)
    {
        foreach (var part in Parts.Where(part => groups.Contains(part.Name.ToString())).ToList()) part.Free();
    }
}
