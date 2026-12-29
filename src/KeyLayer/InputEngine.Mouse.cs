namespace KeyLayer;

// Mouse buttons: the middle button, the two side buttons and tilting the wheel work like keys, on any mouse or one.
internal sealed unsafe partial class InputEngine
{
    nint mouseHook;
    Native.LowLevelKeyboardProc? mouseProc;
    volatile bool mouseShortcuts;       // a shortcut uses a mouse button
    volatile bool oneMouseShortcuts;    // ... and at least one is limited to one mouse
    bool rawMouse;                      // raw mouse input is on, so each press names its mouse
    readonly Dictionary<string, KeyboardInfo> mice = new(StringComparer.OrdinalIgnoreCase);
    readonly Dictionary<nint, KeyboardInfo?> mouseHandles = [];
    readonly List<RawPress> rawPresses = [];
    int mouseRepeatVk, mouseRepeatTick; // the button held down while its shortcut repeats
    int passedVk, passedTick;           // the last button whose release was let through, and when
    int tiltVk, tiltRepeatTick;         // the wheel's tilt while it's held, and when its shortcut may repeat next
    const int EchoMs = 1000;            // how long after that another program's copy of the click counts as an echo
    const int RawPressMs = 1000;        // how long a press raw input reported waits for the hook to see it
    const uint TiltReleaseMs = 300;     // no more tilting for this long: the wheel was let go

    /// <summary>A button press raw input reported, and the mouse it came from (0: a program).</summary>
    readonly record struct RawPress(int Vk, nint Device, int Tick);

    /// <summary>
    /// Installs the mouse hook only while something needs it: a mouse shortcut, recording a shortcut, the Test keys
    /// page, or a button still held. Windows calls a mouse hook for every move, so otherwise the hook isn't there at all.
    /// </summary>
    void UpdateMouseHook()
    {
        bool wanted = mouseShortcuts || capture is not null || MonitorEnabled || held.Keys.Any(KeyNames.IsMouseButton);
        if (wanted != (mouseHook != 0))
        {
            if (wanted)
            {
                InstallMouseHook();
            }
            else
            {
                Native.UnhookWindowsHookEx(mouseHook);
                mouseHook = 0;
            }
        }
        UpdateRawMouse();
    }

    /// <summary>Installs the mouse hook, replacing the current one (put back together with the keyboard hook).</summary>
    void InstallMouseHook()
    {
        if (mouseHook != 0) Native.UnhookWindowsHookEx(mouseHook);
        mouseProc ??= MouseCallback;
        mouseHook = Native.SetWindowsHookEx(Native.WH_MOUSE_LL, mouseProc, Native.GetModuleHandle(null), 0);
    }

    /// <summary>
    /// The hook doesn't say which mouse a button came from; raw mouse input does. But raw input also arrives for every
    /// move, so it's only on while it's needed: a shortcut for one mouse, recording a shortcut, or the Test keys page.
    /// </summary>
    void UpdateRawMouse()
    {
        bool wanted = mouseHook != 0 && (oneMouseShortcuts || capture is not null || MonitorEnabled);
        if (wanted == rawMouse || window is null) return;
        Native.RAWINPUTDEVICE[] registration =
        [
            new()
            {
                usUsagePage = 0x01, usUsage = 0x02,
                dwFlags = wanted ? Native.RIDEV_INPUTSINK : Native.RIDEV_REMOVE,
                hwndTarget = wanted ? window.Handle : 0,
            },
        ];
        if (Native.RegisterRawInputDevices(registration, 1, (uint)sizeof(Native.RAWINPUTDEVICE))) rawMouse = wanted;
        rawPresses.Clear();
    }

    nint MouseCallback(int nCode, nint wParam, nint lParam)
    {
        int msg = (int)wParam;
        // Moves and the ordinary wheel go straight on: only the middle and side buttons and the tilt are looked at.
        if (nCode >= 0 && msg is Native.WM_MBUTTONDOWN or Native.WM_MBUTTONUP or Native.WM_XBUTTONDOWN or Native.WM_XBUTTONUP
                or Native.WM_MOUSEHWHEEL)
        {
            try
            {
                var m = *(Native.MSLLHOOKSTRUCT*)lParam;
                if (m.dwExtraInfo != InputSender.Marker && OnMouseButton(msg, m)) return 1;
            }
            catch
            {
                // Never let an exception escape into the system hook chain.
            }
        }
        return Native.CallNextHookEx(mouseHook, nCode, wParam, lParam);
    }

