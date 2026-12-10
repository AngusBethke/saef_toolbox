namespace SaefAar;

/// <summary>callExtension passes each argument as SQF prints it: a string arrives quoted, with its quotes doubled.</summary>
internal static class ArmaArgument
{
    public static string Unquote(string argument)
    {
        if (argument.Length >= 2 && argument[0] == '"' && argument[^1] == '"')
        {
            return argument[1..^1].Replace("\"\"", "\"", StringComparison.Ordinal);
        }

        return argument;
    }
}
