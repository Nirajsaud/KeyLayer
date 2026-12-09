using System.Text.Json;
using System.Text.Json.Serialization;

namespace KeyLayer;

internal enum TriggerKind { Key, Hid }

/// <summary>Something the keyboard sends that a shortcut reacts to.</summary>
internal sealed class Trigger
{
    public TriggerKind Kind { get; set; }

    // Kind == Key: a virtual-key code seen by the keyboard hook, plus the modifiers held at the time.
    public int Vk { get; set; }
    public int Modifiers { get; set; }

    // Kind == Hid: a raw HID signal (consumer/system/vendor report), identified by device + usages or report bytes.
    public string? HidKey { get; set; }
    public int UsagePage { get; set; }

    public string Description { get; set; } = "";
    public string Signal { get; set; } = "";
    public string? Device { get; set; }

    /// <summary>
    /// The keyboard this shortcut is limited to (e.g. "1A2C:90FE"), or null for any keyboard.
    /// HID signals always belong to the device that sends them; for those this is informational.
    /// </summary>
    public string? Keyboard { get; set; }
    public string? KeyboardName { get; set; }

    [JsonIgnore]
    public string MatchKey => Kind == TriggerKind.Key ? KeyMatch(Vk, Modifiers, Keyboard) : "H:" + HidKey;

    public static string KeyMatch(int vk, int mods, string? keyboard = null) =>
        keyboard is null ? $"K:{vk:X2}:{mods}" : $"K:{vk:X2}:{mods}@{keyboard}";

    public static Trigger ForKey(int vk, int mods) => new()
    {
        Kind = TriggerKind.Key,
        Vk = vk,
        Modifiers = mods,
        Description = KeyNames.Combo(mods, vk),
        Signal = KeyNames.IsMouseButton(vk) ? KeyNames.MouseButton(vk) : $"Key code 0x{vk:X2}",
    };
}

/// <summary>What a shortcut does. <see cref="HoldKey"/> holds a key down for as long as the trigger is held.</summary>
internal enum ActionType { OpenTarget, SendShortcut, TypeText, BuiltIn, RunCommand, Disable, HoldKey }

/// <summary>
/// How text is typed: as characters (works almost everywhere), as real key presses (games, remote desktop), or by
/// pasting it through the clipboard (fast for long text).
/// </summary>
internal enum TypeMethod { Normal, Keys, Paste }

internal sealed class ActionSpec
{
    public ActionType Type { get; set; }
    public string? Target { get; set; }
    public string? Arguments { get; set; }
    public int ShortcutVk { get; set; }
    public int ShortcutMods { get; set; }
    public string? Text { get; set; }
    public TypeMethod TypeMethod { get; set; }
    public BuiltInAction BuiltIn { get; set; }
    public string? Command { get; set; }
    public bool HideWindow { get; set; } = true;

    public string Describe() => Type switch
    {
        ActionType.OpenTarget => "Open " + Short(TargetName(Target)),
        ActionType.SendShortcut => "Press " + KeyNames.Combo(ShortcutMods, ShortcutVk),
        ActionType.HoldKey => "Act as " + KeyNames.Combo(ShortcutMods, ShortcutVk),
        ActionType.TypeText => "Type \"" + Short(Text?.ReplaceLineEndings(" "), 32) + "\"",
        ActionType.BuiltIn => ActionRunner.Name(BuiltIn),
        ActionType.RunCommand => "Run " + Short(Command),
        _ => "Nothing (key switched off)",
    };

    static string TargetName(string? target)
    {
        target = target?.Trim().Trim('"') ?? "";
        if (target.Contains("://") || !target.Contains('\\')) return target;
        var name = Path.GetFileName(target.TrimEnd('\\'));
        return name.Length > 0 ? name : target;
    }

    static string Short(string? s, int max = 48)
    {
        s = s?.Trim() ?? "";
        return s.Length <= max ? s : s[..(max - 1)] + "…";
    }
}

internal sealed class Mapping
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Name { get; set; } = "";
    public bool Enabled { get; set; } = true;
    public bool BlockOriginal { get; set; } = true;

    /// <summary>Holding the key runs the action again at the keyboard's repeat rate (like holding a volume key).</summary>
    public bool RepeatWhileHeld { get; set; }

    public Trigger Trigger { get; set; } = new();
    public ActionSpec Action { get; set; } = new();

    /// <summary>Apps where this shortcut stays off, so the key does its normal job there.</summary>
    public List<AppRef> ExcludedApps { get; set; } = [];
}

/// <summary>An app, matched by its program file name (e.g. "Photoshop.exe").</summary>
internal sealed class AppRef
{
    public string Exe { get; set; } = "";
    public string Name { get; set; } = "";

    /// <summary>Where the program was found, for its icon. Matching only uses <see cref="Exe"/>.</summary>
    public string? Path { get; set; }

    public bool Is(string? exe) => string.Equals(Exe, exe, StringComparison.OrdinalIgnoreCase);
}

internal sealed class AppConfig
{
    public int Version { get; set; } = 1;
    public List<Mapping> Mappings { get; set; } = [];
    public bool TrayTipShown { get; set; }

    /// <summary>Key held as a home-made Fn key (0 = off).</summary>
    public int CustomFnVk { get; set; }

    /// <summary>The Shortcuts page card that explains the keyboard's own Fn key was closed (or a Fn key was picked).</summary>
    public bool FnWelcomeDismissed { get; set; }

    /// <summary>"System", "Light" or "Dark".</summary>
    public string Theme { get; set; } = "System";

    /// <summary>Names the user gave keyboards, by keyboard ID.</summary>
    public Dictionary<string, string> KeyboardNames { get; set; } = [];

    /// <summary>Apps where no shortcut runs: every key does its normal job while one of them is in front.</summary>
    public List<AppRef> ExcludedApps { get; set; } = [];
}

/// <summary>Loads and saves the config as JSON under %APPDATA%\KeyLayer.</summary>
internal sealed class ConfigStore
{
    static readonly JsonSerializerOptions options = new()
    {
        WriteIndented = true,
        Converters = { new JsonStringEnumConverter() },
    };

    public string FilePath { get; } =
        Environment.GetEnvironmentVariable("KEYLAYER_CONFIG") is { Length: > 0 } custom
            ? custom
            : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "KeyLayer", "config.json");

    public AppConfig Load()
    {
        try
        {
            if (!File.Exists(FilePath)) return new AppConfig();
            return JsonSerializer.Deserialize<AppConfig>(File.ReadAllText(FilePath), options) ?? new AppConfig();
        }
        catch (Exception)
        {
            // Keep the unreadable file around instead of silently losing it.
            try { File.Copy(FilePath, FilePath + ".unreadable", overwrite: true); } catch { }
            return new AppConfig();
        }
    }

    public void Save(AppConfig config)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(FilePath)!);
        string temp = FilePath + ".tmp";
        File.WriteAllText(temp, JsonSerializer.Serialize(config, options));
        File.Move(temp, FilePath, overwrite: true);
    }
}
