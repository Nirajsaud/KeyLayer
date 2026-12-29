using System.Globalization;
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

    /// <summary>Where the window was when it was last closed.</summary>
    public WindowPlace? Window { get; set; }

    /// <summary>Names the user gave keyboards, by keyboard ID.</summary>
    public Dictionary<string, string> KeyboardNames { get; set; } = [];

    /// <summary>Apps where no shortcut runs: every key does its normal job while one of them is in front.</summary>
    public List<AppRef> ExcludedApps { get; set; } = [];
}

/// <summary>The main window's place in screen pixels (when it isn't maximized).</summary>
internal sealed record WindowPlace(int Left, int Top, int Width, int Height, bool Maximized);

/// <summary>
/// Loads and saves the config as JSON under %APPDATA%\KeyLayer, with copies next to it in config-backups: the version
/// before the last save, and one a day for the last week it changed.
/// </summary>
internal sealed class ConfigStore
{
    const int DailyBackups = 7;

    static readonly JsonSerializerOptions options = new()
    {
        WriteIndented = true,
        Converters = { new JsonStringEnumConverter() },
    };

    public string FilePath { get; } =
        Environment.GetEnvironmentVariable("KEYLAYER_CONFIG") is { Length: > 0 } custom
            ? custom
            : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "KeyLayer", "config.json");

    string BackupFolder => Path.ChangeExtension(FilePath, null) + "-backups";

    /// <summary>What to tell the user when the settings file was damaged, or null when all is well.</summary>
    public string? Problem { get; private set; }

    /// <summary>
    /// Loads the settings. A damaged file is kept under another name and the newest good backup takes its place.
    /// Throws when the file can't be opened at all: starting without the user's shortcuts would then save over them.
    /// </summary>
    public AppConfig Load()
    {
        Problem = null;
        if (!File.Exists(FilePath)) return new AppConfig();
        if (Parse(ReadPatiently(FilePath)) is { } config) return config;

        string kept = $"{FilePath}.{DateTime.Now.ToString("yyyyMMdd-HHmmss", CultureInfo.InvariantCulture)}.unreadable";
        File.Copy(FilePath, kept, overwrite: true);
        var (backup, date) = NewestBackup();
        config = backup ?? new AppConfig();
        Write(config);
        Problem = (backup is null
                      ? "KeyLayer couldn't read its settings file, and there's no backup of it yet, so it starts without shortcuts."
                      : $"KeyLayer couldn't read its settings file, so it went back to the backup from {date:g}. Your last changes may be missing.")
                  + $"\n\nThe damaged file was kept:\n{kept}";
        return config;
    }

    public void Save(AppConfig config)
    {
        BackUp();
        Write(config);
    }

    /// <summary>Another program (a virus scanner, a backup) may have the file open for a moment.</summary>
    static string ReadPatiently(string path)
    {
        for (int attempt = 1; ; attempt++)
        {
            try { return File.ReadAllText(path); }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException && attempt < 10) { Thread.Sleep(100); }
        }
    }

    /// <summary>The settings in this JSON, or null when it's damaged.</summary>
    static AppConfig? Parse(string json)
    {
        try
        {
            var config = JsonSerializer.Deserialize<AppConfig>(json, options);
            if (config is null) return null;
            // "null" in the file gets past the types, but not past the code that uses these.
            config.Mappings ??= [];
            config.ExcludedApps ??= [];
            config.KeyboardNames ??= [];
            if (config.Mappings.Any(m => m?.Trigger is null || m.Action is null)) return null;
            foreach (var m in config.Mappings) m.ExcludedApps ??= [];
            return config;
        }
        catch (JsonException)
        {
            return null;
        }
    }

    /// <summary>Writes the file under another name first, so a crash or power cut can't leave half of it.</summary>
    void Write(AppConfig config)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(FilePath)!);
        string temp = FilePath + ".tmp";
        using (var stream = File.Create(temp))
        {
            JsonSerializer.Serialize(stream, config, options);
            stream.Flush(flushToDisk: true);
        }
        File.Move(temp, FilePath, overwrite: true);
    }

    /// <summary>Copies the file as it is, before a save replaces it. Copies keep the date of the last change.</summary>
    void BackUp()
    {
        try
        {
            if (!File.Exists(FilePath)) return;
            Directory.CreateDirectory(BackupFolder);
            string today = Path.Combine(BackupFolder, DateTime.Now.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) + ".json");
            if (!File.Exists(today)) File.Copy(FilePath, today);
            File.Copy(FilePath, Path.Combine(BackupFolder, "previous.json"), overwrite: true);
            foreach (string old in Directory.GetFiles(BackupFolder, "????-??-??.json").OrderDescending().Skip(DailyBackups)) File.Delete(old);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            // Saving matters more than the backup.
        }
    }

    (AppConfig? Config, DateTime Date) NewestBackup()
    {
        if (!Directory.Exists(BackupFolder)) return (null, default);
        foreach (var file in new DirectoryInfo(BackupFolder).GetFiles("*.json").OrderByDescending(f => f.LastWriteTimeUtc))
        {
            try
            {
                if (Parse(File.ReadAllText(file.FullName)) is { } config) return (config, file.LastWriteTime);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                // Try the next one.
            }
        }
        return (null, default);
    }
}
