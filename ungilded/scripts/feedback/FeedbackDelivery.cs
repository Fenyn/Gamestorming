using System;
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
    private const int PictureLimit = 8 * 1024 * 1024;
    private const float SmallPictureQuality = 0.85f;
    private static readonly System.Net.Http.HttpClient Client = new() { Timeout = TimeSpan.FromSeconds(30) };

    /// <summary>True only when Discord has accepted the report. Errors go to the log by kind: their text could hold the address.</summary>
    public static async Task<bool> Send(FeedbackReport report)
    {
        if (TesterBuild.Address is not { } address) return false;
        try
        {
            using var response = await Task.Run(async () =>
            {
                using var body = Body(report);
                using var request = new HttpRequestMessage(HttpMethod.Post, new UriBuilder(address) { Query = "wait=true" }.Uri) { Content = body };
                request.Headers.TryAddWithoutValidation("User-Agent", "DiscordBot (feedback-form, 1)");
                return await Client.SendAsync(request);
            });
            if (response.IsSuccessStatusCode) return true;
            GD.PushWarning($"[Feedback] The report was refused with status {(int)response.StatusCode}.");
        }
        catch (Exception e)
        {
            GD.PushWarning($"[Feedback] The report could not be sent ({e.GetType().Name}).");
        }
        return false;
    }

    private static MultipartFormDataContent Body(FeedbackReport report)
    {
        string note = report.Note.Length <= NoteLimit ? report.Note : report.Note[..NoteLimit] + "\n(The rest is in report.json.)";
        string message = JsonSerializer.Serialize(new
        {
            content = $"{note}\n-# Build {TesterBuild.Version}, {report.Place}",
            allowed_mentions = new { parse = Array.Empty<string>() },
        });
        var body = new MultipartFormDataContent { { new StringContent(message, Encoding.UTF8, "application/json"), "payload_json" } };
        byte[] picture = report.Picture.SavePngToBuffer();
        if (picture.Length <= PictureLimit) Add(body, 0, picture, "picture.png", "image/png");
        else Add(body, 0, report.Picture.SaveJpgToBuffer(SmallPictureQuality), "picture.jpg", "image/jpeg");
        Add(body, 1, Encoding.UTF8.GetBytes(report.Facts), "report.json", "application/json");
        Add(body, 2, Encoding.UTF8.GetBytes(report.Log), "log.txt", "text/plain");
        return body;
    }

    private static void Add(MultipartFormDataContent body, int index, byte[] data, string name, string type)
    {
        var part = new ByteArrayContent(data);
        part.Headers.ContentType = new MediaTypeHeaderValue(type);
        body.Add(part, $"files[{index}]", name);
    }
}
