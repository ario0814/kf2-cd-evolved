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

namespace CDOverlay;

public partial class Panel : Window
{
    readonly Command[] catalog = Command.Read();
    readonly Preferences prefs;
    readonly Lazy<MiniWindow> mini = new(()=>new MiniWindow());
    readonly DispatcherTimer timer = new() { Interval = TimeSpan.FromMilliseconds(250) };
    readonly string[] sections = ["すべて", "お気に入り", "情報", "操作", "設定", "練習", "管理者"];
    readonly string[] first = ["cdinfo","cdsc","cdmm","cdwsf","cdsp","cdcs","cdal","cdam","cdhistory","cdrestore"];
    Command? selected;
    Forms.NotifyIcon? tray;
    nint handle, target;
    bool busy, registered, desktopMini;
    nint returnGame, miniAnchor;
    string section = "すべて";
    Brush Mint => (Brush)FindResource("Mint");
    Brush Muted => (Brush)FindResource("Muted");
    bool InMatchOnly => prefs.UseTalk && selected?.Console==false;
    bool Auto => selected?.Plan(Arguments,prefs).AutoEnter==true;
    string Arguments => Command.Normalize(Args.Text);

    // Below 1.0 is a beta.
    static readonly Version version=typeof(Panel).Assembly.GetName().Version!;
    static string VersionLabel => $"v{version.ToString(3)}"+(version.Major==0 ? " ベータ" : "");

