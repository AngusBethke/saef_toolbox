using System.IO.Compression;
using System.Text;

namespace SaefAar;

/// <summary>
/// One recorded mission: &lt;session&gt;.aar.jsonl, one record per line, flushed after every write so a crash keeps
/// everything up to it; closing gzips it to &lt;session&gt;.aar.jsonl.gz. The attendance sits beside it as
/// &lt;session&gt;.attendance.json.
/// </summary>
internal sealed class Session
{
    private static readonly UTF8Encoding Utf8 = new(encoderShouldEmitUTF8Identifier: false);

    private readonly StreamWriter writer;

    private Session(string folder, string name)
    {
        ReplayPath = Path.Combine(folder, $"{name}.aar.jsonl");
        AttendancePath = Path.Combine(folder, $"{name}.attendance.json");
        writer = new StreamWriter(new FileStream(ReplayPath, FileMode.Append, FileAccess.Write, FileShare.Read), Utf8) { NewLine = "\n" };
    }

    public string ReplayPath { get; }

    public string AttendancePath { get; }

    /// <summary>
    /// aar\ in the server's folder (Arma's working directory), or the folder named by the SAEF_AAR_FOLDER environment
    /// variable.
    /// </summary>
    public static string DefaultFolder() =>
        Environment.GetEnvironmentVariable("SAEF_AAR_FOLDER") is { Length: > 0 } folder
            ? folder
            : Path.Combine(Environment.CurrentDirectory, "aar");

    public static Session Open(string folder, string name)
    {
        Directory.CreateDirectory(folder);
        return new Session(folder, SafeName(name));
    }

    public void Write(string line)
    {
        writer.Write(line);
        writer.Write('\n');
        writer.Flush();
    }

    /// <summary>Written to a temporary file and moved over the last one, so a crash mid-write never leaves half a file.</summary>
    public void WriteAttendance(string json)
    {
        var temporary = AttendancePath + ".tmp";
        File.WriteAllText(temporary, json, Utf8);
        File.Move(temporary, AttendancePath, overwrite: true);
    }

    /// <summary>Closes the replay and gzips it; the plain file is removed once the gzip is complete. Returns the gzip.</summary>
    public string Close()
    {
        writer.Dispose();
        var packed = ReplayPath + ".gz";
        using (var source = File.OpenRead(ReplayPath))
        using (var target = new GZipStream(File.Create(packed), CompressionLevel.Optimal))
        {
            source.CopyTo(target);
        }

        File.Delete(ReplayPath);
        return packed;
    }

    /// <summary>The session name as a file name: anything Windows won't take in a file name becomes '_'.</summary>
    internal static string SafeName(string name)
    {
        var invalid = Path.GetInvalidFileNameChars().Concat(['<', '>', ':', '"', '/', '\\', '|', '?', '*']).ToHashSet();
        return new string(name.Select(c => invalid.Contains(c) || char.IsControl(c) ? '_' : c).ToArray());
    }
}
