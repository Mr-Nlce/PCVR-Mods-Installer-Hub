using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.IO.Compression;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Microsoft.Win32.SafeHandles;

public static class HubUpdateFiles
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern SafeFileHandle CreateFile(string path, uint access, uint share,
        IntPtr security, uint creation, uint flags, IntPtr template);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern uint GetFinalPathNameByHandle(SafeFileHandle file, StringBuilder path,
        uint length, uint flags);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool MoveFileEx(string source, string target, uint flags);

    public static string ResolveDirectory(string directory)
    {
        const uint shareAll = 7;
        const uint openExisting = 3;
        const uint openDirectory = 0x02000000;
        using (var file = CreateFile(ExtendedPath(Path.GetFullPath(directory)), 0, shareAll, IntPtr.Zero, openExisting, openDirectory, IntPtr.Zero))
        {
            if (file.IsInvalid) throw new Win32Exception(Marshal.GetLastWin32Error());
            var path = new StringBuilder(512);
            var size = GetFinalPathNameByHandle(file, path, (uint)path.Capacity, 0);
            if (size >= path.Capacity)
            {
                path.Capacity = checked((int)size + 1);
                size = GetFinalPathNameByHandle(file, path, (uint)path.Capacity, 0);
            }
            if (size == 0 || size >= path.Capacity) throw new Win32Exception(Marshal.GetLastWin32Error());
            var result = path.ToString();
            if (result.StartsWith(@"\\?\UNC\", StringComparison.OrdinalIgnoreCase))
                return @"\\" + result.Substring(8);
            if (result.StartsWith(@"\\?\", StringComparison.Ordinal))
                return result.Substring(4);
            return result;
        }
    }

    private static string ExtendedPath(string path)
    {
        if (path.StartsWith(@"\\?\", StringComparison.Ordinal)) return path;
        return path.StartsWith(@"\\", StringComparison.Ordinal) ? @"\\?\UNC\" + path.Substring(2) : @"\\?\" + path;
    }

    public static void Extract(string archive, string destination)
    {
        var root = ExtendedPath(Path.GetFullPath(destination));
        Directory.CreateDirectory(root);
        using (var content = File.OpenRead(ExtendedPath(Path.GetFullPath(archive))))
        using (var zip = new ZipArchive(content, ZipArchiveMode.Read))
        {
            foreach (var entry in zip.Entries)
            {
                var name = entry.FullName.Replace('/', '\\');
                var directory = name.EndsWith(@"\", StringComparison.Ordinal);
                var parts = name.TrimEnd('\\').Split('\\');
                foreach (var part in parts)
                {
                    if (part.Length == 0 || part == "." || part == ".." || part.Contains(":"))
                        throw new InvalidDataException("The update ZIP contains an invalid path: " + entry.FullName);
                }
                var target = Path.Combine(root, String.Join(@"\", parts));
                if (directory)
                {
                    Directory.CreateDirectory(target);
                    continue;
                }
                Directory.CreateDirectory(Path.GetDirectoryName(target));
                using (var input = entry.Open())
                using (var output = new FileStream(target, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    input.CopyTo(output);
            }
        }
    }

    private static readonly StringComparer Names = StringComparer.OrdinalIgnoreCase;
    private static readonly HashSet<string> PreservedDirectories = new HashSet<string>(Names)
    {
        "UserData", "Logs", "cache", "CustomGames", "Saves", "SaveGames"
    };
    private static readonly HashSet<string> PreservedFiles = new HashSet<string>(Names)
    {
        "version.txt", ".shortcut_created", ".update_available", ".hub-settings.json",
        "HubStateBackup.json", "HubStateFallback.json", "RustWindow.json", ".vrv_source"
    };

    private sealed class Replacement
    {
        public string Source;
        public string Target;
    }

    public static void Apply(string source, string destination, string version)
    {
        Apply(source, destination, version, false);
    }

    public static void Apply(string source, string destination, string version, bool copyFromStage)
    {
        source = Path.GetFullPath(source);
        destination = Path.GetFullPath(destination);
        var moveFromStage = !copyFromStage && Names.Equals(Path.GetPathRoot(source), Path.GetPathRoot(destination));
        source = ExtendedPath(source);
        destination = ExtendedPath(destination);
        var plan = new List<Replacement>();
        PlanDirectory(source, destination, plan);
        var versionPath = Path.Combine(destination, "Core", "version.txt");
        var versionSource = Path.Combine(source, "Core", "version.txt");
        ClearReadOnly(versionSource);
        File.WriteAllText(versionSource, version, new UTF8Encoding(false));
        CheckTarget(versionPath);
        plan.Add(new Replacement { Source = versionSource, Target = versionPath });

        // Cross-volume moves and the classic copier prepare one incoming file on
        // the destination volume. No old program files are moved out of place.
        var staging = moveFromStage ? null : Path.Combine(destination, ".pcvr-update-" + Guid.NewGuid().ToString("N"));
        var incoming = staging == null ? null : Path.Combine(staging, "incoming");
        string activeTarget = versionPath;
        try
        {
            if (staging != null) Directory.CreateDirectory(staging);
            Directory.CreateDirectory(Path.Combine(destination, "Core", "UserData"));
            foreach (var entry in plan)
            {
                activeTarget = entry.Target;
                Directory.CreateDirectory(Path.GetDirectoryName(entry.Target));
                if (incoming != null) RetrySharing(() => File.Copy(entry.Source, incoming, true));
                ClearReadOnly(entry.Target);
                RetrySharing(() => ReplaceFile(incoming ?? entry.Source, entry.Target), true);
            }
        }
        catch (Exception error)
        {
            throw new IOException("Could not replace " + Path.GetFileName(activeTarget) + ".", error);
        }
        finally
        {
            if (staging != null)
            {
                try
                {
                    ClearReadOnly(incoming);
                    if (File.Exists(incoming)) File.Delete(incoming);
                    Directory.Delete(staging);
                }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }
    }

    private static void PlanDirectory(string source, string destination, List<Replacement> plan)
    {
        var attributes = Attributes(destination);
        // Cloud placeholders and intentional directory redirects are valid
        // Windows destinations; only a file in place of a folder is invalid.
        if (attributes.HasValue && (attributes.Value & FileAttributes.Directory) == 0)
            throw new IOException("The update cannot write to this folder: " + destination);
        foreach (var file in Directory.EnumerateFiles(source))
        {
            var name = Path.GetFileName(file);
            if (PreservedFiles.Contains(name) || name.StartsWith(".installed_", StringComparison.OrdinalIgnoreCase) ||
                name.StartsWith(".launch_exe", StringComparison.OrdinalIgnoreCase)) continue;
            var target = Path.Combine(destination, name);
            CheckTarget(target);
            plan.Add(new Replacement { Source = file, Target = target });
        }
        foreach (var directory in Directory.EnumerateDirectories(source))
        {
            var name = Path.GetFileName(directory);
            if (!PreservedDirectories.Contains(name))
                PlanDirectory(directory, Path.Combine(destination, name), plan);
        }
    }

    private static void CheckTarget(string target)
    {
        var attributes = Attributes(target);
        if (attributes.HasValue &&
            (attributes.Value & FileAttributes.Directory) != 0)
            throw new IOException("The update cannot replace this program file: " + target);
    }

    private static void ReplaceFile(string source, string target)
    {
        const uint replaceExisting = 1;
        if (MoveFileEx(source, target, replaceExisting)) return;
        var code = Marshal.GetLastWin32Error();
        throw new IOException(new Win32Exception(code).Message, unchecked((int)(0x80070000u | (uint)code)));
    }

    private static readonly int[] SharingRetryDelay = { 75, 150, 300, 600, 1000 };

    private static void RetrySharing(Action operation, bool retryAccessDenied = false)
    {
        for (var attempt = 0; ; attempt++)
        {
            try { operation(); return; }
            catch (IOException error)
            {
                var code = unchecked((uint)error.HResult);
                // MoveFileEx can report access denied for a destination with
                // an exclusive handle, even when the caller owns the files.
                var canRetry = code == 0x80070020 || code == 0x80070021
                    || (retryAccessDenied && code == 0x80070005);
                if (!canRetry || attempt == SharingRetryDelay.Length)
                    throw;
                Thread.Sleep(SharingRetryDelay[attempt]);
            }
        }
    }

    private static void ClearReadOnly(string path)
    {
        var attributes = Attributes(path);
        if (attributes.HasValue && (attributes.Value & FileAttributes.ReadOnly) != 0)
            RetrySharing(() => File.SetAttributes(path, attributes.Value & ~FileAttributes.ReadOnly));
    }

    private static FileAttributes? Attributes(string path)
    {
        try { return File.GetAttributes(path); }
        catch (FileNotFoundException) { return null; }
        catch (DirectoryNotFoundException) { return null; }
    }

}
