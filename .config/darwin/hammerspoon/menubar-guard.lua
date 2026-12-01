-- Restore the original 79a3e0c guard: immediate events plus an 8 ms cursor check.
-- Rewriting motion events alone does not keep the actual cursor off the edge.
local function keepMouseOffTopEdge(event)
  local point = event and event:location() or hs.mouse.absolutePosition()
  for _, screen in ipairs(hs.screen.allScreens()) do
    local frame = screen:fullFrame()
    if point.x >= frame.x and point.x < frame.x + frame.w
      and point.y >= frame.y and point.y <= frame.y + 3 then
      local safe = { x = point.x, y = frame.y + 6 }
      hs.mouse.absolutePosition(safe)
      if event then event:location(safe) end
      break
    end
  end
  return false
end

local types = hs.eventtap.event.types
local tap = hs.eventtap.new({
  types.mouseMoved, types.leftMouseDragged, types.rightMouseDragged, types.otherMouseDragged,
}, keepMouseOffTopEdge):start()
-- Also catches cursor warps, missed events, and temporarily disabled event taps.
local timer = hs.timer.doEvery(0.008, keepMouseOffTopEdge)
return tap, timer
