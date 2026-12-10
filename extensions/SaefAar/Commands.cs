namespace SaefAar;

/// <summary>
/// The extension's commands, as SQF calls them (see saef_aar\Functions\fn_Sink.sqf):
/// <list type="bullet">
/// <item><c>version</c>: the extension and its version.</item>
/// <item><c>open [session]</c>: starts &lt;session&gt;.aar.jsonl in the output folder; answers <c>OK|&lt;folder&gt;</c>.</item>
/// <item><c>write [line, ...]</c>: appends each line to the replay.</item>
/// <item><c>attendance [json]</c>: writes &lt;session&gt;.attendance.json, replacing the last one.</item>
/// <item><c>close</c>: closes the replay and gzips it; answers <c>OK|&lt;file&gt;</c>.</item>
/// </list>
/// Anything that goes wrong answers <c>ERROR|&lt;reason&gt;</c>, which the recorder logs before falling back to the RPT.
/// </summary>
internal sealed class Commands(string folder)
{
    private readonly Lock gate = new();
    private Session? session;

    public string Version => $"saef_aar {typeof(Commands).Assembly.GetName().Version?.ToString(3)}";

    public string Run(string function, IReadOnlyList<string> args)
    {
        lock (gate)
        {
            try
            {
                return function switch
                {
                    "version" => Version,
                    "open" => Open(args),
                    "write" => Write(args),
                    "attendance" => Attendance(args),
                    "close" => Close(),
                    _ => $"ERROR|unknown command '{function}'",
                };
            }
            catch (Exception e)
            {
                return $"ERROR|{e.GetType().Name}: {e.Message}";
            }
        }
    }

    private string Open(IReadOnlyList<string> args)
    {
        if (args.Count < 1 || args[0].Length == 0)
        {
            return "ERROR|open needs a session name";
        }

        session?.Close();
        session = Session.Open(folder, args[0]);
        return $"OK|{session.ReplayPath}";
    }

    private string Write(IReadOnlyList<string> args)
    {
        if (session is null)
        {
            return "ERROR|no session open";
        }

        foreach (var line in args)
        {
            session.Write(line);
        }

        return "OK";
    }

    private string Attendance(IReadOnlyList<string> args)
    {
        if (session is null)
        {
            return "ERROR|no session open";
        }

        session.WriteAttendance(args.Count > 0 ? args[0] : "{}");
        return "OK";
    }

    private string Close()
    {
        if (session is null)
        {
            return "ERROR|no session open";
        }

        var packed = session.Close();
        session = null;
        return $"OK|{packed}";
    }
}
