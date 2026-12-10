-- Read yabai's actual target during a modifier drag; never consume mouse input.
local yabai = '/opt/homebrew/bin/yabai'
local amber = {red=.77, green=.60, blue=.32, alpha=.90}
local cue = hs.canvas.new({x=0,y=0,w=8,h=8}):level('overlay'):clickActivating(false)
cue[1] = {type='rectangle', action='fill', roundedRectRadii={xRadius=3,yRadius=3}, fillColor=amber}
local timer, target, side, lastPoint, lastDrag, startTiles, source

local function tilesHere()
  local raw,ok=hs.execute(yabai..' -m query --windows --space')
  local tiles={}
  for _,v in ipairs(ok and hs.json.decode(raw) or {}) do
    if v.subrole=='AXStandardWindow' and not v['is-floating'] and not v['is-minimized']
      and not v['is-sticky'] and not v['is-hidden'] then
      if v['has-fullscreen-zoom'] or v['has-parent-zoom'] or v['stack-index']>0 then return {} end
      tiles[#tiles+1]=v
    end
  end
  return tiles
end

local function direction(f,p)
  local x,y = (p.x-f.X)/f.Width, (p.y-f.Y)/f.Height
  if x<0 or x>1 or y<0 or y>1 then return end
  if x>=.25 and x<.75 and y>=.25 and y<.75 then return 'center' end
  if math.abs(y-.5)>=math.abs(x-.5) then return y<.5 and 'top' or 'bottom' end
  return x<.5 and 'left' or 'right'
end

local function draw(p)
  local wins = hs.window.list(true)
  local f
  for _,w in ipairs(wins) do
    local b=w.kCGWindowBounds
    if w.kCGWindowOwnerName=='yabai' and direction(b,p) then f=b; break end
  end
  if not f then return false end
  target=nil
  for _,w in ipairs(wins) do
    local b=w.kCGWindowBounds
    if w.kCGWindowLayer==0 and w.kCGWindowOwnerName~='borders' and w.kCGWindowOwnerName~='yabai'
      and b.X==f.X and b.Y==f.Y and b.Width==f.Width and b.Height==f.Height then
      target=w.kCGWindowNumber; break
    end
  end
  side=direction(f,p)
  local x,y=f.X+f.Width/2,f.Y+f.Height/2
  local w,h=10,10
  local cueSide=side
  -- If the two remaining tiles sit side by side, a lateral insertion would make three columns.
  if #startTiles==3 and source and target and source~=target and (side=='left' or side=='right') then
    for _,v in ipairs(startTiles) do
      local b=v.frame
      if v.id~=target and v.id~=source and (b.x+b.w<=f.X+1 or f.X+f.Width<=b.x+1) then
        cueSide=side=='left' and 'top' or 'bottom'
      end
    end
  end
  if cueSide=='left' or cueSide=='right' then
    x=cueSide=='left' and f.X+6 or f.X+f.Width-6; w,h=4,48
  elseif cueSide=='top' or cueSide=='bottom' then
    y=cueSide=='top' and f.Y+6 or f.Y+f.Height-6; w,h=48,4
  end
  cue:frame({x=x-w/2,y=y-h/2,w=w,h=h}):show()
  return true
end

local function finish()
  local id,edge,dragged=target,side,source
  timer:stop(); timer,target,side,lastPoint=nil,nil,nil,nil; cue:hide()
  if not dragged or not id or dragged==id or (edge~='left' and edge~='right') then return end
  -- Wait for yabai to finish the drop. Rotate only the dropped pair, never the root.
  hs.timer.doAfter(.15,function()
    local tiles=tilesHere()
    local byId={}
    for _,v in ipairs(tiles) do byId[v.id]=v end
    if #tiles~=3 or not byId[id] or not byId[dragged] then return end
    if byId[id]['split-child']==byId[dragged]['split-child'] then return end
    table.sort(tiles,function(a,b) return a.frame.x<b.frame.x end)
    for i=2,3 do
      local a,b=tiles[i-1].frame,tiles[i].frame
      if math.abs(a.y-b.y)>1 or math.abs(a.h-b.h)>1 or a.x+a.w>b.x+1 then return end
    end
    hs.execute(yabai..' -m window '..id..' --toggle split')
  end)
end

local tap=hs.eventtap.new({hs.eventtap.event.types.leftMouseDragged},function(e)
  if not e:getFlags().alt then return false end
  lastPoint=e:location(); lastDrag=hs.timer.secondsSinceEpoch()
  if not timer then
    startTiles=tilesHere(); source=nil
    for _,v in ipairs(startTiles) do
      local b=v.frame
      if lastPoint.x>=b.x and lastPoint.x<b.x+b.w and lastPoint.y>=b.y and lastPoint.y<b.y+b.h then
        source=v.id; break
      end
    end
    timer=hs.timer.doEvery(.04,function()
      if draw(lastPoint) then return end
      if hs.eventtap.checkMouseButtons().left then
        target,side=nil,nil; cue:hide()
      elseif hs.timer.secondsSinceEpoch()-lastDrag>=.12 then finish() end
    end)
  end
  return false
end):start()
return tap
