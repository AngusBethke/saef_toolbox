using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Text;

namespace SaefAar;

/// <summary>
/// The functions Arma calls (the callExtension interface). Every call comes from the server's game thread; the answer is
/// written to Arma's output buffer as UTF-8 with a terminating zero, cut to fit.
/// </summary>
public static unsafe class Exports
{
    private static readonly Commands Commands = new(Session.DefaultFolder());

    /// <summary>Logged by Arma when it loads the extension.</summary>
    [UnmanagedCallersOnly(EntryPoint = "RVExtensionVersion", CallConvs = [typeof(CallConvCdecl)])]
    public static void RVExtensionVersion(byte* output, uint outputSize)
    {
        Write(output, outputSize, Commands.Version);
    }

    /// <summary><c>"saef_aar" callExtension "version"</c>: a call without arguments.</summary>
    [UnmanagedCallersOnly(EntryPoint = "RVExtension", CallConvs = [typeof(CallConvCdecl)])]
    public static void RVExtension(byte* output, uint outputSize, byte* function)
    {
        Write(output, outputSize, Commands.Run(Read(function), []));
    }

    /// <summary><c>"saef_aar" callExtension ["write", [_line]]</c>: a call with arguments.</summary>
    [UnmanagedCallersOnly(EntryPoint = "RVExtensionArgs", CallConvs = [typeof(CallConvCdecl)])]
    public static int RVExtensionArgs(byte* output, uint outputSize, byte* function, byte** argv, uint argc)
    {
        var args = new string[argc];
        for (var i = 0; i < argc; i++)
        {
            args[i] = ArmaArgument.Unquote(Read(argv[i]));
        }

        var result = Commands.Run(Read(function), args);
        Write(output, outputSize, result);
        return result.StartsWith("OK", StringComparison.Ordinal) ? 0 : 1;
    }

    private static string Read(byte* text) => Marshal.PtrToStringUTF8((nint)text) ?? "";

    private static void Write(byte* output, uint outputSize, string text)
    {
        if (outputSize == 0)
        {
            return;
        }

        var bytes = Encoding.UTF8.GetBytes(text);
        var length = (int)Math.Min(bytes.Length, outputSize - 1);
        Marshal.Copy(bytes, 0, (nint)output, length);
        output[length] = 0;
    }
}
