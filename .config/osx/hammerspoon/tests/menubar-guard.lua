local callback, tick, actual_pointer, writes
actual_pointer, writes = { x = 100, y = 20 }, 0
local tap = { start = function(self) return self end }
local timer = {}
hs = {
  mouse = { absolutePosition = function(point)
    if point then actual_pointer = point; writes = writes + 1 end
    return actual_pointer
  end },
  timer = { doEvery = function(interval, fn)
    assert(interval == 0.008)
    tick = fn
    return timer
  end },
  eventtap = {
    event = { types = { mouseMoved = 1, leftMouseDragged = 2, rightMouseDragged = 3, otherMouseDragged = 4 } },
    new = function(types, fn)
      assert(#types == 4)
      callback = fn
      return tap
    end,
  },
  screen = { allScreens = function()
    return {
      { fullFrame = function() return { x = 0, y = 0, w = 1800, h = 1169 } end },
      { fullFrame = function() return { x = -1200, y = -300, w = 1200, h = 900 } end },
    }
  end },
}
local loadedTap, loadedTimer = dofile(os.getenv("HOME") .. "/.hammerspoon/menubar-guard.lua")
assert(loadedTap == tap and loadedTimer == timer)
local function motion(x, y)
  local event = { point = { x = x, y = y } }
  function event:location(point)
    if point then self.point = point; return self end
    return self.point
  end
  assert(callback(event) == false)
  return event.point
end
assert(motion(100, 0).y == 6)
assert(actual_pointer.x == 100 and actual_pointer.y == 6)
assert(motion(100, 2).y == 6)
assert(motion(100, 3).y == 6)
local before = writes
assert(motion(100, 4).y == 4)
assert(motion(100, 20).y == 20)
assert(writes == before)
assert(motion(-100, -300).y == -294)
assert(motion(-100, -297).y == -294)
assert(motion(1900, 0).y == 0)
assert(motion(1800, 0).y == 0)
assert(motion(100, -1).y == -1)
-- A cursor warp generates no intercepted event: the old event-only guard missed it.
actual_pointer = { x = 500, y = 0 }
assert(tick() == false)
assert(actual_pointer.x == 500 and actual_pointer.y == 6)
actual_pointer = { x = -100, y = -300 }
tick()
assert(actual_pointer.y == -294)
actual_pointer = { x = 100, y = 20 }
before = writes
tick()
assert(actual_pointer.y == 20 and writes == before)
print("Top-edge guard: event clamp, 8 ms cursor-warp recovery, bar access, and screen boundaries passed.")
