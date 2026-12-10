using System.IO.Compression;

namespace SaefAar.Tests;

public sealed class CommandsTests : IDisposable
{
    private readonly string folder = Path.Combine(Path.GetTempPath(), $"saef_aar_{Guid.NewGuid():N}");

    public void Dispose()
    {
        if (Directory.Exists(folder))
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    [Fact]
    public void A_session_is_written_line_by_line_and_gzipped_on_close()
    {
        var commands = new Commands(folder);

        Assert.StartsWith("OK|", commands.Run("open", ["20261212-180211_SAEF_Test"]));
        Assert.Equal("OK", commands.Run("write", ["{\"k\":\"start\",\"t\":0}"]));
        Assert.Equal("OK", commands.Run("write", ["{\"k\":\"end\",\"t\":12.5}"]));
        Assert.Equal("OK", commands.Run("attendance", ["{\"players\":[]}"]));
        var closed = commands.Run("close", []);

        var packed = Path.Combine(folder, "20261212-180211_SAEF_Test.aar.jsonl.gz");
        Assert.Equal($"OK|{packed}", closed);
        Assert.False(File.Exists(Path.Combine(folder, "20261212-180211_SAEF_Test.aar.jsonl")));
        using var reader = new StreamReader(new GZipStream(File.OpenRead(packed), CompressionMode.Decompress));
        Assert.Equal("{\"k\":\"start\",\"t\":0}\n{\"k\":\"end\",\"t\":12.5}\n", reader.ReadToEnd());
        Assert.Equal("{\"players\":[]}", File.ReadAllText(Path.Combine(folder, "20261212-180211_SAEF_Test.attendance.json")));
    }

    [Fact]
    public void Writing_without_a_session_is_an_error()
    {
        Assert.StartsWith("ERROR|", new Commands(folder).Run("write", ["{}"]));
    }

    [Fact]
    public void An_unknown_command_is_an_error()
    {
        Assert.StartsWith("ERROR|", new Commands(folder).Run("explode", []));
    }

    [Fact]
    public void The_version_names_the_extension()
    {
        Assert.Equal("saef_aar 1.0.0", new Commands(folder).Run("version", []));
    }

    [Theory]
    [InlineData("\"plain\"", "plain")]
    [InlineData("\"{\"\"k\"\":\"\"pos\"\"}\"", "{\"k\":\"pos\"}")]
    [InlineData("42", "42")]
    [InlineData("\"\"", "")]
    public void Arguments_are_unquoted_as_SQF_prints_them(string argument, string expected)
    {
        Assert.Equal(expected, ArmaArgument.Unquote(argument));
    }

    [Fact]
    public void Session_names_lose_characters_Windows_refuses()
    {
        Assert.Equal("a_b_c", Session.SafeName("a:b/c"));
    }
}