    public Panel(bool testing = false)
    {
        prefs = testing ? new() : Preferences.Read();
        prefs.Upgrade(catalog);
        InitializeComponent();
        VersionText.Text=VersionLabel;
        UpdateMiniButton();
        foreach (var title in sections) {
            var button = new Button { Content = title, Margin = new Thickness(0,0,6,0), Padding=new Thickness(16,4,16,4) };
            button.Click += (_,_)=>Choose(title);
            Tabs.Children.Add(button);
        }
        Choose(section);
        InitTools();
        if (testing) return;
        SourceInitialized += (_,_) => {
            handle = new WindowInteropHelper(this).Handle;
            HwndSource.FromHwnd(handle)!.AddHook(Message);
            var menu = new Forms.ContextMenuStrip();
            menu.Items.Add("開く", null, (_,_)=>Reveal());
            menu.Items.Add("終了", null, (_,_)=>Close());
            tray = new Forms.NotifyIcon { Icon=System.Drawing.SystemIcons.Application, Text="CD Evolved Overlay", ContextMenuStrip=menu, Visible=true };
            tray.DoubleClick += (_,_)=>Reveal();
            timer.Tick += (_,_)=>Watch(true);
            timer.Start();
        };
        Loaded += (_,_)=>Search.Focus();
        Closed += (_,_)=>{
            timer.Stop();
            RegisterSlots(false);
            if (registered) Game.UnregisterHotKey(handle,1);
            tray?.Dispose();
            if (mini.IsValueCreated) mini.Value.Close();
        };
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
                tray?.ShowBalloonTip(2500,"CD Evolved",$"KF2 で F{prefs.OpenKey} を押すと開きます。",Forms.ToolTipIcon.Info);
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
        Connection.Text = target!=0 ? "●  KF2 検出" : "○  KF2 未検出";
        Connection.Foreground = target!=0 ? Mint : Muted;
        Keys.Text = want && !registered ? $"F{prefs.OpenKey} 使用中  •  設定で変更" :
            currentPage!=Commands ? $"F{prefs.OpenKey}  開閉" :
            $"F{prefs.OpenKey}  開閉     ↑↓  選択     Tab  引数     Ctrl+C  コピー";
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
            Note("ミニ表示を作成できませんでした。表示設定を確認してください。");
        }
    }
    void MoveWindow(object sender, MouseButtonEventArgs e) { if (e.LeftButton == MouseButtonState.Pressed) DragMove(); }
    void HidePanel(object sender, RoutedEventArgs e) => Conceal();
    void ExitPanel(object sender, RoutedEventArgs e) => Close();

    void Choose(string title)
    {
        section=title;
        foreach (Button b in Tabs.Children) {
            var active = (string)b.Content==title;
            b.Background = active ? Mint : Brushes.Transparent;
            b.Foreground = active ? Brushes.Black : (string)b.Content=="管理者" ? Brushes.Wheat : Muted;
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
            "すべて"=>true, "管理者"=>c.InAdmin, "お気に入り"=>prefs.Stars.Contains(c.Id), _=>c.Category==section
        }).Where(c=> inline==null ? words.All(w=>c.SearchText.Contains(w,StringComparison.OrdinalIgnoreCase))
            : c.Names.Any(n=>n.Equals(query,StringComparison.OrdinalIgnoreCase))).OrderBy(Rank).ToArray();
        if ((inline!=null || (Search.Text.Length>0 && char.IsWhiteSpace(Search.Text[^1]))) &&
            matches.Length==0 && section=="すべて" &&
            System.Text.RegularExpressions.Regex.IsMatch(query, @"^![a-z][a-z0-9_]{0,30}$"))
            matches=[new Command("custom", [query], "カスタム CD コマンド",
                "一覧にないコマンドです。スペルとサーバーの対応状況を確認し、KF2 側で確定してください。",
                ["任意"], [], [], "直接入力", "", false, false, false, false)];
        Count.Text = $"{matches.Length} 件";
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
        Empty.Text = section=="お気に入り" && prefs.Stars.Count==0 ? "☆ でよく使うコマンドを登録できます" : "該当するコマンドがありません";
        Empty.Visibility = c==null ? Visibility.Visible : Visibility.Collapsed;
        Picks.Children.Clear();
        Args.Clear();
        if (c==null) { Status.Text=""; return; }
        Heading.Text=c.Name;
        Heading.FontSize=c.Name.Length>22 ? 19 : 25;
        Star.Visibility=c.Id=="custom" ? Visibility.Hidden : Visibility.Visible;
        Meta.Text=string.Join("   /   ",new[]{ c.Console ? (c.Category=="KF2" ? "KF2 管理者  •  コンソール" : "CD 管理  •  コンソール") : c.Admin ? "CD 管理者  •  Lv.4" :
            c.Conditional ? "一部の操作は CD 管理者専用" : c.Category=="設定" ? c.Group+"  •  変更権限はサーバー設定に依存" : c.Category,
            c.Names.ElementAtOrDefault(1) }.Where(s=>!string.IsNullOrEmpty(s)));
        Description.Text=c.Help;
        UpdateStar();
        Usage.Text = c.Hints.Length>0 ? "引数   " + string.Join("   ",c.Hints) : "";
        Editor.Visibility = c.Hints.Length>0 || c.Share || Arguments.Length>0 ? Visibility.Visible : Visibility.Collapsed;
        ArgHint.Text = c.Category=="設定" ? "空欄で現在値を確認" : c.Hints.Length==0 ? "空欄で自分のみ / all で全員に表示" : "引数を入力";
        for (int i=0;i<c.Choices.Length;i++) {
            var options=c.Choices[i];
            int part=i;
            if (options.Length>24) {
                var combo=new ComboBox { ItemsSource=options, IsEditable=true, IsReadOnly=true, Height=31, MaxDropDownHeight=210, Text="サイクルを選択…" };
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
        else if (fields.Count<part) { Status.Text="先に前の引数を入力してください。"; return; }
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
        Send.Content=entry.Destination+(entry.AutoEnter ? " に送信  ↵" : " に入力  ↵");
        Copy.ToolTip=entry.Destination+" 用の文字列をコピー";
        Copy.IsEnabled=Send.IsEnabled=error=="";
        BindKey.IsEnabled=error=="" && new SavedLine(c.Name,Arguments).CanSave;
        Status.Text= error!="" ? error : Auto ? (InMatchOnly ? "即時送信オン  •  試合中のみ使えます（ロビーは不可）" : "即時送信オン  •  ゲーム内の入力欄を閉じてください") :
            c.Id=="AdminLogin" ? "KF2 のコンソールでパスワードを追記してください" :
            entry.Destination+(InMatchOnly ? "   •   試合中のみ（ロビーは不可）" : "")+"   •   内容を確認してゲーム側で Enter";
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
        if (section=="お気に入り") ListCommands();
    }
    void Save()
    {
        try { prefs.Save(); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { Status.Text="設定を保存できませんでした。"; }
    }
    void UpdateMiniButton()
    {
        MinimizeButton.Content=prefs.Mini ? "ミニ化  Esc" : "隠す  Esc";
        MinimizeButton.ToolTip=prefs.Mini ? "デスクトップでは小窓をクリック、KF2 では開閉キーで戻ります" : "タスクトレイに隠す";
    }
    void Options(object sender, RoutedEventArgs e)
    {
        var menu=new ContextMenu();
        var enabled=new MenuItem { Header="ミニ表示を有効にする", IsCheckable=true, IsChecked=prefs.Mini };
        enabled.Click+=(_,_)=>{ prefs.Mini=enabled.IsChecked; UpdateMiniButton(); Save(); };
        menu.Items.Add(enabled);
        var position=new MenuItem { Header="ミニ表示の位置" };
        string[] corners=["左上","右上","左下","右下"];
        foreach (int index in Enumerable.Range(0,4)) {
            var option=new MenuItem { Header=corners[index], IsChecked=prefs.Corner==index };
            option.Click+=(_,_)=>{ prefs.Corner=index; Save(); };
            position.Items.Add(option);
        }
        menu.Items.Add(position);
        var opacity=new MenuItem { Header="ミニ表示の不透明度" };
        foreach (int percent in new[]{50,75,100}) {
            var option=new MenuItem { Header=percent+"%", IsChecked=prefs.MiniOpacity==percent };
            option.Click+=(_,_)=>{ prefs.MiniOpacity=percent; Save(); };
            opacity.Items.Add(option);
        }
        menu.Items.Add(opacity);
        menu.Items.Add(new Separator());
        var route=new MenuItem { Header="チャットコマンドの入力方法" };
        foreach (bool talk in new[]{false,true}) {
            var option=new MenuItem { Header=talk ? $"全体チャット {prefs.ChatKey}（試合中のみ）" : $"コンソール F{prefs.BarKey} の say（ロビー・試合中）",
                IsChecked=prefs.UseTalk==talk };
            option.Click+=(_,_)=>{ prefs.UseTalk=talk; UpdatePreview(); Save(); };
            route.Items.Add(option);
        }
        menu.Items.Add(route);
        var chatKeys=new MenuItem { Header="全体チャットのキー（Talk）  "+prefs.ChatKey };
        foreach (var ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ") {
            var item=new MenuItem {Header=ch.ToString(),IsChecked=prefs.ChatKey==ch.ToString()};
            item.Click+=(_,_)=>{ prefs.ChatKey=ch.ToString(); UpdatePreview(); Save(); };
            chatKeys.Items.Add(item);
        }
        menu.Items.Add(chatKeys);
        var clipboard=new MenuItem { Header="文字入力に Ctrl+V を使う", IsCheckable=true, IsChecked=prefs.UseClipboard };
        clipboard.Click+=(_,_)=>{ prefs.UseClipboard=clipboard.IsChecked; Save(); };
        menu.Items.Add(clipboard);
        var quick=new MenuItem { Header="一般コマンドを即時送信", IsCheckable=true, IsChecked=prefs.Quick };
        quick.Click+=(_,_)=>{ prefs.Quick=quick.IsChecked; UpdatePreview(); Save(); };
        menu.Items.Add(quick);
        foreach (bool overlay in new[]{true,false}) {
            var item=new MenuItem { Header=overlay ? "オーバーレイの開閉" : "KF2 簡易コンソール（TypeKey）" };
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
            Note(entry.Destination+" 用にコピーしました。");
        }
        catch (System.Runtime.InteropServices.ExternalException) { Status.Text="クリップボードを使用できません。"; }
    }
    async void Submit(object sender, RoutedEventArgs e)
    {
        if (busy || selected==null || !Send.IsEnabled) return;
        if (!Game.IsGame(target)) target=Game.Find();
        if (target==0) { Status.Text="KF2 を前面にして開き直すか、コピーを使ってください。"; return; }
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
        } finally { busy=false; Watch(); }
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
