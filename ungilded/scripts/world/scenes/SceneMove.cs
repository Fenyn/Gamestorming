using Godot;

namespace Ungilded.World;

/// <summary>What one person does in a <see cref="SceneMove"/>.</summary>
public enum SceneAct
{
    /// <summary>Be on the mark at once.</summary>
    Stand,
    /// <summary>Walk or run to the mark at <see cref="SceneMove.Speed"/>.</summary>
    Go,
    Face,
    /// <summary>Close the grip on whoever is in front.</summary>
    Grip,
    /// <summary>Bite <see cref="SceneMove.Other"/>: the view shakes, and the bitten one jerks back and falls.</summary>
    Bite,
    /// <summary>Swing once, and <see cref="SceneMove.Other"/> crumbles on the contact frame.</summary>
    Slay,
    /// <summary>Lie on the ground, awake.</summary>
    Lie,
    /// <summary>Get up, with <see cref="SceneMove.Clip"/> when the art has it.</summary>
    Rise,
    /// <summary>The camera is at the mark at once, <see cref="SceneMove.Distance"/> metres off. Needs no actor.</summary>
    Cut,
    /// <summary>Go to the mark with the face to <see cref="SceneMove.Toward"/> all the way.</summary>
    Back,
    /// <summary>Hold <see cref="SceneMove.Clip"/>. Art without it stands as before.</summary>
    Pose,
    /// <summary>Flinch. With <see cref="SceneMove.Other"/>, from that one's blow: it shows as a hit and drives a hero to the mark.</summary>
    Hurt,
    /// <summary>Be out of sight, as when a picture of two bodies stands in for both. A <see cref="Stand"/> shows them again.</summary>
    Hide,
    /// <summary>The lantern falls from the hand and burns low where it lands.</summary>
    DropLantern,
    /// <summary>The view shakes as at a bite, or by <see cref="SceneMove.Distance"/> metres where that is under 1.</summary>
    Shake,
    /// <summary>The sound <see cref="SceneMove.Clip"/> plays.</summary>
    Sound,
    /// <summary>Hold the lantern <see cref="SceneMove.Other"/> holds, lit the same way.</summary>
    TakeLantern,
    /// <summary>Play <see cref="SceneMove.Clip"/> from its end to its start, as to get up again from a fall.</summary>
    Rewind,
    /// <summary>Be where <see cref="SceneMove.Other"/> is, who goes out of sight, and act under that name from now on: the same person in other art.</summary>
    TakePlace,
    /// <summary><see cref="SceneMove.Thing"/> is there from now on, on the floor under its own node.</summary>
    Show,
    /// <summary><see cref="SceneMove.Thing"/> is gone.</summary>
    Clear,
    /// <summary>The camera moves to the mark over <see cref="SceneMove.Eases"/> seconds, slowly at both ends. Needs no actor.</summary>
    Glide,
    /// <summary>Be drawn <see cref="SceneMove.Distance"/> metres nearer to the camera, as the map's figures are, from <see cref="SceneMove.Eases"/> seconds on.</summary>
    Pull,
    /// <summary>The music of the fight before the scene fades over <see cref="SceneMove.Eases"/> seconds. Needs no actor.</summary>
    EndFightMusic,
    /// <summary>A hero on the ground crawls to the mark: <see cref="SceneMove.Clip"/> <see cref="SceneMove.EndsOn"/> times over, moving by
    /// <see cref="MapScene.CrawlSteps"/>, and then <see cref="SceneMove.Then"/> from picture <see cref="SceneMove.StartsOn"/>.</summary>
    Crawl,
    /// <summary>The low plants of the map are gone up to <see cref="SceneMove.Distance"/> metres either side of the mark, and as far as
    /// <see cref="MapScene.PlantsBefore"/> metres from it towards the camera. Needs no actor.</summary>
    ClearPlants,
}

/// <summary>Whether a <see cref="SceneMove"/> depends on how the fight before the scene left the Player.</summary>
public enum SceneWhen { Always, PlayerStood, PlayerFell }

/// <summary>One thing one person does in a <see cref="SceneStep"/>. The node is the mark on the floor where a
/// <see cref="SceneAct.Stand"/> or a <see cref="SceneAct.Go"/> ends.</summary>
public partial class SceneMove : Marker3D
{
    /// <summary>A hero id, or a <see cref="FieldFigure.ActorId"/> of the map.</summary>
    [Export] public StringName Actor { get; set; } = "";
    [Export] public SceneAct Act { get; set; }
    [Export] public SceneWhen When { get; set; }

    /// <summary>Seconds after the step starts.</summary>
    [Export] public float At { get; set; }

    /// <summary>Metres per second.</summary>
    [Export] public float Speed { get; set; } = 1.6f;

    /// <summary>For a <see cref="SceneAct.Cut"/>: metres from the camera to the mark, its angle down in degrees, and the
    /// metres a second it goes on closing in.</summary>
    [Export] public float Distance { get; set; } = 10f;
    [Export] public float Pitch { get; set; } = 24f;
    [Export] public float PushIn { get; set; }

    /// <summary>The clip to stand with once the walk or the clip is over. Empty stands with the art's own.</summary>
    [Export] public StringName Then { get; set; } = "";

    /// <summary>The one to face, at the end of a <see cref="SceneAct.Go"/>. Empty keeps the way they came.</summary>
    [Export] public StringName Toward { get; set; } = "";

    /// <summary>Who takes the bite or the blow.</summary>
    [Export] public StringName Other { get; set; } = "";

    /// <summary>The art's clip for a bite or a blow (its Strike) or a rise (its pose), or for the walk of a map's figure at the
    /// <see cref="Speed"/> it was drawn for. Empty plays the art's plain attack, stands up at once, or walks with the art's
    /// own clip.</summary>
    [Export] public StringName Clip { get; set; } = "";

    /// <summary>For a <see cref="SceneAct.Back"/> with a <see cref="Clip"/>: the metres a second it was drawn for, and the picture (from 0) to stop on.</summary>
    [Export] public float ClipSpeed { get; set; } = 1f;
    [Export] public int EndsOn { get; set; }

    /// <summary>The picture (from 0) that walk starts on, whatever pace the clip then takes. -1 leaves it to the length of the way.</summary>
    [Export] public int StartsOn { get; set; } = -1;

    /// <summary>Seconds a <see cref="SceneAct.Go"/> or a <see cref="SceneAct.Back"/> takes to get up to speed and to slow down again. The walk
    /// then ends on the picture <see cref="EndsOn"/>. 0 goes at one speed. For a <see cref="SceneAct.Glide"/> or a <see cref="SceneAct.Face"/>: how long it takes.</summary>
    [Export] public float Eases { get; set; }

    /// <summary>One who eases stands on that last picture until the next move.</summary>
    [Export] public bool StaysOn { get; set; }

    /// <summary>A <see cref="SceneAct.Pose"/> waits until the clip now running reaches its end.</summary>
    [Export] public bool AfterLoop { get; set; }

    /// <summary>What a <see cref="SceneAct.Show"/> or a <see cref="SceneAct.Clear"/> is about.</summary>
    [Export] public Node3D? Thing { get; set; }
}
