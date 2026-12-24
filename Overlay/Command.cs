using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace CDOverlay;

public sealed record Command(string Id, string[] Names, string Summary, string Help,
    string[] Hints, string[][] Choices, string[] Examples, string Category, string Group,
    bool Admin, bool Conditional, bool Console, bool Share)
{
    public string Name => Names[0];
    public string Tag => Console ? Category : Admin ? "管理" : Conditional ? "一部管理" : Group != "" ? Group : Category;
    public string Caption => Summary.TrimEnd('。');
    public bool InAdmin => Admin || Conditional || Id == "cdal";
    public string SearchText => string.Join(" ", Names) + " " + Summary + " " + Group + " " + Help;
    public static Command[] Read() {
        using var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("commands.json")!;
        return JsonSerializer.Deserialize<Command[]>(stream, JsonSerializerOptions.Web)!;
    }

    // By the main name or any alias; the catalog build rejects names used twice.
    public static Command? Find(Command[] catalog,string name) =>
        catalog.FirstOrDefault(c=>c.Names.Contains(name,StringComparer.OrdinalIgnoreCase));

    public static string Normalize(string s) => new string(s.Select(c =>
        c == '\u3000' ? ' ' : c >= '！' && c <= '～' ? (char)(c-0xfee0) : c).ToArray()).Trim();

    public string Validate(string args)
    {
        if ((Name.Length + args.Length + (args.Length > 0 ? 1 : 0)) > 128) return "128 文字以内にしてください。";
        if (args.Any(c => c < 32 || c > 126 || c is '|' or '"'))
            return "半角英数字・記号のみ使用可能です（縦棒と引用符を除く）。";
        if (Id == "AdminLogin" && args.Length != 0) return "パスワードはゲーム側で入力してください。";
        if (Regex.IsMatch(args, @"(?i)\b(?:adminlogin|[a-z]*password)\b")) return "認証情報は入力できません。";
        if (Console && Hints.Length>0 && args.Length==0) return "引数を入力してください。";
        if (Console && Hints.Length==0 && args.Length>0) return "このコマンドには引数を指定できません。";
        if (Id=="AddAuthorityInfo" && !Regex.IsMatch(args, @"^STEAM_0:[01]:[0-9]+ +[0-4]( +\S+)?$"))
            return "STEAM_0:X:番号 とレベル 0〜4 を指定してください。";
        if (Id is "AddCustomStart" or "RemoveCustomStart" && !uint.TryParse(args,out _))
            return "位置の番号を指定してください。";
        if (Id=="Admin SetWave" && (!byte.TryParse(args,out var wave) || wave==0))
            return "1 以上の Wave 番号を指定してください。";
        if (Id=="Admin SolePerksSystem" && !bool.TryParse(args,out _)) return "true / false を指定してください。";
        if (Id=="SetExtraCommand" && !args.Contains(' ')) return "キーと応答を指定してください。";
        if (args.Length == 0 && Id is "cdload" or "cdvote" or "cdreport" or "cdahpf" or "cdsz" or "cdsa" or "cds" or "cdrate" or "cdrestore")
            return "引数を入力してください。";
        if (Id == "cdrestore" && (!int.TryParse(args, out int index) || index < 1))
            return "!cdhistory の番号を入力してください。";
        if (Id == "cdfeature" && args.Length > 0 && !Regex.IsMatch(args, @"(?i)^(all|\w+ (on|off))$"))
            return "機能名と on / off を選択してください。";
        return "";
    }
    public string Line(string args) => Name + (args.Length > 0 || Id == "AdminLogin" ? " " + args : "");
    internal EntryPlan Plan(string args, Preferences prefs)
    {
        // The way in never decides about Enter; only the command does.
        bool enter=!Console && prefs.Quick && !Manual(args);
        return !Console && prefs.UseTalk
            ? new((ushort)prefs.ChatKey[0], $"全体チャット  {prefs.ChatKey}", Line(args), enter)
            : new((ushort)(111+prefs.BarKey), $"コンソール  F{prefs.BarKey}", (Console ? "" : "say ")+Line(args), enter);
    }
    public bool Manual(string args) => Admin || Id=="custom" || (Conditional && args != "") ||
        (Category == "設定" && args != "") || Id is "cdrs" or "cdload" or "cdkz" or "cdahpf" or "cdpractice" or "cdreport" ||
        (Id == "cdweekly" && args != "");
}

