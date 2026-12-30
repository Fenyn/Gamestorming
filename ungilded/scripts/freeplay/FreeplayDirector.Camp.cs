using System;
using Godot;

namespace Ungilded.Freeplay;

/// <summary>The camp: the party screen, and the frame its library pages share.</summary>
public partial class FreeplayDirector
{
    private Setup.PartySetup _setup = null!;
    private Action? _campBack;

    private void WireSetup()
    {
        _setup = GetNode<Setup.PartySetup>("%PartySetup");
        _setup.Changed += () => Guard(Save);
        _setup.DepartRequested += () => Guard(Embark);
        _setup.BlueprintsRequested += () => Guard(Home != null ? ShowStash : ShowBlueprints);
        _setup.AchievementsRequested += () => Guard(() => ShowAchievements());
        _setup.BestiaryRequested += () => Guard(() => ShowBestiary());
        _setup.TitleRequested += () => Guard(() => { Save(); if (Home != null) Home.Leave(); else GetTree().ChangeSceneToFile(TitleScenePath); });
    }

    public void ShowCamp()
    {
        Clear();
        _runScreen.Visible = false;
        _setup.Open(Session);
        if (Home?.Barred is { } reason && !OwnHeroes.Creating(Session.Progress)) _setup.ShowNotice(reason);
    }

    private void CampDetail(string title, string subtitle, bool library = false)
    {
        Clear(); _runScreen.Visible = false; _assembly.SetActive(true);
        _assembly.Detail(title, subtitle, library);
        SetCampBack(ShowCamp, "Back to party");
        _assembly.GetNode<Button>("%Back").GrabFocus();
    }

    /// <summary>Make room for a page over the party's room.</summary>
    private void OpenLibrary()
    {
        Clear();
        _runScreen.Visible = false;
        _assembly.ShowStage();
    }

    private void SetCampBack(Action action, string label)
    { _campBack = action; _assembly.GetNode<Button>("%Back").Text = label; }

    /// <summary>Put a hero in a place of the party.</summary>
    public bool ReplacePartyMember(int slot, string heroId)
    {
        if (!Session.Progress.SetPartyMember(slot, heroId)) return false;
        Save(); ShowCamp(); return true;
    }

    private Label CampHeading(Node parent, string text)
    {
        var label = Text(parent, text); label.ThemeTypeVariation = "DetailHeading";
        label.RemoveThemeFontSizeOverride("font_size"); return label;
    }

    private Label CampContext(Node parent, string text)
    {
        var label = Text(parent, text); label.ThemeTypeVariation = "DetailContext";
        label.RemoveThemeFontSizeOverride("font_size"); return label;
    }

    private static void ClearCampRows(Node parent)
    {
        foreach (var child in parent.GetChildren()) { parent.RemoveChild(child); child.QueueFree(); }
    }

    private void ClearCampPreview()
    {
        ClearCampRows(_assembly.Right);
        _assembly.GetNode<ScrollContainer>("%DetailRightScroll").ScrollVertical = 0;
    }
}
