using System;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using Forms = System.Windows.Forms;
using static CDOverlay.L;

namespace CDOverlay;

public partial class MiniWindow : Window
{
    const int ExStyle = -20;
    const int ClickThrough = 0x00000020;
    const int Floating = 0x08000000 | 0x00000080; // NOACTIVATE, TOOLWINDOW
    const uint NoSizeOrActivate = 0x0001 | 0x0010;
    [StructLayout(LayoutKind.Sequential)] struct Bounds { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct Origin { public int X, Y; }
    [DllImport("user32.dll")] static extern int GetWindowLongW(nint h, int index);
    [DllImport("user32.dll")] static extern int SetWindowLongW(nint h, int index, int value);
    [DllImport("user32.dll")] static extern bool GetClientRect(nint h, out Bounds bounds);
    [DllImport("user32.dll")] static extern bool ClientToScreen(nint h, ref Origin origin);
    [DllImport("user32.dll")] static extern bool GetWindowRect(nint h, out Bounds bounds);
    [DllImport("user32.dll")] static extern bool SetWindowPos(nint h, nint after, int x, int y, int w, int height, uint flags);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(nint h);

    nint handle;
    internal event Action? OpenRequested;
    public MiniWindow()
    {
        InitializeComponent();
        MouseLeftButtonUp+=(_,e)=>{
            if (IsHitTestVisible && !Game.IsGame(Game.GetForegroundWindow())) {
                e.Handled=true;
                OpenRequested?.Invoke();
            }
        };
    }

    protected override void OnSourceInitialized(EventArgs e)
    {
        base.OnSourceInitialized(e);
        handle=new WindowInteropHelper(this).Handle;
        SetMode(false);
    }

    bool SetMode(bool desktop)
    {
        int style=GetWindowLongW(handle,ExStyle);
        int desired=desktop ? (style|Floating)&~ClickThrough : style|Floating|ClickThrough;
        if (style!=desired) SetWindowLongW(handle,ExStyle,desired);
        IsHitTestVisible=desktop;
        Cursor=desktop ? Cursors.Hand : null;
        return (GetWindowLongW(handle,ExStyle)&(Floating|ClickThrough))==
            (desktop ? Floating : Floating|ClickThrough);
    }
    internal bool PassiveMode => (GetWindowLongW(handle,ExStyle)&(Floating|ClickThrough))==(Floating|ClickThrough);
    internal bool OnScreen {
        get {
            if (!IsWindowVisible(handle) || !GetWindowRect(handle,out var r)) return false;
            return Forms.Screen.FromHandle(handle).Bounds.Contains(
                System.Drawing.Rectangle.FromLTRB(r.Left,r.Top,r.Right,r.Bottom));
        }
    }

    internal static (int x,int y) Offset(int w, int h, int width, int height, int corner)
    {
        int margin=Math.Max(1,height/2);
        return (corner%2==0 ? margin : w-width-margin, corner<2 ? margin : h-height-margin);
    }

    internal void SetLabel(int key, bool registered, bool desktop=false)
    {
        string label=desktop ? T("window.open") : registered ? $"F{key}" : T("mini.taken");
        if (KeyLabel.Text==label) return;
        KeyLabel.Text=label;
        KeyLabel.FontFamily=new System.Windows.Media.FontFamily(desktop || !registered ? "Yu Gothic UI" : "Bahnschrift");
    }

    internal void Sync(nint game, Preferences prefs, bool registered, nint desktopAnchor=0)
    {
        bool desktop=game==0;
        if (!prefs.Mini || (desktop && desktopAnchor==0)) { if (IsVisible) Hide(); return; }
        if (handle==0) new WindowInteropHelper(this).EnsureHandle();
        bool changed=desktop!=IsHitTestVisible;
        if (!SetMode(desktop) || !GetWindowRect(handle,out var rect)) { Hide(); return; }
        int w=rect.Right-rect.Left, h=rect.Bottom-rect.Top;
        var screen=Forms.Screen.FromHandle(desktop ? desktopAnchor : game);
        var area=screen.WorkingArea;
        var origin=new Origin();
        if (!desktop && GetClientRect(game,out var client) && ClientToScreen(game,ref origin)) {
            var visible=System.Drawing.Rectangle.Intersect(screen.Bounds,
                new System.Drawing.Rectangle(origin.X,origin.Y,client.Right,client.Bottom));
            if (visible.Width>=w+h && visible.Height>=h*2) area=visible;
        }
        var (x,y)=Offset(area.Width,area.Height,w,h,prefs.Corner);
        x+=area.Left;
        y+=area.Top;
        SetLabel(prefs.OpenKey,registered,desktop);
        Opacity=prefs.MiniOpacity/100.0;
        bool first=!IsVisible;
        if (first || changed || x!=rect.Left || y!=rect.Top) {
            if (!SetWindowPos(handle,-1,x,y,0,0,NoSizeOrActivate)) { Hide(); return; }
        }
        if (first) {
            Show();
            // WPF can update extended styles and the startup position during Show.
            if (!SetMode(desktop) || !SetWindowPos(handle,-1,x,y,0,0,NoSizeOrActivate)) Hide();
        }
    }
}
