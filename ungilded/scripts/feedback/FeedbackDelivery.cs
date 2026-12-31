using System;
using System.Collections.Generic;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Feedback;

/// <summary>Posts a report to the tester channel's Discord webhook, once.</summary>
public static class FeedbackDelivery
{
    // Discord takes 2000 characters and 20 MB a file (docs.discord.com, webhook and reference pages).
    private const int NoteLimit = 1600;
    private const int PostNameLimit = 100;
    private const int NoPostsHere = 220003;
    private const int PictureLimit = 8 * 1024 * 1024;
    private const float SmallPictureQuality = 0.85f;
    private static readonly System.Net.Http.HttpClient Client = new() { Timeout = TimeSpan.FromSeconds(30) };

    /// <summary>True only when Discord has accepted the report. Errors go to the log by kind: their text could hold the address.</summary>
    public static async Task<bool> Send(FeedbackReport report)
    {
        if (TesterBuild.Address is not { } address) return false;
        try
        {
            // A forum channel needs a name for the post each report opens. A text channel refuses one.
            var (status, code, id) = await Task.Run(() => Post(address, report, named: true));
            if (code == NoPostsHere) (status, code, id) = await Task.Run(() => Post(address, report, named: false));
            if (status is >= 200 and < 300)
            {
                GD.Print($"[Feedback] Sent, status {status}, message {id}.");
                return true;
            }
            GD.PushWarning($"[Feedback] The report was refused with status {status}, code {code}.");
        }
        catch (Exception e)
        {
            GD.PushWarning($"[Feedback] The report could not be sent ({e.GetType().Name}).");
        }
        return false;
    }

    private static async Task<(int Status, int Code, string Id)> Post(Uri address, FeedbackReport report, bool named)
    {
        using var body = Body(report, named);
        using var request = new HttpRequestMessage(HttpMethod.Post, new UriBuilder(address) { Query = "wait=true" }.Uri) { Content = body };
        request.Headers.TryAddWithoutValidation("User-Agent", "DiscordBot (feedback-form, 1)");
        using var response = await Client.SendAsync(request);
        var (code, id) = Answer(await response.Content.ReadAsStringAsync());
        return ((int)response.StatusCode, code, id);
    }

    /// <summary>The start of the note's first line, or the place and time when there is no note.</summary>
    private static string PostName(FeedbackReport report)
    {
        string line = report.Note.Trim().Split('\n')[0].Trim();
        if (line.Length == 0) line = $"{DateTime.Now:HH:mm}, {report.Place}";
        return line.Length <= PostNameLimit ? line : line[..(PostNameLimit - 3)] + "...";
    }

    /// <summary>Discord's number for what was wrong, or 0, and the message's id, or "". Its text is not logged.</summary>
    private static (int Code, string Id) Answer(string text)
    {
        try
        {
            using var answer = JsonDocument.Parse(text);
            return (answer.RootElement.TryGetProperty("code", out var code) ? code.GetInt32() : 0,
                answer.RootElement.TryGetProperty("id", out var id) ? id.GetString() ?? "" : "");
        }
        catch (Exception e) when (e is JsonException or InvalidOperationException or FormatException)
        {
            return (0, "");
        }
    }

    private static MultipartFormDataContent Body(FeedbackReport report, bool named)
    {
        string note = report.Note.Length <= NoteLimit ? report.Note : report.Note[..NoteLimit] + "\n(The rest is in report.json.)";
        var fields = new Dictionary<string, object>
        {
            ["content"] = $"{note}\n-# Build {TesterBuild.FullVersion}, {report.Place}",
            ["allowed_mentions"] = new { parse = Array.Empty<string>() },
        };
        if (named) fields["thread_name"] = PostName(report);
        string message = JsonSerializer.Serialize(fields);
        var body = new MultipartFormDataContent { { new StringContent(message, Encoding.UTF8, "application/json"), "payload_json" } };
        int files = 0;
        AddPicture(report.Marked ?? report.Picture, "picture", required: true);
        if (report.Marked != null) AddPicture(report.Picture, "unmarked", required: false);
        Add(body, files++, Encoding.UTF8.GetBytes(report.Facts), "report.json", "application/json");
        Add(body, files, Encoding.UTF8.GetBytes(report.Log), "log.txt", "text/plain");
        return body;

        void AddPicture(Image image, string name, bool required)
        {
            byte[] png = image.SavePngToBuffer();
            if (png.Length <= PictureLimit) Add(body, files++, png, name + ".png", "image/png");
            else if (required) Add(body, files++, image.SaveJpgToBuffer(SmallPictureQuality), name + ".jpg", "image/jpeg");
        }
    }

    private static void Add(MultipartFormDataContent body, int index, byte[] data, string name, string type)
    {
        var part = new ByteArrayContent(data);
        part.Headers.ContentType = new MediaTypeHeaderValue(type);
        body.Add(part, $"files[{index}]", name);
    }
}
