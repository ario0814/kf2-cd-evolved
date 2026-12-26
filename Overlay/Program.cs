using System;
using System.IO;
using System.Collections.Generic;
using System.Text.Json;
using System.Linq;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using static CDOverlay.L;

namespace CDOverlay;

public partial class Panel
{
    [STAThread]
    public static int Main(string[] args)
    {
        var app = new Application();
        if (args.Contains("--test")) {
            string report=Path.Combine(AppContext.BaseDirectory,"test.txt");
            try {
                // Every language is tried, so that one run lists all the texts to shorten.
                var failures=new List<string>();
                foreach (string language in L.Languages) {
                    try {
                        L.Use(language);
                        new Panel(true).Regressions();
                        new Panel(true).Test(true);
                        new Panel(true).Test(false);
                        new Panel(true).LanguageTest();
                    } catch (Exception e) { failures.Add(language+": "+e); }
                }
                if (failures.Count>0) throw new Exception(string.Join("\n",failures));
                File.WriteAllText(report,"PASS in "+string.Join(", ",L.Languages)+": every text in every language, texts fit their frames, same Enter rules in every language, say in F3 and Talk key, Japanese input off while typing, settings from older versions, admin changes stay manual, renamed commands, argument suggestions, chat/console routing, chat key mapping, desktop mini fallback, game/desktop transitions, presets, code comparison/splitting, cycle data, history, shortcuts, admin drafts, mini window styles and corners, native window, Win32 input layout, target gate, catalog, permissions, validation, command composition, search, UI render");
                return 0;
            } catch (Exception e) { File.WriteAllText(report,e.ToString()); return 1; }
        }
        L.Use(L.Pick(Preferences.Read().Language));
        using var mutex=new Mutex(true,@"Local\CDEvolvedOverlay",out bool first);
        if (!first) { MessageBox.Show(T("window.running"),"CD Overlay"); return 0; }
        var panel=new Panel();
        app.MainWindow=panel;
        app.ShutdownMode=ShutdownMode.OnMainWindowClose;
        app.Startup+=(_,_)=>panel.StartOverlay(args.Contains("--mini"));
        return app.Run();
    }

