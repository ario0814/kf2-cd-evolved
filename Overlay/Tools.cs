using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Runtime.InteropServices;
using static CDOverlay.L;

namespace CDOverlay;

public partial class Panel
{
    readonly Cycle[] cycles=Cycle.Load();
    Codes codes=null!;
    Dictionary<string,TextBox> fields=null!;
    bool ready,writing;
    readonly Dictionary<string,string> extras=new();
    Grid[] pages=null!;
    const int Commands=0, Presets=1, Cycles=2, Recent=3, Admin=4;
    int currentPage;

    void InitTools()
    {
        pages=[CommandPage,PresetPage,CyclePage,RecentPage,AdminPage];
        string[] titles=["nav.commands","nav.presets","nav.cycles","nav.recent","nav.admin"];
        foreach (int i in Enumerable.Range(0,titles.Length)) {
            var tab=new Button { Padding=new Thickness(17,4,17,4), Margin=new Thickness(0,0,7,0) };
            tab.SetBinding(ContentControl.ContentProperty,Bind(titles[i]));
            tab.Click+=(_,_)=>Navigate(i);
            Navigation.Children.Add(tab);
        }
        codes=new Codes(catalog);
        fields=new() { ["sc"]=FieldSC, ["mm"]=FieldMM, ["wsf"]=FieldWSF, ["sp"]=FieldSP, ["cs"]=FieldCS };
        ListFilters();
        ClearCycles(this,new());
        ready=true;
        RefreshPresets();
        CompareCodes(this,new());
        FilterCycles(this,new());
        Navigate(Commands);
    }
    void ListFilters()
    {
        int tier=Tier.SelectedIndex, length=LengthFilter.SelectedIndex;
        Tier.ItemsSource=new[]{T("category.all"),"S","A","B","C","D"};
        LengthFilter.ItemsSource=new[]{T("cycles.longest"),T("cycles.waves",4),T("cycles.waves",7),T("cycles.waves",10)};
        Tier.SelectedIndex=tier;
        LengthFilter.SelectedIndex=length;
    }
    void Navigate(int page)
    {
        currentPage=page;
        for (int i=0;i<pages.Length;i++) {
            pages[i].Visibility=i==page ? Visibility.Visible : Visibility.Collapsed;
            var b=(Button)Navigation.Children[i];
            b.Background=i==page ? Mint : new SolidColorBrush(Color.FromRgb(31,42,56));
            b.Foreground=i==page ? Brushes.Black : i==Admin ? Brushes.Wheat : Brushes.White;
        }
        if (page==Commands) { if (selected==null) Note(""); else UpdatePreview(); Search.Focus(); }
        if (page==Presets) { CompareCodes(this,new()); PresetName.Focus(); }
        if (page==Cycles) { FilterCycles(this,new()); CycleQuery.Focus(); }
        if (page==Recent) RefreshRecent();
        if (page==Admin) Note(T("admin.note"));
    }

    void Note(string text) { Status.Text=text; Status.ToolTip=text; }
    bool Stage(SavedLine line)
    {
        var command=Command.Find(catalog,line.Name);
        if (command==null && !System.Text.RegularExpressions.Regex.IsMatch(line.Name,@"^![a-z][a-z0-9_]{0,30}$")) {
            Note(T("stage.unknown")); return false;
        }
        Navigate(Commands);
        Choose("all");
        if (command!=null) {
            Results.SelectedItem=command;
            Results.ScrollIntoView(command);
        } else Search.Text=line.Name+" "+line.Args;
        if (selected?.Name!=(command?.Name??line.Name)) { Note(T("stage.check")); return false; }
        Args.Text=line.Args;
        UpdatePreview();
        if (Editor.Visibility==Visibility.Visible) { Args.Focus(); Args.CaretIndex=Args.Text.Length; }
        else Search.Focus();
        return Send.IsEnabled;
    }
    void Prepare(string id,string args="") => Stage(new(catalog.Single(c=>c.Id==id).Name,args));

    void AdminAction(object sender,RoutedEventArgs e)
    {
        var id=(string)((Button)sender).Tag;
        string arg=id switch {
            "Admin SetWave"=>Command.Normalize(WaveNumber.Text),
            "cdrestore"=>Command.Normalize(RestoreNumber.Text),
            _=>""
        };
        var error=catalog.Single(c=>c.Id==id).Validate(arg);
        if (error!="") { Note(error); return; }
        Prepare(id,arg);
    }
    void OpenAdminCatalog(object sender,RoutedEventArgs e) { Navigate(Commands); Choose("admin"); }

