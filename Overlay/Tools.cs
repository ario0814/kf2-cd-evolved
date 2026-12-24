using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Runtime.InteropServices;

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
        string[] titles=["コマンド","プリセット・設定コード","サイクル","履歴・クイックキー","管理者パネル"];
        foreach (int i in Enumerable.Range(0,titles.Length)) {
            var tab=new Button { Content=titles[i], Padding=new Thickness(17,4,17,4), Margin=new Thickness(0,0,7,0) };
            tab.Click+=(_,_)=>Navigate(i);
            Navigation.Children.Add(tab);
        }
        codes=new Codes(catalog);
        fields=new() { ["sc"]=FieldSC, ["mm"]=FieldMM, ["wsf"]=FieldWSF, ["sp"]=FieldSP, ["cs"]=FieldCS };
        Tier.ItemsSource=new[]{"すべて","S","A","B","C","D"};
        LengthFilter.ItemsSource=new[]{"最長で比較","4 Wave","7 Wave","10 Wave"};
        ClearCycles(this,new());
        ready=true;
        RefreshPresets();
        CompareCodes(this,new());
        FilterCycles(this,new());
        Navigate(Commands);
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
        if (page==Admin) Note("ボタンで内容を準備し、コマンド画面で確認してから KF2 に入力します。");
    }

    void Note(string text) { Status.Text=text; Status.ToolTip=text; }
    bool Stage(SavedLine line)
    {
        var command=Command.Find(catalog,line.Name);
        if (command==null && !System.Text.RegularExpressions.Regex.IsMatch(line.Name,@"^![a-z][a-z0-9_]{0,30}$")) {
            Note("コマンドが見つかりません。"); return false;
        }
        Navigate(Commands);
        Choose("すべて");
        if (command!=null) {
            Results.SelectedItem=command;
            Results.ScrollIntoView(command);
        } else Search.Text=line.Name+" "+line.Args;
        if (selected?.Name!=(command?.Name??line.Name)) { Note("コマンドを確認してください。"); return false; }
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
    void OpenAdminCatalog(object sender,RoutedEventArgs e) { Navigate(Commands); Choose("管理者"); }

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
        if (PresetList.SelectedItem is not string name) { Note("削除するプリセットを選択してください。"); return; }
        if (!Confirm($"「{name}」を削除しますか？")) return;
        prefs.Presets.Remove(name);
        RefreshPresets();
        NewPreset(sender,e);
        Save();
    }
    void SavePreset(object sender,RoutedEventArgs e)
    {
        var name=PresetName.Text.Trim();
        if (name.Length is <1 or >48) { Note("名前は1〜48文字で入力してください。"); return; }
        if (!TryCode(out var value)) return;
        if (prefs.Presets.ContainsKey(name) && !Confirm($"「{name}」を上書きしますか？")) return;
        prefs.Presets[name]=value;
        RefreshPresets(name);
        Note("保存しました  •  "+name);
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
                    throw new FormatException("入力欄に区切り文字 / は使用できません。");
            value=Codes.Build(parsed);
            return true;
        } catch (FormatException error) { Note(error.Message); return false; }
    }
    void CompareCodes(object sender,EventArgs e)
    {
        if (!ready) return;
        if (string.IsNullOrWhiteSpace(CodeText.Text)) {
            Difference.Text="例   cde1/sc=ts_mig_v2/mm=40/wsf=12/sp=0.8/cs=8";
            Note("設定欄または設定コードを入力して、名前を付けて保存できます。"); return;
        }
        try {
            if (fields.Values.Any(box=>box.Text.Contains('/') || box.Text.Contains('／'))) throw new FormatException("各入力欄に / は使えません。");
            var values=codes.Parse(CodeText.Text);
            int count=Codes.Build(values).Length;
            Note($"{values.Count} 項目  •  {count} 文字"+(count>120 ? "  •  適用時に分割を選択" : ""));
            if (CompareFrom.SelectedItem is string name && prefs.Presets.TryGetValue(name,out var other)) {
                var changes=Codes.Compare(codes.Parse(other),values);
                Difference.Text=changes.Length==0 ? "差分はありません。" : string.Join("\n",changes);
            } else Difference.Text="保存済みの比較元を選ぶと、変更点だけを表示します。\n「未指定」は適用時に変更されない項目です。";
        } catch (FormatException ex) { Difference.Text=ex.Message; Note("設定コードの形式を確認してください。"); }
    }
    void PasteCode(object sender,RoutedEventArgs e)
    {
        try {
            string raw=Clipboard.GetText();
            CodeText.Text=Codes.Build(codes.Parse(raw));
            SetFields(codes.Parse(CodeText.Text));
        } catch (FormatException ex) { Note(ex.Message); }
        catch (ExternalException) { Note("クリップボードを開けません。"); }
    }
    void CopyCode(object sender,RoutedEventArgs e)
    {
        if (!TryCode(out var value)) return;
        try { Clipboard.SetText(value); Note("共有用の設定コードをコピーしました。"); }
        catch (ExternalException) { Note("クリップボードを開けません。"); }
    }
    static IEnumerable<string> CodeParts(string value)
    {
        string part="cde1";
        foreach (var entry in value.Split('/').Skip(1)) {
            if (entry.Length>115) throw new FormatException("単一の設定が長すぎます。ゲーム内の設定ページにコードを貼り付けてください。");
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
            Note("128文字を超えるため、各部分を個別に適用してください。");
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
            Note("大型の最小・最大は、最小 ≦ 最大となる 0 以上の整数で指定してください。"); return;
        }
        var length=LengthFilter.SelectedIndex switch { 1=>4,2=>7,3=>10,_=>0 };
        string tier=Tier.SelectedIndex>0 ? (string)Tier.SelectedItem : "";
        string? keep=(CycleList.SelectedItem as Cycle)?.Name;
        var rows=Cycle.Search(cycles,Command.Normalize(CycleQuery.Text),tier,length,min,max).ToArray();
        CycleList.ItemsSource=rows;
        CycleCount.Text=rows.Length+" 件";
        CycleList.SelectedItem=rows.FirstOrDefault(c=>c.Name==keep)??rows.FirstOrDefault();
        if (CycleList.SelectedItem!=null) CycleList.ScrollIntoView(CycleList.SelectedItem);
        PickCycle(this,new());
        Note(length==0 ? "各サイクルの最長 Wave で比較しています。大型数は SC・FP・QP の合計です。" :
            "選択した Wave 数で計算した推定値です。実際の出現数はサーバー設定で変わります。");
    }
    void PickCycle(object sender,EventArgs e)
    {
        var row=CycleList.SelectedItem as Cycle;
        WaveTiles.Children.Clear();
        CycleButtons.IsEnabled=row is { InCatalog:true };
        CycleName.Text=row?.Name??"該当なし";
        CycleSummary.Text=row==null ? "" : $"Tier {row.Tier}   /   {row.Waves.Length} Wave   /   大型 {row.Large}"+(row.InCatalog?"":"   •   本体未登録");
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
            if (!FieldSC.IsEnabled) { Note("貼り付けたコードを修正するか、新規作成してください。"); return; }
            FieldSC.Text=row.Name;
        }
        else Prepare(id,row.Name);
    }
}