readonly record struct EntryPlan(ushort OpenKey, string Destination, string Text, bool AutoEnter);

sealed class Preferences
{
    static readonly string PathName = Path.Combine(Environment.GetFolderPath(
        Environment.SpecialFolder.LocalApplicationData), "CDEvolvedOverlay", "prefs.json");
    public HashSet<string> Stars { get; set; } = new();
    public Dictionary<string,string> Presets { get; set; } = new();
    public Dictionary<int,SavedLine> Shortcuts { get; set; } = new();
    public List<SavedLine> History { get; set; } = new();
    public bool KeepHistory { get; set; } = true;
    public void Remember(SavedLine line)
    {
        if (!KeepHistory || !line.CanSave) return;
        History.Remove(line);
        History.Insert(0,line);
        if (History.Count>30) History.RemoveRange(30,History.Count-30);
    }
    // A command can get a new main name; the old one stays as an alias. Move what was
    // saved under the old name (or id) to the current one. Unknown entries are kept.
    public void Upgrade(Command[] catalog)
    {
        foreach (var star in Stars.Where(s=>catalog.All(c=>c.Id!=s)).ToArray())
            if (Command.Find(catalog,"!"+star) is { } command) { Stars.Remove(star); Stars.Add(command.Id); }
        SavedLine Rename(SavedLine line) => line with { Name=Command.Find(catalog,line.Name)?.Name??line.Name };
        foreach (var (slot,line) in Shortcuts.ToArray()) Shortcuts[slot]=Rename(line);
        History=History.Select(Rename).Distinct().ToList();
    }
    public bool Quick { get; set; }
    public bool Mini { get; set; } = true;
    public int Corner { get; set; } = 1;
    public int MiniOpacity { get; set; } = 75;
    public string ChatKey { get; set; } = "T";
    public bool UseClipboard { get; set; }
    public int BarKey { get; set; } = 3;
    public int OpenKey { get; set; } = 10;
    // Off: "say" in the F3 console, which works in the lobby too. On: the Talk key,
    // whose chat box KF2 opens only while no menu is open. Older files have no value: off.
    public bool UseTalk { get; set; }
    public static Preferences Read()
    {
        try { return Parse(File.ReadAllText(PathName)) ?? new(); }
        catch (Exception e) when (e is IOException or JsonException or UnauthorizedAccessException) { return new(); }
    }
    // null when the keys cannot be used together.
    internal static Preferences? Parse(string json)
    {
        var p = JsonSerializer.Deserialize<Preferences>(json);
        if (p is { BarKey: >=1 and <=12, OpenKey: >=1 and <=12, Stars: not null } && p.BarKey != p.OpenKey) {
            if (p.ChatKey is not { Length:1 } || p.ChatKey[0] is <'A' or >'Z') p.ChatKey="T";
            if (p.Corner is <0 or >3) p.Corner=1;
            if (p.MiniOpacity is not (50 or 75 or 100)) p.MiniOpacity=75;
            p.Presets ??= new();
            p.Shortcuts ??= new();
            p.History ??= new();
            p.History.RemoveAll(v=>v==null || !v.CanSave);
            foreach (var (slot,line) in p.Shortcuts.ToArray())
                if (slot is <0 or >9 || line==null || !line.CanSave) p.Shortcuts.Remove(slot);
            return p;
        }
        return null;
    }
    public void Save()
    {
        Directory.CreateDirectory(Path.GetDirectoryName(PathName)!);
        string temp=PathName+".tmp";
        File.WriteAllText(temp, JsonSerializer.Serialize(this));
        File.Move(temp,PathName,true);
    }
}