    void RefreshPresets(string? name=null)
    {
        var keys=prefs.Presets.Keys.Order().ToArray();
        var compare=CompareFrom.SelectedItem as string;
        PresetList.ItemsSource=keys;
        CompareFrom.ItemsSource=keys;
        CompareFrom.SelectedItem=compare;
        PresetList.SelectedItem=name;
        if (name!=null) PresetList.ScrollIntoView(name);
    }
    void NewPreset(object sender,RoutedEventArgs e)
    {
        PresetList.SelectedIndex=-1;
        PresetName.Clear();
        CodeText.Clear();
        SetFields([]);
        PresetName.Focus();
    }
    void SelectPreset(object sender,SelectionChangedEventArgs e)
    {
        if (PresetList.SelectedItem is not string name) return;
        PresetName.Text=name;
        CodeText.Text=prefs.Presets[name];
        CompareCodes(this,new());
    }
    bool Confirm(string question) => MessageBox.Show(this,question,"CD Evolved",MessageBoxButton.YesNo,
        MessageBoxImage.Question,MessageBoxResult.No)==MessageBoxResult.Yes;
    void DeletePreset(object sender,RoutedEventArgs e)
    {
        if (PresetList.SelectedItem is not string name) { Note(T("presets.which")); return; }
        if (!Confirm(T("presets.delete.ask",name))) return;
        prefs.Presets.Remove(name);
        RefreshPresets();
        NewPreset(sender,e);
        Save();
    }
    void SavePreset(object sender,RoutedEventArgs e)
    {
        var name=PresetName.Text.Trim();
        if (name.Length is <1 or >48) { Note(T("presets.name.bad")); return; }
        if (!TryCode(out var value)) return;
        if (prefs.Presets.ContainsKey(name) && !Confirm(T("presets.replace.ask",name))) return;
        prefs.Presets[name]=value;
        RefreshPresets(name);
        Note(T("presets.done",name));
        Save();
    }
    void SetFields(Dictionary<string,string> values)
    {
        writing=true;
        try {
            extras.Clear();
            foreach (var pair in values.Where(p=>!fields.ContainsKey(p.Key))) extras.Add(pair.Key,pair.Value);
            foreach (var (key,box) in fields) {
                box.IsEnabled=true;
                box.Text=values.GetValueOrDefault(key,"");
            }
        }
        finally { writing=false; }
    }
    void FieldsChanged(object sender,TextChangedEventArgs e)
    {
        if (!ready || writing) return;
        // Preserve entries outside the five fields, including settings copied from the server.
        writing=true;
        try {
            var items=extras.Select(p=>p.Key+"="+p.Value).ToList();
            foreach (var (key,box) in fields) {
                var value=Command.Normalize(box.Text);
                if (value!="") items.Add(key+"="+value);
            }
            CodeText.Text=items.Count==0 ? "" : "cde1/"+string.Join("/",items);
        } finally { writing=false; }
        CompareCodes(this,new());
    }
    void CodeChanged(object sender,TextChangedEventArgs e)
    {
        if (!ready || writing) return;
        try { SetFields(codes.Parse(CodeText.Text)); }
        catch (FormatException) {
            SetFields([]);
            if (!string.IsNullOrWhiteSpace(CodeText.Text))
                foreach (var box in fields.Values) box.IsEnabled=false;
        }
        CompareCodes(this,new());
    }
    bool TryCode(out string value)
    {
        value="";
        try {
            var parsed=codes.Parse(CodeText.Text);
            foreach (var (key,box) in fields)
                if (!Command.Normalize(box.Text).Equals(parsed.GetValueOrDefault(key,""),StringComparison.OrdinalIgnoreCase))
                    throw new FormatException(T("presets.slash"));
            value=Codes.Build(parsed);
            return true;
        } catch (FormatException error) { Note(error.Message); return false; }
    }
    void CompareCodes(object sender,EventArgs e)
    {
        if (!ready) return;
        if (string.IsNullOrWhiteSpace(CodeText.Text)) {
            Difference.Text=T("presets.example","cde1/sc=ts_mig_v2/mm=40/wsf=12/sp=0.8/cs=8");
            Note(T("presets.start")); return;
        }
        try {
            if (fields.Values.Any(box=>box.Text.Contains('/') || box.Text.Contains('／'))) throw new FormatException(T("presets.slash.each"));
            var values=codes.Parse(CodeText.Text);
            int count=Codes.Build(values).Length;
            Note(T("presets.size",values.Count,count)+(count>120 ? T("presets.split") : ""));
            if (CompareFrom.SelectedItem is string name && prefs.Presets.TryGetValue(name,out var other)) {
                var changes=Codes.Compare(codes.Parse(other),values);
                Difference.Text=changes.Length==0 ? T("presets.same") : string.Join("\n",changes);
            } else Difference.Text=T("presets.compare");
        } catch (FormatException ex) { Difference.Text=ex.Message; Note(T("presets.format")); }
    }
    void PasteCode(object sender,RoutedEventArgs e)
    {
        try {
            string raw=Clipboard.GetText();
            CodeText.Text=Codes.Build(codes.Parse(raw));
            SetFields(codes.Parse(CodeText.Text));
        } catch (FormatException ex) { Note(ex.Message); }
        catch (ExternalException) { Note(T("presets.noclipboard")); }
    }
    void CopyCode(object sender,RoutedEventArgs e)
    {
        if (!TryCode(out var value)) return;
        try { Clipboard.SetText(value); Note(T("presets.shared")); }
        catch (ExternalException) { Note(T("presets.noclipboard")); }
    }
    static IEnumerable<string> CodeParts(string value)
    {
        string part="cde1";
        foreach (var entry in value.Split('/').Skip(1)) {
            if (entry.Length>115) throw new FormatException(T("presets.long"));
            if (part.Length+1+entry.Length>120) { yield return part; part="cde1"; }
            part+="/"+entry;
        }
        yield return part;
    }
    void ApplyCode(object sender,RoutedEventArgs e)
    {
        if (!TryCode(out var value)) return;
        try {
            var parts=CodeParts(value).ToArray();
            if (parts.Length==1) { Prepare("cdload",value); return; }
            var menu=new ContextMenu { PlacementTarget=(Button)sender };
            int n=0;
            foreach (string part in parts) {
                var item=new MenuItem { Header=new TextBlock { Text=$"{++n} / {parts.Length}    {part}",MaxWidth=500,TextWrapping=TextWrapping.Wrap } };
                item.Click+=(_,_)=>Prepare("cdload",part);
                menu.Items.Add(item);
            }
            Note(T("presets.parts"));
            menu.IsOpen=true;
        } catch (FormatException ex) { Note(ex.Message); }
    }

