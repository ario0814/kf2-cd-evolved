using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using Forms = System.Windows.Forms;
using static CDOverlay.L;

namespace CDOverlay;

public partial class Panel : Window
{
    readonly Command[] catalog = Command.Read();
    readonly Preferences prefs;
    readonly Lazy<MiniWindow> mini = new(()=>new MiniWindow());
    readonly DispatcherTimer timer = new() { Interval = TimeSpan.FromMilliseconds(250) };
    readonly string[] sections = ["all", "stars", "info", "control", "settings", "practice", "admin"];
    readonly string[] first = ["cdinfo","cdsc","cdmm","cdwsf","cdsp","cdcs","cdal","cdam","cdhistory","cdrestore"];
    Command? selected;
    Forms.NotifyIcon? tray;
    nint handle, target;
    bool busy, closing, registered, desktopMini;
    nint returnGame, miniAnchor;
    string section = "all";
    Brush Mint => (Brush)FindResource("Mint");
    Brush Muted => (Brush)FindResource("Muted");
    bool InMatchOnly => prefs.UseTalk && selected?.Console==false;
    bool Auto => selected?.Plan(Arguments,prefs).AutoEnter==true;
    string Arguments => Command.Normalize(Args.Text);

    // Below 1.0 is a beta.
    static readonly Version version=typeof(Panel).Assembly.GetName().Version!;
    static string VersionLabel => $"v{version.ToString(3)}"+(version.Major==0 ? T("window.beta") : "");

    public Panel(bool testing = false)
    {
        prefs = testing ? new() : Preferences.Read();
        prefs.Upgrade(catalog);
        InitializeComponent();
        VersionText.Text=VersionLabel;
        UpdateMiniButton();
        foreach (var title in sections) {
            var button = new Button { Tag = title, Margin = new Thickness(0,0,6,0), Padding=new Thickness(16,4,16,4) };
            button.SetBinding(ContentControl.ContentProperty,Bind("category."+title));
            button.Click += (_,_)=>Choose(title);
            Tabs.Children.Add(button);
        }
        Choose(section);
        InitTools();
        if (testing) return;
        SourceInitialized += (_,_) => {
            handle = new WindowInteropHelper(this).Handle;
            HwndSource.FromHwnd(handle)!.AddHook(Message);
            tray = new Forms.NotifyIcon { Icon=System.Drawing.SystemIcons.Application, Text="CD Evolved Overlay", ContextMenuStrip=TrayMenu(), Visible=true };
            tray.DoubleClick += (_,_)=>Reveal();
            timer.Tick += (_,_)=>Watch(true);
            timer.Start();
        };
        Loaded += (_,_)=>Search.Focus();
        // Finish the line first: the end of it turns Japanese input on again.
        Closing += (_,e)=>{ if (busy) { closing=true; e.Cancel=true; } };
        Closed += (_,_)=>{
            timer.Stop();
            RegisterSlots(false);
            if (registered) Game.UnregisterHotKey(handle,1);
            tray?.Dispose();
            if (mini.IsValueCreated) mini.Value.Close();
        };
    }

    Forms.ContextMenuStrip TrayMenu()
    {
        var menu = new Forms.ContextMenuStrip();
        menu.Items.Add(T("window.open"), null, (_,_)=>Reveal());
        menu.Items.Add(T("window.exit"), null, (_,_)=>Close());
        return menu;
    }
    // Texts from Panel.xaml change by themselves; this writes the others again.
    void SetLanguage(string language)
    {
        L.Use(language);
        VersionText.Text=VersionLabel;
        UpdateMiniButton();
        if (tray!=null) {
            var old=tray.ContextMenuStrip;
            tray.ContextMenuStrip=TrayMenu();
            old?.Dispose();
        }
        ListFilters();
        var (command,args)=(selected,Args.Text);
        Results.ItemsSource=null;
        ListCommands();
        if (command!=null && Results.Items.Contains(command)) Results.SelectedItem=command;
        if (command!=null && selected?.Name==command.Name) Args.Text=args;
        Navigate(currentPage);
        if (IsVisible) Watch();
    }