    /// <summary>
    /// Runs a button press or release through the same steps as a key, so modifiers, the Fn key, app exclusions,
    /// recording and the Test keys page all work the same. Returns true to swallow it.
    /// </summary>
    /// <remarks>
    /// Unlike a key, a button's mouse is known as soon as it goes down (see <see cref="TakeRawPress"/>), so a shortcut
    /// for one mouse runs straight away and can be held. A swallowed button's release is swallowed too: a release on
    /// its own would still make apps go back or forward.
    /// </remarks>
    bool OnMouseButton(int msg, in Native.MSLLHOOKSTRUCT m)
    {
        if (msg == Native.WM_MOUSEHWHEEL) return OnTilt(m);

        bool down = msg is Native.WM_MBUTTONDOWN or Native.WM_XBUTTONDOWN;
        int vk = msg is Native.WM_MBUTTONDOWN or Native.WM_MBUTTONUP ? 0x04
            : (m.mouseData >> 16) switch { Native.XBUTTON1 => 0x05, Native.XBUTTON2 => 0x06, _ => 0 };
        if (vk == 0) return false;

        var k = new Native.KBDLLHOOKSTRUCT { vkCode = (uint)vk, time = m.time };
        if (!down)
        {
            if (vk == mouseRepeatVk) StopMouseRepeat();
            bool swallow = OnKeyUp(k);
            if (!swallow) (passedVk, passedTick) = (vk, Environment.TickCount);
            Post(UpdateMouseHook); // the hook may only have stayed for this button
            return swallow;
        }

        var (mouse, from) = MouseOf(vk);
        // Clicking around KeyLayer's own windows while a shortcut is being edited runs no shortcuts.
        if (appInForeground && Editing && capture is null) return false;
        if (IsEcho(vk, m)) return false;

        bool block = OnKeyDown(k, mouse, from);
        if (held.TryGetValue(vk, out var h) && h.Fired is { } fired && (h.Release == KeyRelease.Unhold || fired.RepeatWhileHeld))
            StartMouseRepeat(vk);
        return block;
    }

    /// <summary>
    /// Tilting the wheel has no release: the mouse keeps sending the tilt while it's held. The first one is the press,
    /// the ones after it repeat its shortcut (if it repeats) at the keyboard's repeat speed, and once they stop for a
    /// moment the tilt counts as let go. Scrolling sideways on a touchpad or a thumb wheel sends the same thing.
    /// </summary>
    bool OnTilt(in Native.MSLLHOOKSTRUCT m)
    {
        short amount = (short)(m.mouseData >> 16);
        if (amount == 0) return false;
        int vk = amount < 0 ? KeyNames.TiltLeft : KeyNames.TiltRight;
        var (mouse, from) = MouseOf(vk);
        if (appInForeground && Editing && capture is null) return false;

        if (vk != tiltVk)
        {
            ReleaseTilt(); // tilted the other way
        }
        else if (held.TryGetValue(vk, out var h))
        {
            held[vk] = h with { Time = m.time };
            Native.SetTimer(window!.Handle, TiltTimer, TiltReleaseMs, 0);
            if (h.Fired is { } fired && (h.Release == KeyRelease.Unhold || fired.RepeatWhileHeld) && !Paused
                && Environment.TickCount - tiltRepeatTick >= 0)
            {
                tiltRepeatTick = Environment.TickCount + (int)RepeatIntervalMs;
                if (h.Release == KeyRelease.Unhold) Post(() => InputSender.Repeat(fired.Action.ShortcutVk));
                else Fire(fired, mask: false, repeat: true);
            }
            return h.Blocked;
        }

        tiltVk = vk;
        tiltRepeatTick = Environment.TickCount + (int)RepeatDelayMs;
        Native.SetTimer(window!.Handle, TiltTimer, TiltReleaseMs, 0);
        return OnKeyDown(new Native.KBDLLHOOKSTRUCT { vkCode = (uint)vk, time = m.time }, mouse, from);
    }

    /// <summary>The wheel stopped tilting: release it like a button.</summary>
    void ReleaseTilt()
    {
        Native.KillTimer(window!.Handle, TiltTimer);
        if (tiltVk == 0) return;
        var k = new Native.KBDLLHOOKSTRUCT { vkCode = (uint)tiltVk };
        tiltVk = 0;
        OnKeyUp(k);
        Post(UpdateMouseHook); // not now: this may run inside the hook
    }

