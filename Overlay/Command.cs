using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text.Json;
using System.Text.RegularExpressions;
using static CDOverlay.L;

namespace CDOverlay;

public sealed record CommandText(string Summary, string Help, string[] Hints);

// Category and Group are fixed ids; only Texts depends on the language.
public sealed record Command(string Id, string[] Names, Dictionary<string,CommandText> Texts,
    string[][] Choices, string[] Examples, string Category, string Group,
    bool Admin, bool Conditional, bool Console, bool Share)
{
    public string Name => Names[0];
    public string Summary => Texts[L.Language].Summary;
    public string Help => Texts[L.Language].Help;
    public string[] Hints => Texts[L.Language].Hints;
    public string CategoryName => T("category."+Category);
    public string GroupName => Group == "" ? "" : T("group."+Group);
    public string Tag => Console ? CategoryName : Admin ? T("tag.admin") : Conditional ? T("tag.conditional") : Group != "" ? GroupName : CategoryName;
    public string Caption => Summary.TrimEnd('。','.');
    public bool InAdmin => Admin || Conditional || Id == "cdal";
    public string SearchText => string.Join(" ", Names) + " " + Summary + " " + GroupName + " " + Help;
    public static Command[] Read() {
        using var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("commands.json")!;
        return JsonSerializer.Deserialize<Command[]>(stream, JsonSerializerOptions.Web)!;
    }

    // A chat command that is not in the list.
    public static Command Custom(string name) => new("custom",[name],
        L.Languages.ToDictionary(l=>l,l=>new CommandText(In(l,"custom.summary"),In(l,"custom.help"),[In(l,"custom.hint")])),
        [],[],"custom","",false,false,false,false);

    // By the main name or any alias; the catalog build rejects names used twice.
    public static Command? Find(Command[] catalog,string name) =>
        catalog.FirstOrDefault(c=>c.Names.Contains(name,StringComparer.OrdinalIgnoreCase));

    public static string Normalize(string s) => new string(s.Select(c =>
        c == '\u3000' ? ' ' : c >= '！' && c <= '～' ? (char)(c-0xfee0) : c).ToArray()).Trim();

    public string Validate(string args)
    {
        if ((Name.Length + args.Length + (args.Length > 0 ? 1 : 0)) > 128) return T("check.length");
        if (args.Any(c => c < 32 || c > 126 || c is '|' or '"'))
            return T("check.ascii");
        if (Id == "AdminLogin" && args.Length != 0) return T("check.login");
        if (Regex.IsMatch(args, @"(?i)\b(?:adminlogin|[a-z]*password)\b")) return T("check.secret");
        if (Console && Hints.Length>0 && args.Length==0) return T("check.needed");
        if (Console && Hints.Length==0 && args.Length>0) return T("check.noargs");
        if (Id=="AddAuthorityInfo" && !Regex.IsMatch(args, @"^STEAM_0:[01]:[0-9]+ +[0-4]( +\S+)?$"))
            return T("check.steamid");
        if (Id is "AddCustomStart" or "RemoveCustomStart" && !uint.TryParse(args,out _))
            return T("check.start");
        if (Id=="Admin SetWave" && (!byte.TryParse(args,out var wave) || wave==0))
            return T("check.wave");
        if (Id=="Admin SolePerksSystem" && !bool.TryParse(args,out _)) return T("check.bool");
        if (Id=="SetExtraCommand" && !args.Contains(' ')) return T("check.reply");
        if (args.Length == 0 && Id is "cdload" or "cdvote" or "cdreport" or "cdahpf" or "cdsz" or "cdsa" or "cds" or "cdrate" or "cdrestore")
            return T("check.needed");
        if (Id == "cdrestore" && (!int.TryParse(args, out int index) || index < 1))
            return T("check.history");
        if (Id == "cdfeature" && args.Length > 0 && !Regex.IsMatch(args, @"(?i)^(all|\w+ (on|off))$"))
            return T("check.feature");
        return "";
    }
    public string Line(string args) => Name + (args.Length > 0 || Id == "AdminLogin" ? " " + args : "");
    internal EntryPlan Plan(string args, Preferences prefs)
    {
        // The way in never decides about Enter; only the command does.
        bool enter=!Console && prefs.Quick && !Manual(args);
        return !Console && prefs.UseTalk
            ? new((ushort)prefs.ChatKey[0], T("route.talk",prefs.ChatKey), Line(args), enter)
            : new((ushort)(111+prefs.BarKey), T("route.console",prefs.BarKey), (Console ? "" : "say ")+Line(args), enter);
    }
    public bool Manual(string args) => Admin || Id=="custom" || (Conditional && args != "") ||
        (Category == "settings" && args != "") || Id is "cdrs" or "cdload" or "cdkz" or "cdahpf" or "cdpractice" or "cdreport" ||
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
    // null: not chosen, so the display language of Windows decides.
    public string? Language { get; set; }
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
            if (!L.Languages.Contains(p.Language)) p.Language=null;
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