    // Reports every failure at once, so a catalog update shows all that it broke.
    // Uses made-up preferences only; nothing is sent to the game.
    void Regressions()
    {
        var failed=new List<string>();
        void Check(bool condition,string label) { if (!condition) failed.Add(label); }
        Command Get(string id) => catalog.Single(c=>c.Id==id);

        // The server lets anyone ask, but only an admin change (CD_ChatCommander.uc).
        foreach (bool talk in new[]{false,true}) {
        var quick=new Preferences { Quick=true, UseTalk=talk };
        foreach (var (id,change) in new[]{ ("cdschedule","off"), ("cdschedule","add sat,sun 20:00 23:00 hard"),
            ("cdtemplate","default roguelite"), ("cdtemplate","publish chaos"), ("cdfeature","badges off"),
            ("cdhold","clear"), ("cdrules","all"), ("cdmuc","5"), ("cdaoc","true") }) {
            Check(!Get(id).Plan(change,quick).AutoEnter,$"auto enter on admin change: {id} {change}, talk {talk}");
            Check(Get(id).Plan("",quick).AutoEnter,"query stays quick: "+id);
            Check(Get(id).InAdmin,"missing from admin list: "+id);
        }
        // Enter must depend on the command only, never on the way it is typed.
        foreach (var c in catalog) foreach (string args in new[]{"","change"})
            Check(c.Plan(args,quick).AutoEnter==(!c.Console && !c.Manual(args)),$"auto enter rule: {c.Id} {args}, talk {talk}");
        }

        // Files from before the choice existed move to F3, which also works in the lobby.
        foreach (string old in new[]{
            """{"Stars":[],"Quick":false,"BarKey":3,"OpenKey":10}""",
            """{"Stars":["cdmm"],"Quick":true,"ChatKey":"U","BarKey":6,"OpenKey":9,"Shortcuts":{"1":{"Name":"!cdmm","Args":"40"}}}"""}) {
            var moved=Preferences.Parse(old);
            Check(moved is { UseTalk:false } && Get("cdinfo").Plan("",moved).Text=="say !cdinfo" &&
                Get("cdinfo").Plan("",moved).OpenKey==111+moved.BarKey,"old settings use say");
        }
        var kept=Preferences.Parse("""{"Stars":["cdmm"],"Quick":true,"ChatKey":"U","BarKey":6,"OpenKey":9,"Shortcuts":{"1":{"Name":"!cdmm","Args":"40"}}}""")!;
        Check(kept is { Quick:true, ChatKey:"U", BarKey:6, OpenKey:9 } && kept.Stars.Contains("cdmm") && kept.Shortcuts[1].Args=="40","old settings kept");
        kept.UseTalk=true;
        kept=Preferences.Parse(JsonSerializer.Serialize(kept))!;
        Check(kept.UseTalk && Get("cdinfo").Plan("",kept)==new EntryPlan(0x55,T("route.talk","U"),"!cdinfo",true),"chosen Talk key survives a restart");
        Check(Preferences.Parse("""{"Stars":[],"BarKey":10,"OpenKey":10}""")==null,"reject a shared key");

        // Lines and stars saved before a command got a new main name.
        prefs.Quick=false;
        foreach (string old in new[]{"!cdwelcome","!cdwc","!CDWELCOME","!cdw"})
            Check(Stage(new(old,"")) && selected?.Id=="cdw" && Preview.Text=="say !cdw","recall "+old);
        Check(Stage(new("!cdmaxmonsters","40")) && selected?.Id=="cdmm" && Preview.Text=="say !cdmm 40","recall setting alias");
        Check(Stage(new("!notlisted","x")) && selected?.Id=="custom" && Preview.Text=="say !notlisted x","recall unlisted");
        Check(!Stage(new("NotListed","")),"reject unknown console line");
        var saved=JsonSerializer.Deserialize<Preferences>("""
            {"Stars":["cdwelcome","cdmm","gone"],
             "Shortcuts":{"1":{"Name":"!cdwelcome","Args":""},"2":{"Name":"!notlisted","Args":"x"},"3":{"Name":"Admin SetWave","Args":"5"}},
             "History":[{"Name":"!cdw","Args":""},{"Name":"!cdmm","Args":"40"},{"Name":"!cdwelcome","Args":""}]}
            """)!;
        for (int pass=1; pass<=2; pass++) {
            saved.Upgrade(catalog);
            Check(saved.Stars.SetEquals(["cdw","cdmm","gone"]),"star ids, pass "+pass);
            Check(saved.Shortcuts[1]==new SavedLine("!cdw","") && saved.Shortcuts[2]==new SavedLine("!notlisted","x")
                && saved.Shortcuts[3]==new SavedLine("Admin SetWave","5"),"shortcut names, pass "+pass);
            Check(saved.History.SequenceEqual([new("!cdw",""),new("!cdmm","40")]),"history names, pass "+pass);
        }

        // Suggestions must be values the server takes, not the words that stand for them.
        string[] placeholders=["profile","template","string","zeds","waveX","wsfX","reason...","0-60"];
        foreach (var c in catalog)
            foreach (var word in c.Choices.SelectMany(x=>x).Intersect(placeholders)) Check(false,$"placeholder offered: {c.Id} {word}");
        Check(Get("cdtrain").Choices[0].Contains("wave") && !Get("cdpractice").Choices[0].Contains("wave"),"wave suggestion");
        Check(Get("cdtemplate").Choices[1].Contains("wave") && Get("cdtemplate").Choices[1].Contains("chaos+hardcore"),"template suggestions");

        // Japanese input: off before the first character, back to what it was at the end, whatever happens.
        // on: state at the start (null = no answer). stuck: it stays on. reopens: it comes back with the input field.
        (string Log,bool Stopped) Type(bool? on,bool stuck=false,bool reopens=false,bool fails=false)
        {
            var log=new List<string>();
            bool stopped=false;
            try {
                Game.WithoutIme(()=>on, value=>{ log.Add(value ? "on" : "off"); if (!stuck) on=value; }, checkOff=>{
                    log.Add("open");
                    if (reopens) on=true;
                    checkOff();
                    log.Add("text");
                    if (fails) throw new InvalidOperationException("focus lost");
                    return System.Threading.Tasks.Task.CompletedTask;
                },0).GetAwaiter().GetResult();
            } catch (InvalidOperationException) { stopped=true; }
            return (string.Join(" ",log),stopped);
        }
        void Typing(string label,(string Log,bool Stopped) result,string log,bool stopped) =>
            Check(result==(log,stopped),$"Japanese input, {label}: {result}");
        Typing("off already",Type(false),"open text",false);
        Typing("on",Type(true),"off open text on",false);
        Typing("no answer",Type(null),"",true);
        Typing("cannot turn off",Type(true,stuck:true),"off on",true);
        Typing("comes back with the field",Type(true,reopens:true),"off open on",true);
        Typing("typing stops halfway",Type(true,fails:true),"off open text on",true);
        Typing("off, typing stops halfway",Type(false,fails:true),"open text",true);
        Check(new Game.Ime(0).IsOn()==false,"no IME counts as off");
        Check(new Game.Ime(new System.Windows.Interop.WindowInteropHelper(this).EnsureHandle()).IsOn()!=null,"reads the state of a real window");

        if (failed.Count>0) throw new Exception("Regressions:\n"+string.Join("\n",failed));
    }

