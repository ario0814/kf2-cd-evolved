using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Text.RegularExpressions;
using static CDOverlay.L;

namespace CDOverlay;

sealed record SavedLine(string Name,string Args)
{
    [JsonIgnore] public string Display => (Name+" "+Args).TrimEnd();
    [JsonIgnore] public bool CanSave => !string.IsNullOrWhiteSpace(Name) && Args!=null &&
        Name is not ("AdminLogin" or "Admin" or "!cdreport") &&
        !Regex.IsMatch(Display, @"(?i)(password|adminlogin|passwd|access_token|api_key)");
}

sealed record Cycle(string Name,bool InCatalog,string Tier,double Score,int Large,int Sc,int Fp,int Qp,int[] Waves)
{
    public string ListTitle => InCatalog ? Name : Name+"  *";
    public static Cycle[] Load()
    {
        using var resource=typeof(Cycle).Assembly.GetManifestResourceStream("cycles.json")!;
        return JsonSerializer.Deserialize<Cycle[]>(resource,JsonSerializerOptions.Web)!;
    }

    public static IEnumerable<Cycle> Search(Cycle[] cycles,string text,string tier,int length,int min,int max)
    {
        // For "all", use the longest supported version of each cycle.
        var rows=cycles.Where(c=>c.Name.Contains(text,StringComparison.OrdinalIgnoreCase));
        rows=length==0 ? rows.OrderByDescending(c=>c.Waves.Length).DistinctBy(c=>c.Name) :
            rows.Where(c=>c.Waves.Length==length);
        return rows.Where(c=>(tier=="" || c.Tier==tier) && c.Large>=min && c.Large<=max)
            .OrderByDescending(c=>c.InCatalog).ThenByDescending(c=>c.Score).ThenBy(c=>c.Name);
    }
}

// CD_SettingsCode.uc accepts either alias and applies only the listed settings.
sealed class Codes
{
    readonly Dictionary<string,string> aliases=new(StringComparer.OrdinalIgnoreCase);
    public Codes(Command[] catalog)
    {
        foreach (var setting in catalog.Where(c=>c.Category=="settings"))
            foreach (var alias in setting.Names)
                aliases[alias[3..]]=setting.Name[3..].ToLowerInvariant();
    }
    public Dictionary<string,string> Parse(string source)
    {
        var values=new Dictionary<string,string>();
        string text=Command.Normalize(source).ToLowerInvariant();
        foreach (string prefix in new[]{"say ","!cdload ","!cdloadcode "})
            if (text.StartsWith(prefix,StringComparison.Ordinal)) text=text[prefix.Length..].Trim();
        var parts=text.Split('/',StringSplitOptions.TrimEntries);
        foreach (string part in parts.Skip(parts[0]=="cde1"?1:0)) {
            var pair=part.Split('=');
            if (pair.Length!=2 || !aliases.TryGetValue(pair[0],out var key))
                throw new FormatException(T("code.name",part));
            if (!Regex.IsMatch(pair[1],@"\A[a-z0-9_.:;,*+!%-]+\z"))
                throw new FormatException(T("code.value",key));
            if (!values.TryAdd(key,pair[1])) throw new FormatException(T("code.twice",key));
        }
        if (values.Count==0) throw new FormatException(T("code.empty"));
        return values;
    }
    public static string Build(Dictionary<string,string> values) =>
        "cde1/"+string.Join("/",values.Select(p=>p.Key+"="+p.Value));

    public static string[] Compare(Dictionary<string,string> left,Dictionary<string,string> right) =>
        left.Keys.Union(right.Keys).Order().Where(k=>left.GetValueOrDefault(k)!=right.GetValueOrDefault(k))
            .Select(k=>$"{k.ToUpperInvariant()}     {left.GetValueOrDefault(k,T("code.unset"))}   →   {right.GetValueOrDefault(k,T("code.unset"))}").ToArray();
}
