using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;

namespace CDOverlay;

public partial class Panel
{
    sealed record Slot(int Digit, string Label);
    readonly HashSet<int> registeredSlots=new();
    readonly HashSet<int> conflicts=new();
    const int SlotBase=100;
    static readonly int[] digits=[1,2,3,4,5,6,7,8,9,0];

    void RegisterSlots(bool enabled)
    {
        foreach (var digit in digits) {
            if (enabled && prefs.Shortcuts.ContainsKey(digit)) {
                if (registeredSlots.Contains(digit) || conflicts.Contains(digit)) continue;
                if (Game.RegisterHotKey(handle,SlotBase+digit,0x4002,(uint)(0x30+digit)))
                    registeredSlots.Add(digit);
                else conflicts.Add(digit);
            } else {
                if (registeredSlots.Remove(digit)) Game.UnregisterHotKey(handle,SlotBase+digit);
                conflicts.Remove(digit);
            }
        }
    }
    void RunShortcut(int digit)
    {
        if (!registeredSlots.Contains(digit) || !prefs.Shortcuts.TryGetValue(digit,out var saved) || !saved.CanSave) return;
        nint fg=Game.GetForegroundWindow();
        bool playing=Game.IsGame(fg);
        if (!playing && fg!=handle) return;
        if (playing) target=fg;
        if (!Stage(saved)) { if (playing) Reveal(); return; }
        // In the editor Ctrl+number recalls a draft. Only KF2 can receive input.
        if (playing && Game.GetForegroundWindow()==fg) Submit(this,new());
    }
    void BindMenu(object sender,RoutedEventArgs e)
    {
        if (selected==null || !Copy.IsEnabled) { Note("引数を確認してください。"); return; }
        var line=new SavedLine(selected.Name,Arguments);
        if (!line.CanSave) { Note("認証・任意の Admin 命令・通報などは保存対象外です。"); return; }
        var menu=new ContextMenu { PlacementTarget=(Button)sender };
        foreach (int digit in digits) {
            string current=prefs.Shortcuts.GetValueOrDefault(digit)?.Display??"未登録";
            var item=new MenuItem { Header=new TextBlock { Text=$"Ctrl + {digit}     {current}", MaxWidth=465,TextTrimming=TextTrimming.CharacterEllipsis } };
            item.Click+=(_,_)=>{
                if (prefs.Shortcuts.TryGetValue(digit,out var old) && old!=line &&
                    !Confirm($"Ctrl + {digit} を「{old.Display}」から「{line.Display}」に変更しますか？")) return;
                prefs.Shortcuts[digit]=line;
                conflicts.Remove(digit);
                RegisterSlots(true);
                Note(conflicts.Contains(digit) ? $"Ctrl + {digit} は他のアプリと競合しています。" : $"Ctrl + {digit} に登録しました。");
                Save();
            };
            menu.Items.Add(item);
        }
        menu.IsOpen=true;
    }
    void RefreshRecent()
    {
        HistoryList.ItemsSource=prefs.History.ToArray();
        HistoryList.SelectedIndex=prefs.History.Count>0?0:-1;
        RecordHistory.IsChecked=prefs.KeepHistory;
        Slots.ItemsSource=digits.Select(d=>new Slot(d,$"Ctrl + {d}   {(conflicts.Contains(d)?"競合  ":"")}{prefs.Shortcuts.GetValueOrDefault(d)?.Display??"—"}")).ToArray();
        Slots.SelectedIndex=0;
        Note("Ctrl ＋ 数字  •  KF2 では入力、パネル内では呼び出し。管理操作はゲーム側で確定します。");
    }
    void UseHistory(object sender,MouseButtonEventArgs e)
    {
        if (HistoryList.SelectedItem is SavedLine line) Stage(line);
    }
    void Reuse(object sender,RoutedEventArgs e)
    {
        var line=(string)((Button)sender).Tag=="history" ? HistoryList.SelectedItem as SavedLine :
            Slots.SelectedItem is Slot slot ? prefs.Shortcuts.GetValueOrDefault(slot.Digit) : null;
        if (line!=null) Stage(line);
        else Note("保存済みの行を選んでください。");
    }
    void ClearHistory(object sender,RoutedEventArgs e)
    {
        if (prefs.History.Count==0 || !Confirm("保存された入力履歴をすべて削除しますか？")) return;
        prefs.History.Clear(); RefreshRecent(); Save();
    }
    void ToggleHistory(object sender,RoutedEventArgs e)
    {
        prefs.KeepHistory=RecordHistory.IsChecked==true; Save();
    }
    void Unbind(object sender,RoutedEventArgs e)
    {
        if (Slots.SelectedItem is not Slot slot || !prefs.Shortcuts.Remove(slot.Digit)) return;
        RegisterSlots(true);
        RefreshRecent(); Save();
    }
}