    void Test(bool talk)
    {
        void Check(bool condition,string label) { if (!condition) throw new Exception(label); }
        Command Get(string id) => catalog.Single(c=>c.Id==id);
        Check(VersionText.Text.StartsWith("v"+version.ToString(3)) && version>new Version(0,0,0,0) && version!=new Version(1,0,0,0),"version shown");
        prefs.UseTalk=talk;
        string say=talk ? "" : "say ";
        Check(Game.ValidLayout,"Win32 input alignment");
        var hwnd=new System.Windows.Interop.WindowInteropHelper(this).EnsureHandle();
        Check(hwnd!=0 && !Game.IsGame(hwnd),"window and target gate");
        var badge=new MiniWindow();
        new System.Windows.Interop.WindowInteropHelper(badge).EnsureHandle();
        Check(badge.PassiveMode && !badge.ShowActivated && !badge.ShowInTaskbar && !badge.IsHitTestVisible,"mini focus and clicks");
        Check(MiniWindow.Offset(1920,1080,94,32,0)==(16,16),"top left");
        Check(MiniWindow.Offset(1920,1080,94,32,1)==(1810,16),"top right");
        Check(MiniWindow.Offset(1920,1080,94,32,2)==(16,1032),"bottom left");
        Check(MiniWindow.Offset(1920,1080,94,32,3)==(1810,1032),"bottom right");
        badge.SetLabel(10,true);
        Render("mini",badge);
        // Exercise Show/Hide over our own hidden test window with a fully transparent badge.
        var invisible=new Preferences { MiniOpacity=0 };
        badge.Sync(hwnd,invisible,true);
        Check(badge.IsVisible && badge.PassiveMode && Game.GetForegroundWindow()!=new System.Windows.Interop.WindowInteropHelper(badge).Handle,
            "mini show without taking focus");
        badge.Sync(0,invisible,true);
        Check(!badge.IsVisible,"auto mini hidden on switch");
        // A manual minimize must keep a visible, clickable native window even with no game.
        badge.Sync(0,invisible,false,hwnd);
        Check(badge.IsVisible && badge.OnScreen && !badge.PassiveMode && badge.IsHitTestVisible
            && badge.KeyLabel.Text==T("window.open"),"desktop fallback");
        Render("desktop-mini",badge);
        badge.Sync(hwnd,invisible,true,hwnd);
        Check(badge.OnScreen && badge.PassiveMode && !badge.IsHitTestVisible && badge.KeyLabel.Text=="F10","pass through when playing");
        badge.Sync(0,invisible,false,hwnd);
        Check(badge.OnScreen && !badge.PassiveMode && badge.IsHitTestVisible,"return to desktop");
        invisible.Mini=false;
        badge.Sync(hwnd,invisible,true);
        Check(!badge.IsVisible,"mini disabled");
        badge.Close();
        handle=hwnd;
        prefs.MiniOpacity=0;
        desktopMini=true;
        SyncMini(0);
        Check(mini.Value.OnScreen && mini.Value.IsHitTestVisible,"panel manual minimize without game");
        mini.Value.Close();
        prefs.MiniOpacity=75;
        var strokes=Game.MapText(hwnd,"!cdinfo");
        Check(strokes.Length==7 && strokes[1].Key=='C' && strokes[6].Key=='O',"chat keystrokes");
        ushort chatKey=(ushort)(talk ? 0x54 : 0x72);
        Check(Get("cdinfo").Plan("",prefs)==new EntryPlan(chatKey,talk ? T("route.talk","T") : T("route.console",3),say+"!cdinfo",false),"chat key and text");
        Check(Get("cdst").Plan("",prefs).OpenKey==chatKey && Get("cdam").Plan("",prefs).OpenKey==chatKey,"admin chat commands");
        Check(Get("AdminLogin").Plan("",prefs)==new EntryPlan(0x72,T("route.console",3),"AdminLogin ",false),"F3 and console text");
        var rebound=new Preferences { ChatKey="U", BarKey=6, Quick=true, UseTalk=talk };
        foreach (var command in catalog) {
            var plan=command.Plan("",rebound);
            Check(plan.OpenKey==(command.Console || !talk ? 0x75 : 0x55) &&
                plan.Text==(command.Console ? "" : say)+command.Line(""),"route "+command.Name);
            Check(!command.Console || !plan.AutoEnter,"manual console");
            Check(command.Console!=plan.Text.StartsWith(say+"!"),"command prefix "+command.Name);
        }
        Check(catalog.Length>=130,"catalog");
        Check(Get("ImAdmin").Plan("",prefs).Text=="ImAdmin" && Get("ImAdmin").Manual(""),"CD console");
        Check(Get("AddAuthorityInfo").Validate("STEAM_0:1:123 3")==""
            && Get("AddAuthorityInfo").Validate("STEAM_0:1:123 9")!="","level");
        Check(Get("Admin SetWave").Plan("4",prefs).Text=="Admin SetWave 4" &&
            Get("Admin SetWave").Validate("0")!="","wave");
        Check(Get("cdmm").Plan("40",prefs).Text==say+"!cdmm 40","setting");
        Check(Get("cdsc").Choices[0].Contains("tier:A"),"cycles");
        Check(Command.Normalize("　ｔｅｓｔ　１ ")=="test 1","fullwidth");
        Check(Get("cdfeature").Manual("badges off") && Get("cdhold").Manual("clear"),"conditional");
        Check(Get("AdminLogin").Validate("abc")!="" && Get("AdminLogin").Plan("",prefs).Text=="AdminLogin ","login");
        Check(Get("Kick").Plan("John",prefs).Text=="Kick John","console");
        Check(Get("cdinfo").Validate("boss|exit")!="" && Get("Admin").Validate("a\nb")!="" &&
            Get("Admin").Validate("AdminLogin abc")!="" && Get("cdinfo").Validate(new string('a',128))!="","invalid");
        foreach (var c in catalog) {
            ShowDetails(c);
            Check(!c.Admin || c.Manual(""),"admin auto "+c.Id);
            Check(!c.Conditional || c.Manual("change"),"conditional auto "+c.Id);
            Check(Preview.Text==c.Plan("",prefs).Text,"preview "+c.Id);
        }
        Choose("info");
        Search.Text=Get("cdversion").Texts[L.Language].Summary;
        Check(selected?.Id=="cdversion","search by description");
        Choose("settings");
        Search.Text="!cdmaxmonsters";
        Check(selected?.Id=="cdmm","alias");
        Args.Text="４８";
        Check(Preview.Text==say+"!cdmm 48","preview");
        Choose("admin");
        Check(Results.Items.Count>=30,"admin tab");
        Search.Text="cdfeature";
        SetArg("badges",0); SetArg("off",1);
        Check(Preview.Text==say+"!cdfeature badges off" && Send.IsEnabled,"multiple arguments");
        Connection.Text=T("game.found");
        Connection.Foreground=Mint;
        Keys.Text=T("keys.commands",10);
        Search.Clear();
        Results.SelectedItem=Get("cdfeature");
        SetArg("badges",0); SetArg("off",1);
        Render("admin");
        Choose("all");
        Search.Text="！ｃｄｍｍ　４０";
        Check(Preview.Text==say+"!cdmm 40","inline");
        Search.Text="!cdft scoreboard off";
        Check(Preview.Text==say+"!cdfeature scoreboard off","inline alias");
        Search.Text="!custom ";
        Check(Preview.Text==say+"!custom","custom without arguments");
        Search.Text="!custom arg";
        Check(Preview.Text==say+"!custom arg" && selected!.Manual("arg"),"manual custom");
        Choose("all");
        Render("home");
        Keys.Text=T("keys.page",10);
        CodeText.Text="!cdload cde1/maxmonsters=44/tt=60";
        FieldMM.Text="42";
        Check(TryCode(out var converted) && converted=="cde1/tt=60/mm=42","alias edit");
        var standard="cde1/sc=ts_mig_v2/mm=40/wsf=12/sp=0.8/cs=8";
        var withExtra=standard+"/ap=true";
        var other=codes.Parse("!cdload cde1/maxmonsters=32/cs=6/wsf=12");
        Check(other["mm"]=="32" && Codes.Compare(other,codes.Parse(standard)).Length==4,"compare aliases");
        foreach (var bad in new[]{"mm=","mm=32/mm=35","cde1/mm=32|quit","xx=34","cde1"}) {
            try { codes.Parse(bad); throw new Exception("accepted "+bad); } catch (FormatException) { }
        }
        var longCode="cde1/"+string.Join("/",Enumerable.Range(0,22).Select(i=>"aa"+i+"=true"));
        var pieces=CodeParts(longCode).ToList();
        Check(pieces.Count==2 && pieces.All(s=>Get("cdload").Validate(s)=="") &&
            pieces[0]+pieces[1][4..]==longCode,"split");
        Navigate(Presets);
        prefs.Presets["練習用"]="cde1/sc=ts_mig_v2/mm=32/wsf=12/sp=1/cs=6/ap=true";
        prefs.Presets["週末の固定メンバー"]=withExtra;
        RefreshPresets("週末の固定メンバー");
        CompareFrom.SelectedItem="練習用";
        Check(FieldMM.Text=="40" && FieldSC.Text=="ts_mig_v2" && Difference.Text.Contains("32"),"read preset");
        FieldMM.Text="48";
        Check(TryCode(out var revised) && codes.Parse(revised)["ap"]=="true" && codes.Parse(revised)["mm"]=="48","edit preset");
        Render("presets");
        ApplyCode(this,new());
        Check(selected?.Id=="cdload" && Arguments==revised && !Auto,"load preset");
        Check(cycles.Length>=229 && cycles.All(x=>x.Waves.Sum()==x.Large && x.Large==x.Sc+x.Fp+x.Qp),"cycle data");
        Navigate(Cycles);
        LengthFilter.SelectedIndex=3;
        Tier.SelectedIndex=2;
        MinLarge.Text="450";
        MaxLarge.Text="450";
        CycleQuery.Text="TS_MIG";
        Check(CycleList.SelectedItem is Cycle {Name:"ts_mig_v2", Tier:"A", Large:450},"cycle filter");
        MinLarge.Text="451";
        Check(CycleList.Items.Count==0,"range");
        ClearCycles(this,new());
        Check(CycleList.Items.Count>=79,"all cycles");
        CycleList.SelectedItem=cycles.Single(x=>x.Name=="ts_mig_v2" && x.Waves.Length==10);
        CycleList.ScrollIntoView(CycleList.SelectedItem);
        Render("cycles");
        UseCycle(new Button {Tag="cdsc"},new());
        Check(selected?.Id=="cdsc" && Arguments=="ts_mig_v2","cycle to command");
        for (int i=1;i<=33;i++) prefs.Remember(new("!cdmm",i.ToString()));
        Check(prefs.History.Count==30 && prefs.History.Last().Args=="4","history cap");
        prefs.History.Clear();
        foreach (string name in new[]{"AdminLogin","Admin","!cdreport"}) prefs.Remember(new(name,"hidden"));
        Check(prefs.History.Count==0,"privacy");
        prefs.KeepHistory=false;
        prefs.Remember(new("!cdinfo","boss"));
        Check(prefs.History.Count==0,"history disabled");
        prefs.KeepHistory=true;
        prefs.Remember(new("!cdmm","40"));
        prefs.Remember(new("!cdsc","ts_mig_v2"));
        prefs.Remember(new("!cdinfo","full"));
        prefs.Remember(new("!cdinfo","full"));
        prefs.Shortcuts[1]=prefs.History[0];
        prefs.Shortcuts[2]=new("Admin SetWave","5");
        var copy=JsonSerializer.Deserialize<Preferences>(JsonSerializer.Serialize(prefs))!;
        Check(copy.History.Count==3 && copy.Presets.Count==2 && copy.Shortcuts[1].Args=="full","persistence");
        Navigate(Recent);
        Render("recent");
        Reuse(new Button {Tag="history"},new());
        Check(selected?.Id=="cdinfo" && Arguments=="full","history reuse");
        prefs.Quick=true;
        Check(Stage(copy.Shortcuts[2]) && Arguments=="5" && selected?.Id=="Admin SetWave" && !Auto,"admin shortcut");
        Check(Stage(new("!custom","test")) && !Auto && Arguments=="test","custom shortcut");
        Navigate(Admin);
        RestoreNumber.Text="1";
        WaveNumber.Text="5";
        Render("manage");
        AdminAction(new Button {Tag="cdrestore"},new());
        Check(Preview.Text==say+"!cdrestore 1" && !Auto,"admin restore");
        AdminAction(new Button {Tag="cdst"},new());
        Check(Preview.Text==say+"!cdst" && !Auto,"admin skip");
        AdminAction(new Button {Tag="Admin SetWave"},new());
        Check(Preview.Text=="Admin SetWave 5" && !Auto,"admin wave");
        handle=hwnd;
        RegisterSlots(true);
        try {
            Check(prefs.Shortcuts.Keys.All(k=>registeredSlots.Contains(k) || conflicts.Contains(k)),"hotkey registration");
            Check(registeredSlots.Count+conflicts.Count==2,"only assigned keys");
        } finally { RegisterSlots(false); }
        Check(registeredSlots.Count==0 && conflicts.Count==0,"hotkey cleanup");
    }
    // What one language must have, and what must not depend on it. Leaves the language as it was.
    void LanguageTest()
    {
        string start=L.Language;
        var failed=new List<string>();
        void Check(bool condition,string label) { if (!condition) failed.Add(start+": "+label); }
        // catalog.cjs checks texts.json; this checks what reached the app.
        foreach (var c in catalog) foreach (string l in L.Languages) {
            var text=c.Texts.GetValueOrDefault(l);
            Check(text is { Hints: not null } && text.Summary!="" && text.Help!="",$"text of {c.Id}, {l}");
            Check(l=="ja" || text==null || !(text.Summary+text.Help+string.Concat(text.Hints ?? [])).Any(ch=>ch is >='\u3041' and <='\u30fa' || !l.StartsWith("zh") && ch is >='\u3400' and <='\u9fff'),$"Japanese in {c.Id}, {l}");
        }
        // Enter, the key and the typed text, in every language and with every choice of the way in.
        foreach (var c in catalog) foreach (string args in new[]{"","change"}) foreach (bool quick in new[]{false,true}) foreach (bool talk in new[]{false,true}) {
            var with=new Preferences { Quick=quick, UseTalk=talk };
            var plans=L.Languages.Select(l=>{ L.Use(l); var p=c.Plan(args,with); return (p.OpenKey,p.Text,p.AutoEnter,Manual:c.Manual(args),Valid:c.Validate(args)==""); }).Distinct().Count();
            Check(plans==1,$"depends on the language: {c.Id} {args}");
        }
        Check(catalog.Count(c=>c.Category=="settings")>=50 && catalog.Where(c=>c.Category=="settings").All(c=>c.Manual("1") && !c.Manual("")),"settings confirm by hand");
        Check(!new Preferences().Quick,"sending at once starts off");

        // The choice: saved, else Windows, else English. Older files have none.
        string By(string culture,string? saved=null) => L.Pick(saved,System.Globalization.CultureInfo.GetCultureInfo(culture));
        Check(By("ja-JP")=="ja" && By("en-US")=="en" && By("fr-CA")=="fr" && By("pl-PL")=="pl" && By("sv-SE")=="en" && By("zh-HK")=="zh-TW" && By("pt-PT")=="pt-BR" && By("ja-JP","en")=="en" && By("en-US","ja")=="ja","first language");
        Check(Preferences.Parse("""{"Stars":[],"BarKey":3,"OpenKey":10}""") is { Language:null },"file without a language");
        Check(Preferences.Parse("""{"Stars":[],"BarKey":3,"OpenKey":10,"Language":"xx"}""") is { Language:null },"unknown language");
        Check(Preferences.Parse(JsonSerializer.Serialize(new Preferences { Language="en" })) is { Language:"en" },"language saved");

        // Switching keeps the command and its values, also for a name that is not in the list.
        foreach (string line in new[]{"!cdmm 40","!custom abc"}) {
            Choose("all");
            Search.Text=line;
            string before=Preview.Text;
            foreach (string l in L.Languages.Append(start)) {
                SetLanguage(l);
                Check(Preview.Text==before && Copy.IsEnabled,$"{line} after switching to {l}: {Preview.Text}");
                Check(((Button)Navigation.Children[0]).Content as string==T("nav.commands") && ((Button)Tabs.Children[0]).Content as string==T("category.all")
                    && Send.Content as string==T("send.type",T("route.console",3)),"screen follows the language "+l);
            }
        }
        Choose("all");
        Search.Text="!cdinfo";
        Check(selected?.Id=="cdinfo","command name");
        Search.Text=start=="ja" ? "leaderboard for the current" : "リーダーボード";
        Check(Results.Items.Count==0,"found by a word of another language");
        Search.Clear();

        // The check itself has to notice a cut text.
        Connection.Text=T("game.missing");
        Keys.Text=T("keys.commands",12);
        Copy.Content=new string('W',30);
        Check(Cut().Any(),"cut text not noticed");
        Copy.SetBinding(ContentControl.ContentProperty,L.Bind("detail.copy"));
        void Fits(string label) { foreach (string text in Cut()) Check(false,$"cut on {label}: {text}"); }
        foreach (bool talk in new[]{false,true}) foreach (bool quick in new[]{false,true}) {
            (prefs.UseTalk,prefs.Quick)=(talk,quick);
            foreach (var c in catalog) {
                Results.SelectedItem=c;
                Results.ScrollIntoView(c);
                Fits(c.Name);
            }
        }
        (prefs.UseTalk,prefs.Quick)=(false,false);
        Choose("stars");
        Fits("empty favorites");
        CodeText.Text="cde1/sc=ts_mig_v2/mm=40/wsf=12/sp=0.8/cs=8";
        foreach (bool shown in new[]{true,false}) {
            prefs.Mini=shown;
            UpdateMiniButton();
            foreach (int page in Enumerable.Range(0,pages.Length)) {
                Navigate(page);
                Keys.Text=page==Commands ? T("keys.commands",12) : T("keys.page",12);
                Fits("page "+page);
            }
        }
        Navigate(Cycles);
        Keys.Text=T("keys.page",12);
        foreach (int i in Enumerable.Range(0,LengthFilter.Items.Count)) {
            LengthFilter.SelectedIndex=i;
            foreach (var row in CycleList.Items.Cast<Cycle>().OrderByDescending(c=>c.Name.Length).Take(3)
                .Concat(CycleList.Items.Cast<Cycle>().Where(c=>!c.InCatalog).Take(2)).ToArray()) {
                CycleList.SelectedItem=row;
                Fits("cycle "+row.Name);
            }
        }
        // Messages can appear next to the longest key help.
        Navigate(Commands);
        Keys.Text=T("keys.commands",12);
        foreach (string key in L.Keys.Where(k=>k.Split('.')[0] is "check" or "error" or "stage" or "bind" or "code" or "window" or "status"
            && !k.EndsWith(".tip") && !k.EndsWith(".ask"))) {
            Note(T(key,"!cdmaxmonsters","F12","x"));
            Fits("message "+key);
        }
        var badge=new MiniWindow();
        foreach (var (free,desktop) in new[]{(true,true),(false,false),(true,false)}) {
            badge.SetLabel(12,free,desktop);
            foreach (string text in Cut(badge)) Check(false,"cut on the badge: "+text);
        }
        badge.Close();
        L.Use(start);
        if (failed.Count>0) throw new Exception("Language:\n"+string.Join("\n",failed.Distinct()));
    }
    // Texts that do not fit. Scrolling areas may go on below; a shortened text counts as cut,
    // except names the player or the server chose, and the preview.
    IEnumerable<string> Cut(Window? source=null)
    {
        source??=this;
        var root=Arrange(source);
        foreach (var text in Shown(root).Where(t=>t.Text!="")) {
            bool cut=System.Windows.Controls.Primitives.LayoutInformation.GetLayoutClip(text)!=null, rows=false;
            if (text.TextTrimming!=TextTrimming.None && text!=Preview && !Shown(CycleList).Contains(text)) {
                var whole=new TextBlock { Text=text.Text, FontFamily=text.FontFamily, FontSize=text.FontSize, FontWeight=text.FontWeight, TextWrapping=text.TextWrapping };
                whole.Measure(new Size(text.TextWrapping==TextWrapping.NoWrap ? double.PositiveInfinity : text.ActualWidth,double.PositiveInfinity));
                cut|=whole.DesiredSize.Width>text.ActualWidth+1 || whole.DesiredSize.Height>text.MaxHeight+1;
            }
            for (DependencyObject? up=VisualTreeHelper.GetParent(text); up is FrameworkElement frame && !cut; up=frame==root ? null : VisualTreeHelper.GetParent(up)) {
                var area=text.TransformToAncestor(frame).TransformBounds(new Rect(text.RenderSize));
                cut=area.Left<-1 || area.Right>frame.ActualWidth+1;
                if (frame is ScrollContentPresenter) break;
                rows|=frame is VirtualizingStackPanel;   // the rows of a list scroll
                cut|=!rows && (area.Top<-1 || area.Bottom>frame.ActualHeight+1);
            }
            if (cut) yield return text.Text;
        }
    }
    static IEnumerable<TextBlock> Shown(DependencyObject parent)
    {
        if (parent is UIElement { Visibility: not Visibility.Visible }) yield break;
        if (parent is TextBlock text) yield return text;
        for (int i=0;i<VisualTreeHelper.GetChildrenCount(parent);i++)
            foreach (var inner in Shown(VisualTreeHelper.GetChild(parent,i))) yield return inner;
    }
    static FrameworkElement Arrange(Window source)
    {
        double width=source.Width, height=source.Height;
        var root=(FrameworkElement)source.Content;
        root.Measure(new Size(width,height));
        root.Arrange(new Rect(0,0,width,height));
        root.UpdateLayout();
        return root;
    }
    void Render(string name, Window? source=null)
    {
        source??=this;
        double width=source.Width, height=source.Height;
        var root=Arrange(source);
        if (L.Language!="ja") name+="-"+L.Language;
        var bmp=new RenderTargetBitmap((int)width,(int)height,96,96,PixelFormats.Pbgra32);
        bmp.Render(root);
        var encoder=new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(bmp));
        using var file=File.Create(Path.Combine(AppContext.BaseDirectory,name+".png"));
        encoder.Save(file);
    }
}
