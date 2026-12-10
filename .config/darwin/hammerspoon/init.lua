-- Toggle the normal ChatGPT app here; changing focus does not hide it.
chatgptToggle = dofile(hs.configdir .. "/chatgpt-toggle.lua")

-- Retain both parts of the original top-edge guard so neither is garbage-collected.
menubarGuard, menubarGuardTimer = dofile(hs.configdir .. "/menubar-guard.lua")

-- Local, real-time MLX Whisper dictation (physical F5 via Karabiner → F20)
mlxDictation = dofile(hs.configdir .. "/mlx-dictation.lua")

-- Keep three-window mouse drops nested, with a quiet target cue.
dwindleDrag = dofile(hs.configdir .. "/dwindle-drag.lua")

-- Fit the Settings + Zen pair without reserving a tile for KeePassXC’s closed tray window.
settingsTileTimer = dofile(hs.configdir .. "/settings-tile.lua").start()
