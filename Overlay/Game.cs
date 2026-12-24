using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows;

namespace CDOverlay;

// All keyboard input goes to a previously identified, foreground KFGame window.
internal static class Game
{
    [DllImport("user32.dll")] internal static extern bool RegisterHotKey(nint hwnd, int id, uint modifiers, uint vk);
    [DllImport("user32.dll")] internal static extern bool UnregisterHotKey(nint hwnd, int id);
    [DllImport("user32.dll")] internal static extern nint GetForegroundWindow();
    [DllImport("user32.dll")] internal static extern bool SetForegroundWindow(nint hwnd);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(nint hwnd, out int pid);
    [DllImport("user32.dll")] static extern bool IsIconic(nint hwnd);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] static extern nint GetKeyboardLayout(uint thread);
    [DllImport("user32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern short VkKeyScanExW(char ch, nint layout);
    [DllImport("user32.dll")] static extern short GetKeyState(int key);
    [DllImport("user32.dll")] static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll")] static extern uint MapVirtualKey(uint key, uint mode);
    [DllImport("user32.dll", SetLastError=true)] static extern uint SendInput(uint count, Input[] events, int size);
    [DllImport("imm32.dll")] static extern nint ImmGetDefaultIMEWnd(nint hwnd);
    [DllImport("user32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)]
    static extern nint SendMessageTimeoutW(nint hwnd, uint msg, nint wp, nint lp, uint flags, uint timeout, out nint result);

    // Win32 INPUT aligns its union to the pointer in KEYBDINPUT and MOUSEINPUT.
    [StructLayout(LayoutKind.Sequential)]
    struct Keyboard {
        public ushort Key, Scan;
        public uint Flags, Time;
        public nuint Extra;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct Mouse {
        public int X, Y;
        public uint Data, Flags, Time;
        public nuint Extra;
    }
    [StructLayout(LayoutKind.Explicit)]
    struct Payload {
        [FieldOffset(0)] public Keyboard Keyboard;
        [FieldOffset(0)] public Mouse Mouse;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct Input {
        public uint Type;
        public Payload Data;
    }
    internal static bool ValidLayout =>
        Marshal.SizeOf<Input>() == (IntPtr.Size==8 ? 40 : 28) &&
        Marshal.OffsetOf<Input>(nameof(Input.Data)) == IntPtr.Size;

    internal static bool IsGame(nint hwnd)
    {
        if (hwnd == 0 || IsIconic(hwnd)) return false;
        GetWindowThreadProcessId(hwnd, out int pid);
        try {
            using var p = Process.GetProcessById(pid);
            return p.ProcessName.Equals("KFGame", StringComparison.OrdinalIgnoreCase) && p.MainWindowHandle == hwnd;
        } catch (Exception e) when (e is ArgumentException or InvalidOperationException or Win32Exception) { return false; }
    }

    // An iconic window is useful only for monitor placement, never for key input.
    internal static nint Find() => FindWindow(false);
    internal static nint DisplayAnchor() => FindWindow(true);
    static nint FindWindow(bool includeMinimized)
    {
        var active = GetForegroundWindow();
        if (IsGame(active)) return active;
        var games = Process.GetProcessesByName("KFGame");
        try {
            var handles = games.Select(p=>p.MainWindowHandle).Where(h=>h!=0 && (includeMinimized || IsGame(h))).ToArray();
            return handles.Length == 1 ? handles[0] : 0;
        } catch (InvalidOperationException) { return 0; }
        finally { foreach (var p in games) p.Dispose(); }
    }

    static void Check(nint target)
    {
        if (GetForegroundWindow()!=target || !IsGame(target))
            throw new InvalidOperationException("KF2 が前面にないため中断しました。ゲームの入力欄を確認してください。");
    }
    static bool Held() => new[]{ 13,16,17,18,91,92 }.Any(k => GetAsyncKeyState(k)<0);
    static Input Stroke(ushort key, bool up=false) => new() {
        Type=1, Data=new Payload { Keyboard=new Keyboard {
            Key=key, Scan=(ushort)MapVirtualKey(key,0), Flags=up ? 2u : 0u
        }}
    };
    static void Press(nint target, ushort key, ushort modifier=0)
    {
        Input[] events = modifier!=0 ? [Stroke(modifier), Stroke(key), Stroke(key,true), Stroke(modifier,true)] :
                                      [Stroke(key), Stroke(key,true)];
        Check(target);
        if (Held() || SendInput((uint)events.Length,events,Marshal.SizeOf<Input>())!=events.Length)
            throw new InvalidOperationException("キー入力に失敗しました。修飾キーや KF2 の実行権限を確認してください。");
    }

    // Preflight the whole line before opening a game input field. Never synthesize
    // AltGr / Ctrl combinations that could trigger an unrelated shortcut.
    internal static (ushort Key,ushort Modifier)[] MapText(nint hwnd,string text)
    {
        var layout=GetKeyboardLayout(GetWindowThreadProcessId(hwnd,out _));
        bool caps=(GetKeyState(0x14)&1)!=0;
        return text.Select(ch=>{
            int scan=VkKeyScanExW(ch,layout);
            if (scan<0 || (scan>>8)>1)
                throw new InvalidOperationException("この配列で入力できない文字があります。環境設定で Ctrl+V を選んでください。");
            bool shift=((scan&256)!=0) ^ (caps && char.IsAsciiLetter(ch));
            return ((ushort)(scan&255),(ushort)(shift?16:0));
        }).ToArray();
    }

    // Japanese input (IME) of one window. A window without an IME counts as off;
    // null means that the window did not answer.
    internal readonly struct Ime(nint hwnd)
    {
        readonly nint window=ImmGetDefaultIMEWnd(hwnd);
        internal bool? IsOn() => window==0 ? false : Ask(5,0,out nint on) ? on!=0 : null;   // IMC_GETOPENSTATUS
        internal void Set(bool on) { if (window!=0) Ask(6,on ? 1 : 0,out _); }              // IMC_SETOPENSTATUS
        bool Ask(nint command,nint value,out nint result) =>
            SendMessageTimeoutW(window,0x283,command,value,2,500,out result)!=0;            // WM_IME_CONTROL, abort if hung
    }

    // Single keys go through the IME, which turns "say" into kana. Keep it off while typing and
    // put it back afterwards, also after an error. type gets a check to call before the first character.
    internal static async Task WithoutIme(Func<bool?> isOn, Action<bool> set, Func<Action,Task> type, int settle=200)
    {
        void CheckOff()
        {
            if (isOn()!=false) throw new InvalidOperationException(
                "日本語入力をオフにできないため中断しました。日本語入力をオフにするか、環境設定で「文字入力に Ctrl+V を使う」を選んでください。");
        }
        bool restore=isOn()==true;
        try {
            if (restore) set(false);
            CheckOff();
            await type(CheckOff);
        } finally {
            if (restore) {
                // The game may still have the last keys in its queue.
                await Task.Delay(settle);
                set(true);
                if (isOn()!=true) set(true);
            }
        }
    }

    internal static async Task EnterLine(nint hwnd, EntryPlan entry, bool useClipboard)
    {
        SetForegroundWindow(hwnd);
        for (int i=0; i<40 && (GetForegroundWindow()!=hwnd || Held()); ++i) await Task.Delay(30);
        await Task.Delay(220);
        Check(hwnd);
        if (useClipboard) {
            await Paste(hwnd,entry);
            await Confirm();
            return;
        }
        var keys=MapText(hwnd,entry.Text);
        var ime=new Ime(hwnd);
        await WithoutIme(ime.IsOn,ime.Set,async checkOff=>{
            Press(hwnd,entry.OpenKey);
            await Task.Delay(450);
            checkOff();
            foreach (var (key,modifier) in keys) {
                Press(hwnd,key,modifier);
                await Task.Delay(15);
            }
            await Confirm();
        });

        async Task Confirm()
        {
            if (!entry.AutoEnter) return;
            await Task.Delay(200);
            Press(hwnd,13);
        }
    }

    static async Task Paste(nint hwnd, EntryPlan entry)
    {
        string command=entry.Text;
        uint prior=GetClipboardSequenceNumber();
        var original = Clipboard.GetDataObject();
        if (original != null && original.GetFormats(false).Any(f => f is not ("UnicodeText" or "Text" or "OEMText" or "Locale" or "System.String" or "UTF8_STRING")))
            throw new InvalidOperationException("書式付きデータなどがクリップボードにあります。「コピー」で置き換えてから再試行してください。");
        string? old = original?.GetData(DataFormats.UnicodeText) as string;
        if (prior != GetClipboardSequenceNumber())
            throw new InvalidOperationException("クリップボードが変更されました。もう一度お試しください。");
        Clipboard.SetText(command);
        uint seq = GetClipboardSequenceNumber();
        try {
            Press(hwnd,entry.OpenKey);
            await Task.Delay(450);
            CheckClipboard();
            Press(hwnd,86,17);
            await Task.Delay(350);
            CheckClipboard();
        } finally {
            if (seq == GetClipboardSequenceNumber()) {
                if (string.IsNullOrEmpty(old)) Clipboard.Clear();
                else Clipboard.SetText(old);
            }
        }
        void CheckClipboard()
        {
            if (seq != GetClipboardSequenceNumber() || Clipboard.GetText()!=command)
                throw new InvalidOperationException("クリップボードが変更されたため中断しました。");
        }
    }
}
