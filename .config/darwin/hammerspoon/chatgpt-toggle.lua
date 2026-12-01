local bundleID = "com.openai.codex"
local previousWindow, pendingTimer, hotkey
local yabai = "/opt/homebrew/bin/yabai -m "

local function query(arguments)
    local output, ok = hs.execute(yabai .. "query " .. arguments)
    if not ok then return nil, "Couldn't query yabai for ChatGPT's desktop/window" end
    local decoded, result = pcall(hs.json.decode, output)
    if not decoded or type(result) ~= "table" then return nil, "Invalid response from yabai" end
    return result
end

local function mainWindow(app)
    if not app then return nil end
    -- Hammerspoon's app:allWindows() can omit windows on other desktops.
    local windows, err = query("--windows")
    if err then return nil, err end
    local main = app:mainWindow()
    local mainID = main and main:subrole() == "AXStandardWindow" and main:id()
    local selected, unknown, ambiguous
    for _, win in ipairs(windows) do
        if win.pid == app:pid() then
            -- At login or off-space, yabai can list the window without its AX metadata.
            if win.id == mainID then return win end
            if win.subrole == "AXStandardWindow" then
                selected = selected or win
            elseif not win["has-ax-reference"] and win.subrole == ""
                and win["root-window"] and win.level == 0 then
                ambiguous = unknown ~= nil
                unknown = win
            end
        end
    end
    return selected or (not ambiguous and unknown or nil)
end

local function onSpace(id, space)
    for _, candidate in ipairs(hs.spaces.windowSpaces(id) or {}) do
        if candidate == space then return true end
    end
    return false
end

local function stopPending()
    pendingTimer:stop()
    pendingTimer = nil
end

local function show(app, window, space)
    if window["is-native-fullscreen"] then
        hs.alert.show("Exit ChatGPT full screen before using Ctrl+Space")
        return
    end
    local function finish()
        if hs.spaces.focusedSpace() ~= space.id then return false end
        local win = app:getWindow(window.id)
        if not win then return false end
        -- Leave the frame untouched so manual moves and resizes survive toggles.
        win:unminimize()
        app:unhide()
        win:focus()
        return true
    end
    if onSpace(window.id, space.id) and finish() then return end
    app:hide()
    -- This macOS version can acknowledge hs.spaces moves without moving anything.
    local output, moved = hs.execute(yabai .. "window " .. window.id .. " --space " .. space.index)
    if not moved then
        hs.alert.show("Couldn't bring ChatGPT here: " .. output)
        return
    end
    -- A successful move request is not a completed move. Focusing too soon
    -- can take macOS back to the old desktop instead of bringing the window here.
    local attempts = 0
    pendingTimer = hs.timer.doEvery(0.05, function()
        attempts = attempts + 1
        if hs.spaces.focusedSpace() ~= space.id then
            stopPending()
        elseif onSpace(window.id, space.id) and finish() then
            stopPending()
        elseif attempts >= 60 then
            stopPending()
            hs.alert.show("ChatGPT hasn't arrived here; try Ctrl+Space again")
        end
    end)
end

hotkey = hs.hotkey.bind({ "ctrl" }, "space", function()
    -- Let a deliberate shortcut cancel the login job's temporary hide guard.
    hotkey.userRequested = true
    if pendingTimer then return end
    local focused = hs.window.focusedWindow()
    local space, err = query("--spaces --space")
    if err then hs.alert.show(err); return end
    local app = hs.application.get(bundleID)
    local window
    window, err = mainWindow(app)
    if err then hs.alert.show(err); return end

    local axWindow = window and app:getWindow(window.id)
    if window and not app:isHidden() and onSpace(window.id, space.id)
        and (window["is-visible"] or (axWindow and axWindow:isVisible())) then
        app:hide()
        local restore = previousWindow
        -- Let macOS finish hiding before restoring the exact previous window.
        pendingTimer = hs.timer.doAfter(0.1, function()
            pendingTimer = nil
            if restore and restore:id() and hs.spaces.focusedSpace() == space.id
                and onSpace(restore:id(), space.id) then restore:focus() end
        end)
        return
    end

    previousWindow = nil
    if focused and focused:application():bundleID() ~= bundleID then previousWindow = focused end
    if window then show(app, window, space); return end
    if not hs.application.launchOrFocusByBundleID(bundleID) then
        hs.alert.show("Couldn't open ChatGPT")
        return
    end
    local attempts = 0
    pendingTimer = hs.timer.doEvery(0.1, function()
        attempts = attempts + 1
        app = hs.application.get(bundleID)
        window, err = mainWindow(app)
        if window or err or attempts >= 100 then
            stopPending()
            if err then hs.alert.show(err)
            elseif window then show(app, window, space)
            else hs.alert.show("ChatGPT's main window didn't open; try Ctrl+Space again") end
        end
    end)
end)

return hotkey