    // ---- Which mouse a button came from

    void OnRawMouseButtons(nint device, ushort buttons, short amount)
    {
        if (!rawMouse) return;
        int now = Environment.TickCount;
        rawPresses.RemoveAll(p => now - p.Tick > RawPressMs);
        if ((buttons & Native.RI_MOUSE_MIDDLE_BUTTON_DOWN) != 0) rawPresses.Add(new(0x04, device, now));
        if ((buttons & Native.RI_MOUSE_BUTTON_4_DOWN) != 0) rawPresses.Add(new(0x05, device, now));
        if ((buttons & Native.RI_MOUSE_BUTTON_5_DOWN) != 0) rawPresses.Add(new(0x06, device, now));
        if ((buttons & Native.RI_MOUSE_HWHEEL) != 0 && amount != 0)
            rawPresses.Add(new(amount < 0 ? KeyNames.TiltLeft : KeyNames.TiltRight, device, now));
        if (rawPresses.Count > 32) rawPresses.RemoveRange(0, rawPresses.Count - 32);

        // A mouse plugged in since the last look (a plain mouse arriving doesn't tell KeyLayer).
        if (device != 0 && !mouseHandles.ContainsKey(device) && MouseFor(device) is not null) PublishKeyboards();
    }

    /// <summary>
    /// The mouse behind a button press the hook sees, from raw input. Windows reports a mouse's raw input before it
    /// calls the hook (unlike a keyboard's), so it's already here or waiting in the queue. Mouse software that
    /// swallows a click and sends it again makes two reports, the mouse's then its own: the mouse's is used first.
    /// Returns false when raw mouse input is off or reported nothing.
    /// </summary>
    bool TakeRawPress(int vk, out nint device)
    {
        device = 0;
        if (!rawMouse) return false;
        DrainRawInput();
        int now = Environment.TickCount;
        int index = rawPresses.FindIndex(p => p.Vk == vk && p.Device != 0 && now - p.Tick <= RawPressMs);
        if (index < 0) index = rawPresses.FindIndex(p => p.Vk == vk && now - p.Tick <= RawPressMs);
        if (index < 0) return false;
        device = rawPresses[index].Device;
        rawPresses.RemoveAt(index);
        return true;
    }

    /// <summary>The mouse a press came from, or (when it isn't an external mouse) what to call where it came from.</summary>
    (KeyboardInfo? Mouse, string? From) MouseOf(int vk) =>
        !TakeRawPress(vk, out nint device) ? (null, null)
        : MouseFor(device) is { } mouse ? (mouse, null)
        : (null, device == 0 ? FromSoftware : "Built-in touchpad");

    /// <summary>
    /// Mouse software that waits to see what a click is (a hold, a double click …) swallows a click KeyLayer let
    /// through and sends it again once it knows, tagged as its own. That copy isn't a new press, so it doesn't run
    /// the button's shortcut a second time. Untagged clicks from programs (and every real click) always count.
    /// </summary>
    bool IsEcho(int vk, in Native.MSLLHOOKSTRUCT m)
    {
        bool echo = vk == passedVk && (m.flags & Native.LLMHF_INJECTED) != 0 && m.dwExtraInfo != 0
                    && Environment.TickCount - passedTick < EchoMs;
        if (echo) passedVk = 0;
        return echo;
    }

    // ---- Keys repeat by themselves while held, mouse buttons don't: a held button's shortcut repeats on a timer.

    void StartMouseRepeat(int vk)
    {
        mouseRepeatVk = vk;
        mouseRepeatTick = Environment.TickCount;
        Native.SetTimer(window!.Handle, MouseRepeatTimer, RepeatDelayMs, 0);
    }

    void StopMouseRepeat()
    {
        mouseRepeatVk = 0;
        Native.KillTimer(window!.Handle, MouseRepeatTimer);
    }

    void OnMouseRepeatTick()
    {
        // A release that never comes shouldn't repeat forever.
        if (!held.TryGetValue(mouseRepeatVk, out var h) || h.Fired is not { } m || Paused
            || Environment.TickCount - mouseRepeatTick > MaxRepeatMs)
        {
            StopMouseRepeat();
            return;
        }
        if (h.Release == KeyRelease.Unhold) Post(() => InputSender.Repeat(m.Action.ShortcutVk));
        else Fire(m, mask: false, repeat: true);
        Native.SetTimer(window!.Handle, MouseRepeatTimer, RepeatIntervalMs, 0);
    }
}
