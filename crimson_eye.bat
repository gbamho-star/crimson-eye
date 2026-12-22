@echo off
rem  Crimson Eye - double-click to run. Q or Esc closes it. Nothing gets installed.
if not "%~1"=="run" (
  start "" /belownormal conhost.exe cmd.exe /c call "%~f0" run
  exit /b
)
title Eye - Crimson
echo Waking up...
set "EYE_FILE=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $s=[IO.File]::ReadAllText($env:EYE_FILE); Add-Type -IgnoreWarnings -TypeDefinition $s.Substring($s.LastIndexOf('//EYE'+'CODE')); [Eye]::Run()"
if errorlevel 1 pause
exit /b
//EYECODE
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;

public static class Eye
{
    // Palette slots: 0 black, 1-7 dark to bright red, 8-14 dark to bright bone white. Values are 0xBBGGRR.
    static readonly uint[] Palette = {
        0x040205, 0x08041E, 0x0C0736, 0x120A5E, 0x181092, 0x2016C4, 0x302AEC, 0x5450FF,
        0x24222A, 0x46444C, 0x706E78, 0x9C9AA4, 0xC4C4CC, 0xE0E2E8, 0xFAFCFF, 0xA0A0E8 };

    static readonly string[] Glyphs = {
        ".'`,", ":;-~", "=+!*i", "zxsaovc", "XS8Zw%", "@&#MW8B$" };
    static readonly double[] Levels = { 0.13, 0.26, 0.42, 0.60, 0.78 };

    // Eyelid outline, evenly spaced from the inner corner to the outer corner (y grows downward).
    const double EyeLeft = -1.06, EyeRight = 1.16;
    static readonly double[] Upper = { -0.12, -0.50, -0.62, -0.63, -0.56, -0.43, -0.26, -0.07, 0.13, 0.31, 0.44 };
    static readonly double[] Lower = { -0.12, 0.24, 0.46, 0.62, 0.72, 0.77, 0.77, 0.73, 0.66, 0.56, 0.44 };

    static uint Hash(int x, int y)
    {
        unchecked
        {
            uint h = (uint)x * 374761393u + (uint)y * 668265263u;
            h = (h ^ (h >> 13)) * 1274126177u;
            return h ^ (h >> 16);
        }
    }

    static double Rnd(int x, int y) { return (Hash(x, y) & 0xFFFFFF) / 16777216.0; }

    static double Noise(double x, double y)
    {
        int xi = (int)Math.Floor(x), yi = (int)Math.Floor(y);
        double fx = x - xi, fy = y - yi;
        fx = fx * fx * (3 - 2 * fx);
        fy = fy * fy * (3 - 2 * fy);
        double a = Rnd(xi, yi), b = Rnd(xi + 1, yi), c = Rnd(xi, yi + 1), d = Rnd(xi + 1, yi + 1);
        return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy;
    }

    static double Fbm(double x, double y)
    {
        return Noise(x, y) * 0.55 + Noise(x * 2.1 + 17, y * 2.1 + 5) * 0.3 + Noise(x * 4.3 + 41, y * 4.3 + 23) * 0.15;
    }

    static double Clamp(double v, double lo, double hi) { return v < lo ? lo : v > hi ? hi : v; }

    static double Smooth(double lo, double hi, double v)
    {
        double t = Clamp((v - lo) / (hi - lo), 0, 1);
        return t * t * (3 - 2 * t);
    }

