using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Globalization;
using System.Linq;
using System.Text.Json;
using System.Windows.Data;
using System.Windows.Markup;

namespace CDOverlay;

// The app's own texts, from texts.json. To add a language, add it to every entry there;
// the build stops when one is missing. What the chat commands do comes from page/commands.
public sealed class L : INotifyPropertyChanged
{
    static readonly Dictionary<string,Dictionary<string,string>> texts=Read();
    public static readonly string[] Languages=texts["language"].Keys.ToArray();
    internal static IEnumerable<string> Keys => texts.Keys;
    public static readonly L Current=new();
    public static string Language { get; private set; } = "ja";
    public event PropertyChangedEventHandler? PropertyChanged;

    public string this[string key] => T(key);
    public static string T(string key,params object[] values) =>
        values.Length==0 ? In(Language,key) : string.Format(CultureInfo.InvariantCulture,In(Language,key),values);
    public static string In(string language,string key) => texts[key][language];
    public static Binding Bind(string key) => new("["+key+"]") { Source=Current, Mode=BindingMode.OneWay };

    public static void Use(string language)
    {
        Language=language;
        Current.PropertyChanged?.Invoke(Current,new(Binding.IndexerName));
    }
    // The saved choice, else the display language of Windows, else English.
    public static string Pick(string? saved,CultureInfo? windows=null)
    {
        windows??=CultureInfo.CurrentUICulture;
        string near=windows.TwoLetterISOLanguageName switch {
            "zh" => new[]{"TW","HK","MO","Hant"}.Any(windows.Name.Contains) ? "zh-TW" : "zh-CN",
            "pt" => "pt-BR",
            var two => two
        };
        return new[]{saved,windows.Name,near}.FirstOrDefault(l=>Languages.Contains(l)) ?? "en";
    }
    static Dictionary<string,Dictionary<string,string>> Read()
    {
        using var stream=typeof(L).Assembly.GetManifestResourceStream("texts.json")!;
        return JsonSerializer.Deserialize<Dictionary<string,Dictionary<string,string>>>(stream)!;
    }
}

// {l:T key} in XAML: follows a change of the language.
public sealed class TExtension(string key) : MarkupExtension
{
    public override object ProvideValue(IServiceProvider services) => L.Bind(key).ProvideValue(services);
}