    void StartOverlay(bool startMini)
    {
        target=Game.Find();
        if (startMini) prefs.Mini=true;
        UpdateMiniButton();
        if (!startMini && target==0) Show();
        else {
            new WindowInteropHelper(this).EnsureHandle();
            desktopMini=prefs.Mini;
            miniAnchor=Game.DisplayAnchor();
            if (!prefs.Mini && !Game.IsGame(Game.GetForegroundWindow()))
                tray?.ShowBalloonTip(2500,"CD Evolved",T("window.balloon",prefs.OpenKey),Forms.ToolTipIcon.Info);
        }
        Watch();
    }
    void Watch(bool collapse=false)
    {
        if (busy) return;
        var fg = Game.GetForegroundWindow();
        bool playing = Game.IsGame(fg);
        bool want = playing || fg == handle;
        if (want && !registered) registered = Game.RegisterHotKey(handle,1,0x4000,(uint)(111+prefs.OpenKey));
        else if (!want && registered) { Game.UnregisterHotKey(handle,1); registered=false; }
        RegisterSlots(want);
        if (playing && collapse && IsVisible && !IsActive) Hide();
        SyncMini(playing ? fg : 0);
        if (!IsVisible) return;
        if (playing) target=fg;
        else if (!Game.IsGame(target)) target=Game.Find();
        Connection.Text = target!=0 ? T("game.found") : T("game.missing");
        Connection.Foreground = target!=0 ? Mint : Muted;
        Keys.Text = want && !registered ? T("keys.taken",prefs.OpenKey) :
            currentPage!=Commands ? T("keys.page",prefs.OpenKey) :
            T("keys.commands",prefs.OpenKey);
    }
    void SyncMini(nint game)
    {
        if (IsVisible || !prefs.Mini || (game==0 && !desktopMini)) {
            if (mini.IsValueCreated && mini.Value.IsVisible) mini.Value.Hide();
            return;
        }
        if (!mini.IsValueCreated) mini.Value.OpenRequested+=Reveal;
        if (game!=0) miniAnchor=game;
        var anchor=miniAnchor!=0 ? miniAnchor : handle;
        mini.Value.Sync(game,prefs,registered,desktopMini ? anchor : 0);
    }
    nint Message(nint hwnd, int msg, nint wp, nint lp, ref bool handled)
    {
        if (msg==0x312 && wp>=SlotBase && wp<SlotBase+10) {
            handled=true;
            if (!busy) RunShortcut((int)wp-SlotBase);
        }
        if (msg == 0x312 && wp==1 && !busy) {
            if (IsVisible && IsActive) Conceal();
            else if (Game.IsGame(Game.GetForegroundWindow())) Reveal();
            handled=true;
        }
        return 0;
    }
    void Reveal()
    {
        if (busy) return;
        desktopMini=false;
        if (mini.IsValueCreated) mini.Value.Hide();
        var foreground=Game.GetForegroundWindow();
        returnGame=Game.IsGame(foreground) ? foreground : 0;
        target = Game.Find();
        if (target!=0) {
            var area = Forms.Screen.FromHandle(target).WorkingArea;
            var dpi = VisualTreeHelper.GetDpi(this);
            Left = (area.Left + area.Width/2.0) / dpi.DpiScaleX - Width/2;
            Top = (area.Top + area.Height/2.0) / dpi.DpiScaleY - Height/2;
        }
        Show();
        Activate();
        Game.SetForegroundWindow(handle);
        if (currentPage==Commands) { Search.Focus(); Search.SelectAll(); }
        else if (currentPage==Cycles) CycleQuery.Focus();
        else if (currentPage==Presets) PresetName.Focus();
        Watch();
    }
    void Conceal()
    {
        // A manual minimize must also work when KF2 is absent or minimized.
        desktopMini=prefs.Mini;
        miniAnchor=Game.DisplayAnchor();
        Hide();
        if (Game.IsGame(returnGame)) Game.SetForegroundWindow(returnGame);
        returnGame=0;
        Watch();
        if (desktopMini && !mini.Value.IsVisible) {
            Reveal();
            Note(T("window.nomini"));
        }
    }
    void MoveWindow(object sender, MouseButtonEventArgs e) { if (e.LeftButton == MouseButtonState.Pressed) DragMove(); }
    void HidePanel(object sender, RoutedEventArgs e) => Conceal();
    void ExitPanel(object sender, RoutedEventArgs e) => Close();

