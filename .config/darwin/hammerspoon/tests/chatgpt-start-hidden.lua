local source = arg[0]:gsub("tests/chatgpt%-start%-hidden.lua$", "chatgpt-start-hidden.lua")
local cases = 0
local function setup()
    local s = { running = true, hidden = false, hides = 0, launches = 0 }
    local hotkey = {}
    local app = {
        isHidden = function() return s.hidden end,
        hide = function() s.hides = s.hides + 1; s.hidden = true end,
    }
    local env = {
        chatgptToggle = hotkey,
        hs = {
            application = { get = function(id)
                assert(id == "com.openai.codex")
                return s.running and app or nil
            end },
            task = { new = function(path, callback, args)
                assert(path == "/usr/bin/open" and callback == nil)
                assert(table.concat(args, " ") == "-g -j -b com.openai.codex")
                if s.createFailed then return nil end
                return { start = function(self)
                    s.launches = s.launches + 1
                    return not s.startFailed and self or nil
                end }
            end },
        },
    }
    function s.run() return assert(loadfile(source, "t", env))() end
    s.hotkey, s.env = hotkey, env
    cases = cases + 1
    return s
end

local s = setup()
assert(s.run() == "guarding" and s.hidden and s.hides == 1 and s.launches == 0)
assert(s.run() == "guarding" and s.hides == 1) -- no repeated hide events once hidden
s.hidden = false -- delayed startup window reappears
assert(s.run() == "guarding" and s.hidden and s.hides == 2 and s.launches == 0)

s = setup(); s.running = false
assert(s.run() == "guarding" and s.launches == 1 and s.hotkey.startupTask)
assert(s.run() == "guarding" and s.launches == 1) -- do not repeatedly reopen
s.running = true
assert(s.run() == "guarding" and s.hidden and s.hides == 1)

s = setup(); s.hotkey.userRequested = true
assert(s.run() == "stop" and not s.hidden and s.hides == 0 and s.launches == 0)
s.running = false
assert(s.run() == "stop" and s.launches == 0)

s = setup(); s.running = false; s.run(); s.hotkey.userRequested = true; s.running = true
assert(s.run() == "stop" and not s.hidden and s.hides == 0) -- shortcut wins during cold launch

s = setup(); s.env.chatgptToggle = nil
assert(s.run() == "waiting" and s.hides == 0 and s.launches == 0)

s = setup(); s.running = false; s.createFailed = true
assert(s.run() == "failed" and s.launches == 0 and not s.hotkey.startupTask)

s = setup(); s.running = false; s.startFailed = true
assert(s.run() == "failed" and s.launches == 1 and not s.hotkey.startupTask)

print("ChatGPT hidden startup: " .. cases .. " scenarios passed (hidden launch, no reopen, delayed windows, shortcut cancellation, readiness and errors).")
