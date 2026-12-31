namespace Ungilded.World;

/// <summary>What is said, and the person of the map it is said with, if any.</summary>
internal readonly record struct CurrentTalk(TalkEntry Entry, WardPerson? Person);