    static double Curve(double[] p, double t)
    {
        double f = Clamp(t, 0, 1) * (p.Length - 1);
        int i = Math.Min((int)f, p.Length - 2);
        f -= i;
        double a = p[Math.Max(i - 1, 0)], b = p[i], c = p[i + 1], d = p[Math.Min(i + 2, p.Length - 1)];
        return b + 0.5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)));
    }

    static double Blob(double x, double y, double cx, double cy, double rx, double ry, double slope)
    {
        double dx = (x - cx) / rx, dy = (y - cy - (x - cx) * slope) / ry;
        return 1 - Math.Sqrt(dx * dx + dy * dy);
    }

    static double Skin(double x, double y, double lidGap, out double red)
    {
        double clump = Math.Max(Blob(x, y, -1.36, -0.70, 0.27, 0.24, 0.1),
                       Math.Max(Blob(x, y, -0.92, 0.80, 0.52, 0.20, 0.18), Blob(x, y, 1.26, 0.02, 0.30, 0.10, 0.85)));
        if (clump > -0.45 && lidGap > 0.05)
        {
            double n = Noise(x * 15 + 90, y * 26) * 0.6 + Noise(x * 34, y * 44 + 60) * 0.4;
            if (n + clump * 0.55 > 0.67) { red = 0; return 0.72 + 0.28 * n; }
        }
        red = 1;
        double streak = Fbm(x * 1.7 + 3, y * 8 + x * 1.2);
        double v = Smooth(0.36, 0.85, streak) * 0.42 * Smooth(0.03, 0.42, lidGap);
        double crease = Math.Abs(lidGap - 0.15);
        if (y < 0.3 && crease < 0.03) v = Math.Max(v, 0.2 * Noise(x * 9, 3));
        return v;
    }

    static double Shade(double x, double y, double gx, double gy, double blink, double pupil, out double red)
    {
        double t = (x - EyeLeft) / (EyeRight - EyeLeft);
        double up = Curve(Upper, t), low = Curve(Lower, t);
        up += (low - up) * blink;

        double outside = t < 0 ? (EyeLeft - x) : t > 1 ? (x - EyeRight) : 0;
        double gap = Math.Max(Math.Max(up - y, y - low), outside);
        if (gap > 0)
        {
            if (outside > 0) gap = Math.Sqrt(outside * outside + (y - low) * (y - low));
            return Skin(x, y, gap, out red);
        }

        double lid = Smooth(0.0, 0.16, y - up) * (0.45 + 0.55 * Smooth(0.0, 0.07, low - y));
        const double IrisR = 0.72, RingR = 0.80;
        double ix = 0.0 + gx * 0.46, iy = -0.10 + gy * 0.30;
        double squeezeX = 1 - 0.14 * Math.Abs(gx), squeezeY = 1 - 0.08 * Math.Abs(gy);
        double dx = (x - ix) / squeezeX, dy = (y - iy) / squeezeY;
        double r = Math.Sqrt(dx * dx + dy * dy);

        if (r < pupil)
        {
            red = 0;
            double g1 = Math.Sqrt((dx + 0.15) * (dx + 0.15) + (dy - 0.02) * (dy - 0.02));
            double g2 = Math.Sqrt((dx - 0.10) * (dx - 0.10) + (dy - 0.19) * (dy - 0.19));
            return Math.Max(0.75 * Smooth(0.055, 0.0, g1), 0.45 * Smooth(0.045, 0.0, g2)) * lid;
        }
        if (r < IrisR)
        {
            double q = (r - pupil) / (IrisR - pupil);
            double ca = dx / r, sa = dy / r;
            double turn = (Math.Atan2(dy, dx) / (2 * Math.PI) + 0.5) * 24 + (Noise(ca * 7 + 9, sa * 7 + r * 8) - 0.5) * 0.7;
            int spike = ((int)Math.Floor(turn) + 24) % 24;
            double reach = 0.30 + 0.75 * Rnd(spike, 77);
            double offCentre = Math.Abs(turn - Math.Floor(turn) - 0.5) * 2;
            red = q < 0.05 || offCentre < 0.95 * (1 - q / reach) ? 1 : 0;
            double fibre = Noise(ca * 26 + 70, sa * 26 + r * 3);
            double v = 0.66 + 0.36 * fibre;
            if (red > 0) v = 0.62 + 0.38 * fibre;
            return v * lid * Smooth(0, 0.05, IrisR - r + 0.03);
        }
        if (r < RingR) { red = 0; return 0; }

        double corner = Smooth(0.45, 1.08, Math.Abs(x - 0.05));
        double vein = Fbm(x * 5 + 11, y * 8 + 7);
        red = vein + corner * 0.30 > 0.67 ? 1 : 0;
        double ball = 1 - 0.55 * corner;
        return (0.74 + 0.30 * Noise(x * 20, y * 20)) * ball * lid * Smooth(0, 0.05, r - RingR + 0.02);
    }

    // cellAspect is character width divided by height. Each cell is packed as char | colour << 16.
    public static void Render(uint[] buf, int cols, int rows, double cellAspect, double time,
                              double gx, double gy, double blink, double pupil)
    {
        double scale = Math.Max(2.0 / rows, 3.1 / (cols * cellAspect));
        for (int row = 0; row < rows; row++)
        {
            double y = (row + 0.5 - rows / 2.0) * scale;
            for (int col = 0; col < cols; col++)
            {
                double x = (col + 0.5 - cols / 2.0) * scale * cellAspect;
                double red;
                double v = Shade(x, y, gx, gy, blink, pupil, out red);
                int tick = (int)(time * 1.6 + Rnd(col, row + 5000) * 40);
                v *= 0.90 + 0.14 * Rnd(col / 6, row);
                int cell = row * cols + col;
                if (v < 0.05) { buf[cell] = ' '; continue; }

                int level = 0;
                while (level < Levels.Length && v > Levels[level]) level++;
                string set = Glyphs[level];
                char ch = set[(int)(Hash(col + tick * 977, row + 311) % (uint)set.Length)];
                int shade = (int)Clamp(v * 7, 0, 6);
                buf[cell] = ch | (uint)((red > 0 ? 1 : 8) + shade) << 16;
            }
        }
    }

    // Tears rows sideways with a red ghost, scrambles blocks and adds a few solid bars. Each step is one pattern.
    public static void Glitch(uint[] buf, int cols, int rows, double strength, int step)
    {
        uint[] line = new uint[cols];
        int slice = 0, left = 0, shift = 0, ghost = 0;
        for (int row = 0; row < rows; row++)
        {
            if (left-- <= 0)
            {
                slice++;
                left = (int)(Rnd(step, slice * 7) * rows * 0.11);
                bool torn = Rnd(step, slice * 7 + 1) < 0.25 + 0.55 * strength;
                shift = torn ? (int)((Rnd(step, slice * 7 + 2) - 0.5) * cols * 0.34 * strength) : 0;
                ghost = torn ? (shift < 0 ? 1 : -1) * (int)(2 + cols * 0.03 * strength) : 0;
            }
            if (ghost == 0) continue;
            Array.Copy(buf, row * cols, line, 0, cols);
            for (int col = 0; col < cols; col++)
            {
                uint main = line[((col - shift) % cols + cols) % cols];
                uint echo = line[((col - shift - ghost) % cols + cols) % cols];
                bool faint = (main >> 16) < 3;
                buf[row * cols + col] = faint && (echo >> 16) > 8 ? (echo & 0xFFFF) | 5u << 16 : main;
            }
        }

        int blocks = (int)(2 + 7 * strength);
        for (int b = 0; b < blocks; b++)
        {
            int w = (int)(cols * (0.04 + 0.16 * Rnd(step, 500 + b))), h = 1 + (int)(rows * 0.07 * Rnd(step, 600 + b));
            int x0 = (int)(Rnd(step, 700 + b) * (cols - w)), y0 = (int)(Rnd(step, 800 + b) * (rows - h));
            bool bar = b % 3 == 0;
            if (bar) h = 1;
            for (int row = y0; row < y0 + h; row++)
                for (int col = x0; col < x0 + w; col++)
                {
                    uint noise = Hash(col + step * 53, row + 900);
                    string set = Glyphs[noise % 6];
                    uint ink = bar ? 0x40u : (noise >> 8) % 3 == 0 ? 12u : 5u;
                    if (bar || (noise >> 12) % 4 != 0) buf[row * cols + col] = set[(int)((noise >> 16) % (uint)set.Length)] | ink << 16;
                }
        }
    }

    [StructLayout(LayoutKind.Sequential)] struct COORD { public short X, Y; public COORD(int x, int y) { X = (short)x; Y = (short)y; } }
    [StructLayout(LayoutKind.Sequential)] struct SMALL_RECT { public short Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct CURSOR_INFO { public int Size; public int Visible; }

    [StructLayout(LayoutKind.Sequential)]
    struct BUFFER_INFO
    {
        public int cbSize;
        public COORD Size, Cursor;
        public short Attributes;
        public SMALL_RECT Window;
        public COORD MaxWindow;
        public short PopupAttributes;
        public int FullscreenSupported;
        [MarshalAs(UnmanagedType.ByValArray, SizeConst = 16)] public uint[] Colors;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct FONT_INFO
    {
        public int cbSize;
        public int Index;
        public COORD Size;
        public int Family, Weight;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Face;
    }

    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint mode);
    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint mode);
    [DllImport("kernel32.dll")] static extern bool GetConsoleScreenBufferInfoEx(IntPtr h, ref BUFFER_INFO i);
    [DllImport("kernel32.dll")] static extern bool SetConsoleScreenBufferInfoEx(IntPtr h, ref BUFFER_INFO i);
    [DllImport("kernel32.dll")] static extern bool SetConsoleScreenBufferSize(IntPtr h, COORD size);
    [DllImport("kernel32.dll")] static extern bool SetConsoleWindowInfo(IntPtr h, bool absolute, ref SMALL_RECT r);
    [DllImport("kernel32.dll")] static extern COORD GetLargestConsoleWindowSize(IntPtr h);
    [DllImport("kernel32.dll")] static extern bool SetConsoleCursorInfo(IntPtr h, ref CURSOR_INFO i);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool SetCurrentConsoleFontEx(IntPtr h, bool max, ref FONT_INFO f);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool GetCurrentConsoleFontEx(IntPtr h, bool max, ref FONT_INFO f);
    [DllImport("kernel32.dll", EntryPoint = "WriteConsoleOutputW")]
    static extern bool WriteConsoleOutput(IntPtr h, uint[] cells, COORD size, COORD origin, ref SMALL_RECT region);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);

    // Consoles are slow at coloured text, so only the box around the cells that changed gets sent.
    static void Draw(IntPtr h, uint[] buf, uint[] shown, int cols, int rows)
    {
        int left = cols, top = rows, right = -1, bottom = -1;
        for (int i = 0; i < buf.Length; i++)
        {
            if (buf[i] == shown[i]) continue;
            shown[i] = buf[i];
            int col = i % cols, row = i / cols;
            if (col < left) left = col;
            if (col > right) right = col;
            if (row < top) top = row;
            bottom = row;
        }
        if (right < 0) return;
        SMALL_RECT region = new SMALL_RECT();
        region.Left = (short)left;
        region.Top = (short)top;
        region.Right = (short)right;
        region.Bottom = (short)bottom;
        WriteConsoleOutput(h, buf, new COORD(cols, rows), new COORD(left, top), ref region);
    }

    static BUFFER_INFO Info(IntPtr h)
    {
        BUFFER_INFO i = new BUFFER_INFO();
        i.cbSize = Marshal.SizeOf(typeof(BUFFER_INFO));
        GetConsoleScreenBufferInfoEx(h, ref i);
        return i;
    }

    static void HideCursor(IntPtr h)
    {
        CURSOR_INFO c = new CURSOR_INFO();
        c.Size = 1;
        SetConsoleCursorInfo(h, ref c);
    }

    static double CellAspect(IntPtr h)
    {
        FONT_INFO f = new FONT_INFO();
        f.cbSize = Marshal.SizeOf(typeof(FONT_INFO));
        GetCurrentConsoleFontEx(h, false, ref f);
        return f.Size.X > 0 && f.Size.Y > 0 ? (double)f.Size.X / f.Size.Y : 0.5;
    }

    static void Setup(IntPtr h)
    {
        // Quick Edit would freeze the animation whenever someone clicks the window.
        IntPtr input = GetStdHandle(-10);
        uint mode;
        if (GetConsoleMode(input, out mode)) SetConsoleMode(input, (mode & ~0x40u) | 0x80u);

        FONT_INFO f = new FONT_INFO();
        f.cbSize = Marshal.SizeOf(typeof(FONT_INFO));
        f.Size = new COORD(0, (int)Clamp(GetSystemMetrics(1) * 0.62 / 52, 8, 32));
        f.Family = 54;
        f.Weight = 700;
        f.Face = "Consolas";
        SetCurrentConsoleFontEx(h, false, ref f);

        BUFFER_INFO i = Info(h);
        i.Colors = Palette;
        i.Attributes = 7;
        i.Window.Right++;
        i.Window.Bottom++;
        SetConsoleScreenBufferInfoEx(h, ref i);

        COORD most = GetLargestConsoleWindowSize(h);
        int rows = Math.Min(52, most.Y - 2);
        int cols = Math.Min((int)(rows * 1.62 / CellAspect(h)), most.X - 2);
        SMALL_RECT tiny = new SMALL_RECT();
        SetConsoleWindowInfo(h, true, ref tiny);
        SetConsoleScreenBufferSize(h, new COORD(cols, rows));
        SMALL_RECT full = new SMALL_RECT();
        full.Right = (short)(cols - 1);
        full.Bottom = (short)(rows - 1);
        SetConsoleWindowInfo(h, true, ref full);
        HideCursor(h);
    }

    public static void Run()
    {
        IntPtr h = GetStdHandle(-11), window = GetConsoleWindow();
        Setup(h);

        Random rnd = new Random();
        Stopwatch clock = Stopwatch.StartNew();
        double gx = 0, gy = 0, last = 0, blinkAt = 2.5, glitchAt = 20, aspect = CellAspect(h);
        uint[] buf = new uint[0], shown = buf;
        int oldCols = 0, oldRows = 0;
        double drawnShimmer = -1;
        bool wasBusy = false;

        while (true)
        {
            while (Console.KeyAvailable)
            {
                ConsoleKey k = Console.ReadKey(true).Key;
                if (k == ConsoleKey.Q || k == ConsoleKey.Escape) return;
            }

            Thread.Sleep(50);
            if (IsIconic(window)) continue;
            double now = clock.Elapsed.TotalSeconds, dt = Math.Min(now - last, 0.1);
            last = now;

            BUFFER_INFO info = Info(h);
            int cols = info.Window.Right - info.Window.Left + 1, rows = info.Window.Bottom - info.Window.Top + 1;
            if (cols != oldCols || rows != oldRows)
            {
                SetConsoleScreenBufferSize(h, new COORD(cols, rows));
                HideCursor(h);
                aspect = CellAspect(h);
                buf = new uint[cols * rows];
                shown = new uint[cols * rows];
                drawnShimmer = -1;
                oldCols = cols;
                oldRows = rows;
            }

            bool busy = false;
            POINT p;
            RECT r;
            if (GetCursorPos(out p) && GetWindowRect(window, out r) && r.Bottom > r.Top)
            {
                double half = (r.Bottom - r.Top) / 2.0;
                double tx = (p.X - (r.Left + r.Right) / 2.0) / (half * 1.1);
                double ty = (p.Y - (r.Top + r.Bottom) / 2.0) / (half * 0.9);
                double len = Math.Sqrt(tx * tx + ty * ty);
                if (len > 1) { tx /= len; ty /= len; }
                double follow = 1 - Math.Exp(-dt * 11);
                gx += (tx - gx) * follow;
                gy += (ty - gy) * follow;
                busy = Math.Abs(tx - gx) + Math.Abs(ty - gy) > 0.01;
            }

            double phase = (now - blinkAt) / 0.28;
            double blink = phase > 0 && phase < 1 ? Math.Sin(phase * Math.PI) : 0;
            if (phase >= 1) blinkAt = now + 2.5 + rnd.NextDouble() * 4;

            double burst = (now - glitchAt) / 0.9;
            bool glitching = burst > 0 && burst < 1;
            int step = (int)(now * 11);
            double twitch = glitching ? (Rnd(step, 41) - 0.5) * 0.35 : 0;
            if (burst >= 1) glitchAt = now + 18 + rnd.NextDouble() * 4;

            // Characters shimmer three times a second. In between, a still eye costs nothing.
            double shimmer = Math.Floor(now * 3) / 3;
            busy = busy || blink > 0 || glitching;
            if (busy || wasBusy || shimmer != drawnShimmer)
            {
                Render(buf, cols, rows, aspect, shimmer, gx + twitch, gy, blink, 0.34 + 0.015 * Math.Sin(shimmer * 1.3));
                if (glitching) Glitch(buf, cols, rows, Math.Sin(burst * Math.PI), step);
                Draw(h, buf, shown, cols, rows);
                drawnShimmer = shimmer;
            }
            wasBusy = busy;
        }
    }
}