    void ClearCycles(object sender,RoutedEventArgs e)
    {
        CycleQuery.Clear(); Tier.SelectedIndex=0; LengthFilter.SelectedIndex=0;
        MinLarge.Clear(); MaxLarge.Clear();
    }
    void FilterCycles(object sender,EventArgs e)
    {
        if (!ready) return;
        int min=0,max=int.MaxValue;
        if ((MinLarge.Text!="" && !int.TryParse(Command.Normalize(MinLarge.Text),out min)) ||
            (MaxLarge.Text!="" && !int.TryParse(Command.Normalize(MaxLarge.Text),out max)) || min<0 || max<min) {
            CycleList.ItemsSource=null; CycleCount.Text="—"; PickCycle(this,new());
            Note(T("cycles.range")); return;
        }
        var length=LengthFilter.SelectedIndex switch { 1=>4,2=>7,3=>10,_=>0 };
        string tier=Tier.SelectedIndex>0 ? (string)Tier.SelectedItem : "";
        string? keep=(CycleList.SelectedItem as Cycle)?.Name;
        var rows=Cycle.Search(cycles,Command.Normalize(CycleQuery.Text),tier,length,min,max).ToArray();
        CycleList.ItemsSource=rows;
        CycleCount.Text=T("list.count",rows.Length);
        CycleList.SelectedItem=rows.FirstOrDefault(c=>c.Name==keep)??rows.FirstOrDefault();
        if (CycleList.SelectedItem!=null) CycleList.ScrollIntoView(CycleList.SelectedItem);
        PickCycle(this,new());
        Note(length==0 ? T("cycles.note.longest") :
            T("cycles.note.length"));
    }
    void PickCycle(object sender,EventArgs e)
    {
        var row=CycleList.SelectedItem as Cycle;
        WaveTiles.Children.Clear();
        CycleButtons.IsEnabled=row is { InCatalog:true };
        CycleName.Text=row?.Name??T("cycles.none");
        CycleSummary.Text=row==null ? "" : T("cycles.summary",row.Tier,row.Waves.Length,row.Large)+(row.InCatalog?"":T("cycles.unlisted"));
        CycleZeds.Text=row==null ? "" : $"SC  {row.Sc}       FP  {row.Fp}       QP  {row.Qp}";
        if (row==null) return;
        for (int i=0;i<row.Waves.Length;i++) {
            WaveTiles.Children.Add(new Border { Margin=new Thickness(0,0,4,4), Background=Background, CornerRadius=new CornerRadius(4),
                Child=new TextBlock { Text=$"W{i+1}\n{row.Waves[i]}", VerticalAlignment=VerticalAlignment.Center,
                    TextAlignment=TextAlignment.Center,FontSize=13,Foreground=row.Waves[i]==row.Waves.Max()?Mint:Foreground }});
        }
    }
    void UseCycle(object sender,RoutedEventArgs e)
    {
        if (CycleList.SelectedItem is not Cycle { InCatalog:true } row) return;
        var id=(string)((Button)sender).Tag;
        if (id=="preset") {
            Navigate(Presets);
            if (!FieldSC.IsEnabled) { Note(T("cycles.fix")); return; }
            FieldSC.Text=row.Name;
        }
        else Prepare(id,row.Name);
    }
}
