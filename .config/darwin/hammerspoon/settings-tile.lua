-- System Settings accepts height changes but caps its width. Fit the BSP divider to its real frame.
local M = {}
function M.excess(s, z, gap)
  if s['split-type'] ~= 'vertical' or z['split-type'] ~= 'vertical' then return end
  local a,b = s.frame,z.frame
  if math.abs(a.y-b.y)>1 or math.abs(a.h-b.h)>1 or a.x>=b.x then return end
  return math.floor(b.x-a.x-a.w-gap+.5)
end

function M.start()
  local last, absent, pair
  local function yabai(args)
    local out,ok=hs.execute('/opt/homebrew/bin/yabai -m '..args)
    if ok then return out end
  end
  return hs.timer.doEvery(1, function()
    if hs.eventtap.checkMouseButtons().left then return end
    local settings=hs.application.get('com.apple.systempreferences')
    local sw=settings and settings:mainWindow()
    if not sw then last,absent,pair=nil,nil,nil; return end
    local kp=hs.application.get('org.keepassxc.keepassxc')
    local ax=kp and hs.axuielement.applicationElement(kp):attributeValue('AXWindows')
    local visible, signature={},{}
    for _,w in ipairs(hs.window.list(true)) do
      visible[w.kCGWindowNumber]=true
      if w.kCGWindowLayer==0 then
        local b=w.kCGWindowBounds
        signature[#signature+1]=table.concat({w.kCGWindowNumber,b.X,b.Y,b.Width,b.Height},':')
      end
    end
    if not sw or not visible[sw:id()] then last,absent,pair=nil,nil,nil; return end
    signature=table.concat(signature,',')..':'..tostring(ax and #ax)
    if signature==last and not absent then return end
    last=signature
    local raw=yabai('query --windows --window '..sw:id()); local s=raw and hs.json.decode(raw)
    if not s or s['is-floating'] then return end
    raw=yabai('query --windows --space '..s.space); if not raw then return end
    local tiles,z=0,nil
    for _,w in ipairs(hs.json.decode(raw) or {}) do
      if not w['is-floating'] and not w['is-minimized'] and not w['is-hidden'] and not w['is-sticky'] then
        if w['has-fullscreen-zoom'] or w['has-parent-zoom'] or w['is-native-fullscreen'] or w['stack-index']>0 then return end
        tiles=tiles+1
        if w.app=='Zen' then z=w end
        -- Two stable samples on Settings' visible Space, absent from BOTH AX and WindowServer.
        if kp and w.pid==kp:pid() and ax and #ax==0 and not visible[w.id] and w.subrole=='AXStandardWindow' then
          if absent==w.id then
            -- Minimized windows leave BSP and return to tiling when reopened; never force one onscreen.
            yabai('window '..w.id..' --minimize'); absent=nil
          else absent=w.id end
          return
        end
      end
    end
    absent=nil
    if tiles~=2 or not z or not visible[z.id] then pair=nil; return end
    local ids=s.id..':'..z.id
    if pair~=ids and s['split-type']=='vertical' and s.frame.x>z.frame.x then
      if yabai('window '..s.id..' --swap '..z.id) then last=nil end
      pair=ids; return
    end
    pair=ids
    local gap=tonumber(yabai('config --space '..s.space..' window_gap'))
    local dx=gap and M.excess(s,z,gap)
    if dx and dx>2 then yabai('window '..s.id..' --resize right:-'..dx..':0') end
  end)
end
return M
