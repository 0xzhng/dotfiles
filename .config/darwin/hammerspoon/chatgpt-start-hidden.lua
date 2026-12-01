-- Run only by the login job, not when Hammerspoon's config is reloaded.
if not chatgptToggle then return "waiting" end
if chatgptToggle.userRequested then return "stop" end

local app = hs.application.get("com.openai.codex")
if app then
    -- The flag check and hide share Hammerspoon's event loop with Ctrl+Space.
    if not app:isHidden() then app:hide() end
elseif not chatgptToggle.startupTask then
    -- Never send a reopen event to an already-running app: open -gj can reveal it.
    local task = hs.task.new("/usr/bin/open", nil, { "-g", "-j", "-b", "com.openai.codex" })
    if not task or not task:start() then return "failed" end
    chatgptToggle.startupTask = task
end
return "guarding"