    void Choose(string title)
    {
        section=title;
        foreach (Button b in Tabs.Children) {
            var active = (string)b.Tag==title;
            b.Background = active ? Mint : Brushes.Transparent;
            b.Foreground = active ? Brushes.Black : (string)b.Tag=="admin" ? Brushes.Wheat : Muted;
        }
        Search.Clear();
        ListCommands();
        Search.Focus();
    }
    void ClearSearch(object sender, RoutedEventArgs e) { Search.Clear(); Search.Focus(); }
    void ClearArgs(object sender, RoutedEventArgs e) { Args.Clear(); Args.Focus(); }
    void Filter(object sender, TextChangedEventArgs e) => ListCommands();
    void ListCommands()
    {
        string raw = Command.Normalize(Search.Text);
        string query = raw.ToLowerInvariant();
        int index=raw.IndexOf(' ');
        string? inline=null;
        if (index>0 && raw.StartsWith('!')) {
            query=query[..index];
            inline=raw[(index+1)..].TrimStart();
        }
        Hint.Visibility = query.Length == 0 ? Visibility.Visible : Visibility.Hidden;
        var words = query.Split(' ',StringSplitOptions.RemoveEmptyEntries);
        int Rank(Command c) {
            if (query != "") {
                if (c.Names.Any(n=>n.TrimStart('!').Equals(query.TrimStart('!'),StringComparison.OrdinalIgnoreCase))) return -3;
                if (c.Names.Any(n=>n.StartsWith("!cd"+query,StringComparison.OrdinalIgnoreCase))) return -2;
                if (c.Names.Any(n=>n.Contains(query,StringComparison.OrdinalIgnoreCase))) return -1;
            }
            int pos = Array.IndexOf(first,c.Id);
            return pos < 0 ? 100 : pos;
        }
        var matches=catalog.Where(c=>section switch {
            "all"=>true, "admin"=>c.InAdmin, "stars"=>prefs.Stars.Contains(c.Id), _=>c.Category==section
        }).Where(c=> inline==null ? words.All(w=>c.SearchText.Contains(w,StringComparison.OrdinalIgnoreCase))
            : c.Names.Any(n=>n.Equals(query,StringComparison.OrdinalIgnoreCase))).OrderBy(Rank).ToArray();
        if ((inline!=null || (Search.Text.Length>0 && char.IsWhiteSpace(Search.Text[^1]))) &&
            matches.Length==0 && section=="all" &&
            System.Text.RegularExpressions.Regex.IsMatch(query, @"^![a-z][a-z0-9_]{0,30}$"))
            matches=[Command.Custom(query)];
        Count.Text = T("list.count",matches.Length);
        Results.ItemsSource=matches;
        Results.SelectedIndex= matches.Length>0 ? 0 : -1;
        if (matches.Length>0) {
            Results.ScrollIntoView(matches[0]);
            if (inline!=null) Args.Text=inline;
        }
        else ShowDetails(null);
    }

