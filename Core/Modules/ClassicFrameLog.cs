using System;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;

namespace PcvrHub
{
    public sealed class ClassicFrameLog : IDisposable
    {
        private const int MaxBytes = 1024 * 1024;
        private const int Retention = 10;
        private static readonly Encoding Utf8 = new UTF8Encoding(false);
        private static readonly byte[] Header = Utf8.GetBytes(
            "utc_unix_ms\tprocess\ttrace_id\tarea\tevent\telapsed_ms\n");
        private readonly BlockingCollection<string> queue = new BlockingCollection<string>(1024);
        private readonly Thread writer;
        private readonly string id;
        private int sequence;
        private double? previousFrame;

        public ClassicFrameLog(string directory)
        {
            Directory.CreateDirectory(directory);
            id = string.Format(CultureInfo.InvariantCulture, "{0}-{1}", Now(), Process.GetCurrentProcess().Id);
            Path = System.IO.Path.Combine(directory, "classic-frames-" + id + ".tsv");
            var stream = new FileStream(Path, FileMode.Create, FileAccess.Write, FileShare.Read | FileShare.Delete);
            writer = new Thread(() => WriteLog(stream)) { IsBackground = true, Name = "PCVR Hub frame log" };
            writer.Start();
        }

        public string Path { get; private set; }

        private static long Now()
        {
            return DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        }

        public void SetRecording(bool enabled)
        {
            previousFrame = null;
            Write("frame_diagnostics", enabled ? "enabled" : "disabled", 0);
        }

        public void RecordFrame(string view, double frameTimeMs, long wheelTicks)
        {
            long timestamp = Stopwatch.GetTimestamp();
            if (previousFrame == frameTimeMs) return;
            if (previousFrame.HasValue)
            {
                string frame = string.Format(CultureInfo.InvariantCulture, "{0}/{1}/visible", ++sequence, view);
                Write("ui_profile_frame_interval", frame, frameTimeMs - previousFrame.Value);
            }
            previousFrame = frameTimeMs;
            if (wheelTicks > 0)
            {
                Write("scroll_or_zoom", "paint", (timestamp - wheelTicks) * 1000.0 / Stopwatch.Frequency);
            }
        }

        private void Write(string area, string activity, double elapsed)
        {
            if (queue.IsAddingCompleted) return;
            queue.TryAdd(string.Format(CultureInfo.InvariantCulture,
                "{0}\tclassic\t{1}\t{2}\t{3}\t{4:0.000}\n", Now(), id, area, activity, elapsed));
        }

        private void WriteLog(FileStream stream)
        {
            try
            {
                using (stream)
                {
                    stream.Write(Header, 0, Header.Length);
                    Trim(Path);
                    int length = Header.Length;
                    foreach (string row in queue.GetConsumingEnumerable())
                    {
                        length = Append(stream, row, length);
                        string next;
                        for (int i = 0; i < 255 && queue.TryTake(out next); i++)
                        {
                            length = Append(stream, next, length);
                        }
                        stream.Flush();
                    }
                }
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }

        private static int Append(FileStream stream, string row, int length)
        {
            byte[] bytes = Utf8.GetBytes(row);
            if (bytes.Length > MaxBytes - Header.Length) return length;
            if (length + bytes.Length > MaxBytes)
            {
                stream.SetLength(0);
                stream.Position = 0;
                stream.Write(Header, 0, Header.Length);
                length = Header.Length;
            }
            stream.Write(bytes, 0, bytes.Length);
            return length + bytes.Length;
        }

        private static void Trim(string path)
        {
            var files = Directory.EnumerateFiles(System.IO.Path.GetDirectoryName(path), "classic-frames-*.tsv")
                .OrderByDescending(file => file, StringComparer.Ordinal).Skip(Retention);
            foreach (string old in files)
            {
                try { File.Delete(old); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }

        public void Dispose()
        {
            queue.CompleteAdding();
            writer.Join(750);
        }
    }
}
