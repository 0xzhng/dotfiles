local source = arg[0]:gsub("tests/chatgpt%-toggle.lua$", "chatgpt-toggle.lua")
local cases = 0
local function setup()
    local s = { space = 3, windowSpace = 3, minimized = true, hidden = false,
                running = true, hasWindow = true, focused = "editor", moves = 0,
                shown = 0, alerts = {}, launched = 0, restores = 0, jumps = 0 }
    local app, win, editor, other, popup = {}, {}, {}, {}, {}
    local function accessible()
        return s.hasWindow and (s.windowSpace == s.space or s.minimized or s.hidden)
    end
    function app:mainWindow() return s.popupMain and popup or (accessible() and win or nil) end
    function app:getWindow(id) assert(id == 345); return accessible() and win or nil end
    function app:bundleID() return "com.openai.codex" end
    function app:pid() return 42 end
    function app:isHidden() return s.hidden end
    function app:hide() s.hidden = true end
    function app:unhide() s.hidden = false end
    function win:id() return 345 end
    function win:subrole() return "AXStandardWindow" end
    function win:isVisible() return not s.hidden and not s.minimized end
    function win:unminimize() s.minimized = false end
    function win:setFrame() error("Must preserve the user's position and size") end
    function win:centerOnScreen() error("Must not recenter the window") end
    function win:focus()
        if s.windowSpace ~= s.space then s.jumps = s.jumps + 1; s.space = s.windowSpace end
        s.focused = "chatgpt"; s.shown = s.shown + 1
    end
    function win:application() return app end
    function popup:id() return 347 end
    function popup:subrole() return "AXDialog" end
    function editor:application() return { bundleID = function() return "test.editor" end } end
    function editor:id() if not s.editorClosed then return 123 end end
    function editor:focus() s.focused = "editor"; s.restores = s.restores + 1 end
    function other:application() return { bundleID = function() return "test.other" end } end
    function other:id() return 456 end
    function other:focus() s.focused = "other"; s.restores = s.restores + 1 end
    local function timer(fn, once)
        local t = { callback = fn, once = once }
        function t:stop() if s.timer == self then s.timer = nil end end
        s.timer = t
        return t
    end
    function s.tick()
        local t = assert(s.timer, "No pending timer")
        if t.once then s.timer = nil end
        t.callback()
    end
    function s.arrive()
        s.windowSpace = assert(s.requestedSpace)
        s.tick()
    end
    local hsMock = {
        execute = function(command)
            if command == "/opt/homebrew/bin/yabai -m query --spaces --space" then
                return "space-json", not s.queryFailed
            elseif command == "/opt/homebrew/bin/yabai -m query --windows" then
                return "window-json", not s.queryFailed
            end
            local index = assert(command:match("^/opt/homebrew/bin/yabai %-m window 345 %-%-space (%d+)$"))
            s.moves = s.moves + 1
            if s.moveFailed then return "unavailable", false end
            -- Like macOS, acknowledge the request before the move completes.
            s.requestedSpace = tonumber(index) + 2
            return "", true
        end,
        json = { decode = function(output)
            if s.badJSON then error("bad JSON") end
            if output == "space-json" then return { id = s.space, index = s.space - 2 } end
            assert(output == "window-json")
            local windows = { { id = 347, pid = 42, subrole = "AXDialog" },
                              { id = 999, pid = 43, subrole = "AXStandardWindow" } }
            if s.ambiguous then table.insert(windows, {
                id = 348, pid = 42, subrole = "", level = 0, ["root-window"] = true,
            }) end
            if s.hasWindow then table.insert(windows, {
                id = 345, pid = 42, subrole = s.noAX and "" or "AXStandardWindow",
                level = 0, ["root-window"] = true, ["has-ax-reference"] = not s.noAX,
                ["is-visible"] = not s.noAX and not s.hidden and not s.minimized and s.windowSpace == s.space,
                ["is-native-fullscreen"] = s.fullScreen,
            }) end
            return windows
        end },
        application = {
            get = function(id) assert(id == "com.openai.codex"); return s.running and app or nil end,
            launchOrFocusByBundleID = function(id)
                assert(id == "com.openai.codex"); s.launched = s.launched + 1
                return not s.launchFailed
            end,
        },
        window = { focusedWindow = function()
            if s.focused == "editor" then return editor end
            if s.focused == "other" then return other end
            if s.focused == "chatgpt" then return win end
        end },
        spaces = {
            focusedSpace = function() return s.space end,
            windowSpaces = function(id)
                if id == 345 then return { s.windowSpace } end
                assert(id == 123 or id == 456); return { s.returnSpace or s.space }
            end,
            moveWindowToSpace = function() error("Use yabai: hs.spaces moves can silently fail") end,
        },
        hotkey = { bind = function(mods, key, fn)
            assert(#mods == 1 and mods[1] == "ctrl" and key == "space")
            s.toggle = fn
            s.hotkey = { enabled = true }
            return s.hotkey
        end },
        timer = {
            doEvery = function(interval, fn) assert(interval == 0.1 or interval == 0.05); return timer(fn) end,
            doAfter = function(interval, fn) assert(interval == 0.1); return timer(fn, true) end,
        },
        alert = { show = function(message) table.insert(s.alerts, message) end },
    }
    local env = { hs = hsMock, ipairs = ipairs, tostring = tostring, pcall = pcall, type = type }
    assert(assert(loadfile(source, "t", env))() == s.hotkey)
    assert(not s.hotkey.userRequested)
    cases = cases + 1
    return s
end

local s = setup()
s.toggle(); assert(s.focused == "chatgpt" and not s.minimized and not s.hidden)
assert(s.hotkey.userRequested, "Ctrl+Space must cancel the login hide guard")
s.toggle(); assert(s.hidden and s.restores == 0)
s.tick(); assert(s.focused == "editor" and s.restores == 1)
s.toggle(); s.focused = "other"; assert(not s.hidden) -- focus alone must not hide ChatGPT
s.toggle(); s.tick(); assert(s.focused == "editor" and s.restores == 2)

s = setup(); s.hidden = true; s.minimized = false
s.toggle(); assert(not s.hidden and s.focused == "chatgpt" and s.moves == 0)

-- Main regression: the main window is absent from Hammerspoon's current-space lookup.
s = setup(); s.windowSpace = 5; s.minimized = false
s.toggle(); assert(s.moves == 1 and s.launched == 0 and s.shown == 0)
s.tick(); assert(s.shown == 0 and s.space == 3) -- request success is not arrival
s.arrive(); assert(s.focused == "chatgpt" and s.space == 3 and s.jumps == 0)
s.toggle(); s.tick(); assert(s.focused == "editor" and s.restores == 1)
-- Summon to another desktop, and restore that desktop's exact previous window.
s.space = 7; s.focused = "other"
s.toggle(); assert(s.requestedSpace == 7 and s.shown == 1)
s.arrive(); assert(s.focused == "chatgpt" and s.space == 7)
s.toggle(); s.tick(); assert(s.focused == "other" and s.jumps == 0)

s = setup(); s.windowSpace = 5; s.hidden = true
s.toggle(); s.arrive(); assert(s.focused == "chatgpt" and s.space == 3)

s = setup(); s.popupMain = true
s.toggle(); assert(s.focused == "chatgpt")

-- On login yabai can report a visible window without AX metadata or visibility.
s = setup(); s.noAX = true; s.minimized = false; s.ambiguous = true
s.toggle(); assert(s.hidden and s.launched == 0 and s.shown == 0)
s.tick(); s.toggle(); assert(not s.hidden and s.focused == "chatgpt" and #s.alerts == 0)

s = setup(); s.noAX = true; s.minimized = false; s.windowSpace = 5
s.toggle(); assert(s.moves == 1 and s.launched == 0)
s.arrive(); assert(s.focused == "chatgpt" and s.jumps == 0 and #s.alerts == 0)

s = setup(); s.noAX = true; s.minimized = false; s.windowSpace = 5; s.ambiguous = true
s.toggle(); assert(s.moves == 0 and s.launched == 1)

s = setup(); s.running = false; s.hasWindow = false
s.toggle(); s.toggle(); assert(s.launched == 1)
s.running = true; s.hasWindow = true; s.windowSpace = 5; s.minimized = false
s.tick(); assert(s.shown == 0 and s.moves == 1)
s.arrive(); assert(s.focused == "chatgpt" and s.jumps == 0)

s = setup(); s.hasWindow = false
s.toggle(); s.hasWindow = true; s.tick(); assert(s.launched == 1 and s.shown == 1)

s = setup(); s.hasWindow = false
s.toggle(); for _ = 1, 100 do s.tick() end
assert(not s.timer and #s.alerts == 1 and s.shown == 0)

s = setup(); s.windowSpace = 5
s.toggle(); for _ = 1, 60 do s.tick() end
assert(not s.timer and #s.alerts == 1 and s.shown == 0 and s.jumps == 0)

s = setup(); s.queryFailed = true
s.toggle(); assert(#s.alerts == 1 and s.launched == 0 and not s.timer)

s = setup(); s.badJSON = true
s.toggle(); assert(#s.alerts == 1 and s.launched == 0)

s = setup(); s.launchFailed = true; s.running = false
s.toggle(); assert(#s.alerts == 1 and not s.timer)

s = setup(); s.windowSpace = 5; s.moveFailed = true
s.toggle(); assert(#s.alerts == 1 and s.shown == 0 and s.focused == "editor")

s = setup(); s.fullScreen = true
s.toggle(); assert(#s.alerts == 1 and s.shown == 0 and s.minimized)

s = setup(); s.toggle(); s.toggle(); s.space = 9; s.tick()
assert(s.restores == 0) -- never drag the user back after a desktop switch

s = setup(); s.windowSpace = 5
s.toggle(); s.space = 9; s.tick(); assert(not s.timer and s.shown == 0)

s = setup(); s.focused = nil
s.toggle(); s.toggle(); s.tick(); assert(s.hidden and s.restores == 0)

s = setup(); s.toggle(); s.editorClosed = true
s.toggle(); s.tick(); assert(s.hidden and s.restores == 0)

print("ChatGPT toggle: " .. cases .. " scenarios passed (cross-desktop lookup, asynchronous moves, exact focus restoration, preserved geometry, launch and failures).")