    void SelectCommand(object sender, SelectionChangedEventArgs e) => ShowDetails(Results.SelectedItem as Command);
    void ShowDetails(Command? c)
    {
        selected=c;
        Detail.Visibility = c==null ? Visibility.Collapsed : Visibility.Visible;
        Empty.Text = section=="stars" && prefs.Stars.Count==0 ? T("list.nostars") : T("list.none");
        Empty.Visibility = c==null ? Visibility.Visible : Visibility.Collapsed;
        Picks.Children.Clear();
        Args.Clear();
        if (c==null) { Status.Text=""; return; }
        Heading.Text=c.Name;
        Heading.FontSize=c.Name.Length>22 ? 19 : 25;
        Star.Visibility=c.Id=="custom" ? Visibility.Hidden : Visibility.Visible;
        Meta.Text=string.Join("   /   ",new[]{ c.Console ? (c.Category=="kf2" ? T("detail.kf2") : T("detail.cd")) : c.Admin ? T("detail.admin") :
            c.Conditional ? T("detail.conditional") : c.Category=="settings" ? T("detail.setting",c.GroupName) : c.CategoryName,
            c.Names.ElementAtOrDefault(1) }.Where(s=>!string.IsNullOrEmpty(s)));
        Description.Text=c.Help;
        UpdateStar();
        Usage.Text = c.Hints.Length>0 ? T("detail.usage",string.Join("   ",c.Hints)) : "";
        Editor.Visibility = c.Hints.Length>0 || c.Share || Arguments.Length>0 ? Visibility.Visible : Visibility.Collapsed;
        ArgHint.Text = c.Category=="settings" ? T("detail.args.setting") : c.Hints.Length==0 ? T("detail.args.share") : T("detail.args");
        for (int i=0;i<c.Choices.Length;i++) {
            var options=c.Choices[i];
            int part=i;
            if (options.Length>24) {
                var combo=new ComboBox { ItemsSource=options, IsEditable=true, IsReadOnly=true, Height=31, MaxDropDownHeight=210, Text=T("detail.cycle") };
                combo.SelectionChanged+=(_,_)=>{ if (combo.SelectedItem is string v) SetArg(v,part); };
                Picks.Children.Add(combo);
            } else AddButtons(options,part);
        }
        AddButtons(c.Examples,-1);
        DetailsScroll.ScrollToTop();
        UpdatePreview();
    }
    void AddButtons(IEnumerable<string> values,int part)
    {
        var wrap=new WrapPanel();
        foreach (var v in values) {
            var b=new Button { Content=v, FontSize=13, Padding=new Thickness(10,4,10,4), Margin=new Thickness(0,0,5,5) };
            b.Click+=(_,_)=>SetArg(v,part);
            wrap.Children.Add(b);
        }
        Picks.Children.Add(wrap);
    }
    void SetArg(string value,int part)
    {
        var fields=Arguments.Split(' ',StringSplitOptions.RemoveEmptyEntries).ToList();
        if (part<0) Args.Text=value;
        else if (fields.Count<part) { Status.Text=T("detail.order"); return; }
        else {
            if (fields.Count==part) fields.Add(value);
            else fields[part]=value;
            Args.Text=string.Join(" ",fields);
        }
        Args.CaretIndex=Args.Text.Length;
    }
    void RefreshPreview(object sender, TextChangedEventArgs e) => UpdatePreview();
    void UpdatePreview()
    {
        if (selected is not Command c || (ready && currentPage!=Commands)) return;
        ArgHint.Visibility=Args.Text.Length>0 ? Visibility.Hidden : Visibility.Visible;
        if (Arguments.Length>0) Editor.Visibility=Visibility.Visible;
        var error=c.Validate(Arguments);
        var entry=c.Plan(Arguments,prefs);
        Preview.Text=entry.Text;
        Send.Content=entry.AutoEnter ? T("send.now",entry.Destination) : T("send.type",entry.Destination);
        Copy.ToolTip=T("detail.copy.tip",entry.Destination);
        Copy.IsEnabled=Send.IsEnabled=error=="";
        BindKey.IsEnabled=error=="" && new SavedLine(c.Name,Arguments).CanSave;
        Status.Text= error!="" ? error : Auto ? (InMatchOnly ? T("status.now.match") : T("status.now")) :
            c.Id=="AdminLogin" ? T("status.login") :
            InMatchOnly ? T("status.check.match",entry.Destination) : T("status.check",entry.Destination);
        Status.ToolTip=Status.Text;
    }
    void UpdateStar()
    {
        bool saved=prefs.Stars.Contains(selected!.Id);
        Star.Content=saved ? "★" : "☆";
        Star.Foreground=saved ? Brushes.Wheat : Muted;
    }
    void Favorite(object sender, RoutedEventArgs e)
    {
        if (!prefs.Stars.Add(selected!.Id)) prefs.Stars.Remove(selected.Id);
        UpdateStar();
        Save();
        if (section=="stars") ListCommands();
    }
    void Save()
    {
        try { prefs.Save(); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { Status.Text=T("window.nosave"); }
    }
    void UpdateMiniButton()
    {
        MinimizeButton.Content=prefs.Mini ? T("window.minimize") : T("window.hide");
        MinimizeButton.ToolTip=prefs.Mini ? T("window.minimize.tip") : T("window.hide.tip");
    }
    void Options(object sender, RoutedEventArgs e)
    {
        var menu=new ContextMenu();
        var enabled=new MenuItem { Header=T("options.mini"), IsCheckable=true, IsChecked=prefs.Mini };
        enabled.Click+=(_,_)=>{ prefs.Mini=enabled.IsChecked; UpdateMiniButton(); Save(); };
        menu.Items.Add(enabled);
        var position=new MenuItem { Header=T("options.position") };
        string[] corners=[T("options.topleft"),T("options.topright"),T("options.bottomleft"),T("options.bottomright")];
        foreach (int index in Enumerable.Range(0,4)) {
            var option=new MenuItem { Header=corners[index], IsChecked=prefs.Corner==index };
            option.Click+=(_,_)=>{ prefs.Corner=index; Save(); };
            position.Items.Add(option);
        }
        menu.Items.Add(position);
        var opacity=new MenuItem { Header=T("options.opacity") };
        foreach (int percent in new[]{50,75,100}) {
            var option=new MenuItem { Header=percent+"%", IsChecked=prefs.MiniOpacity==percent };
            option.Click+=(_,_)=>{ prefs.MiniOpacity=percent; Save(); };
            opacity.Items.Add(option);
        }
        menu.Items.Add(opacity);
        menu.Items.Add(new Separator());
        var route=new MenuItem { Header=T("options.route") };
        foreach (bool talk in new[]{false,true}) {
            var option=new MenuItem { Header=talk ? T("options.route.talk",prefs.ChatKey) : T("options.route.console",prefs.BarKey),
                IsChecked=prefs.UseTalk==talk };
            option.Click+=(_,_)=>{ prefs.UseTalk=talk; UpdatePreview(); Save(); };
            route.Items.Add(option);
        }
        menu.Items.Add(route);
        var chatKeys=new MenuItem { Header=T("options.talk",prefs.ChatKey) };
        foreach (var ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ") {
            var item=new MenuItem {Header=ch.ToString(),IsChecked=prefs.ChatKey==ch.ToString()};
            item.Click+=(_,_)=>{ prefs.ChatKey=ch.ToString(); UpdatePreview(); Save(); };
            chatKeys.Items.Add(item);
        }
        menu.Items.Add(chatKeys);
        var clipboard=new MenuItem { Header=T("options.paste"), IsCheckable=true, IsChecked=prefs.UseClipboard };
        clipboard.Click+=(_,_)=>{ prefs.UseClipboard=clipboard.IsChecked; Save(); };
        menu.Items.Add(clipboard);
        var quick=new MenuItem { Header=T("options.quick"), IsCheckable=true, IsChecked=prefs.Quick };
        quick.Click+=(_,_)=>{ prefs.Quick=quick.IsChecked; UpdatePreview(); Save(); };
        menu.Items.Add(quick);
        foreach (bool overlay in new[]{true,false}) {
            var item=new MenuItem { Header=overlay ? T("options.open") : T("options.console") };
            foreach (int n in Enumerable.Range(1,12)) {
                var key=new MenuItem { Header="F"+n, IsChecked=n==(overlay ? prefs.OpenKey:prefs.BarKey), IsEnabled=n!=(overlay ? prefs.BarKey:prefs.OpenKey) };
                key.Click+=(_,_)=>{
                    if (overlay) {
                        if (registered) Game.UnregisterHotKey(handle,1);
                        registered=false;
                        prefs.OpenKey=n;
                    } else prefs.BarKey=n;
                    UpdatePreview(); Save(); Watch();
                };
                item.Items.Add(key);
            }
            menu.Items.Add(item);
        }
        var languages=new MenuItem { Header="言語 / Language" };
        foreach (string language in L.Languages) {
            var item=new MenuItem { Header=In(language,"language"), IsChecked=language==L.Language };
            item.Click+=(_,_)=>{ prefs.Language=language; SetLanguage(language); Save(); };
            languages.Items.Add(item);
        }
        menu.Items.Add(languages);
        menu.Items.Add(new Separator());
        menu.Items.Add(new MenuItem { Header="CD Evolved Command Overlay  "+VersionLabel, IsEnabled=false });
        menu.PlacementTarget=(Button)sender;
        menu.Placement=System.Windows.Controls.Primitives.PlacementMode.Bottom;
        menu.IsOpen=true;
    }
    void CopyLine(object sender, RoutedEventArgs e)
    {
        if (selected==null || !Copy.IsEnabled) return;
        try {
            var entry=selected.Plan(Arguments,prefs);
            Clipboard.SetText(entry.Text);
            Note(T("detail.copied",entry.Destination));
        }
        catch (System.Runtime.InteropServices.ExternalException) { Status.Text=T("status.noclipboard"); }
    }
    async void Submit(object sender, RoutedEventArgs e)
    {
        if (busy || selected==null || !Send.IsEnabled) return;
        if (!Game.IsGame(target)) target=Game.Find();
        if (target==0) { Status.Text=T("status.nogame"); return; }
        var line=new SavedLine(selected.Name,Arguments);
        var entry=selected.Plan(Arguments,prefs);
        busy=true;
        try {
            Hide();
            await Game.EnterLine(target,entry,prefs.UseClipboard);
            if (prefs.KeepHistory && line.CanSave) { prefs.Remember(line); Save(); }
            if (Search.Text.TrimStart().StartsWith('!') || Search.Text.TrimStart().StartsWith('！')) Search.Clear();
            Args.Clear();
            UpdatePreview();
        } catch (Exception ex) {
            Show(); Activate();
            Note(ex.Message);
        } finally {
            busy=false;
            if (closing) Close();
            else Watch();
        }
    }
    void OnKey(object sender, KeyEventArgs e)
    {
        if (e.Key==Key.Escape) { Conceal(); e.Handled=true; return; }
        if (currentPage!=Commands) return;
        if (Keyboard.FocusedElement is DependencyObject focus && ItemsControl.ContainerFromElement(Results,focus)==null &&
            !Search.IsKeyboardFocused && !Args.IsKeyboardFocused) return;
        if (e.Key==Key.C && Keyboard.Modifiers==ModifierKeys.Control) {
            if (Keyboard.FocusedElement is TextBox t && t.SelectionLength>0) return;
            CopyLine(this,e);
        } else if (e.Key==Key.Tab && Editor.IsVisible && Search.IsFocused) Args.Focus();
        else if (e.Key==Key.Enter) Submit(this,e);
        else if (e.Key is Key.Up or Key.Down && Results.Items.Count>0) {
            Results.SelectedIndex=Math.Clamp(Results.SelectedIndex+(e.Key==Key.Up?-1:1),0,Results.Items.Count-1);
            Results.ScrollIntoView(Results.SelectedItem);
        } else return;
        e.Handled=true;
    }
}
