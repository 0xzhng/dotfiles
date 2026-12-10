-- Exercise a native drag/release without moving a real window.
local handler, poll, mark, command
local now=0
local function tile(id,x,y,w,h,child)
  return {id=id,frame={x=x,y=y,w=w,h=h},subrole='AXStandardWindow',['stack-index']=0,['split-child']=child}
end
local function simulate(center)
  local tiles={tile(1,0,0,400,600,'first_child'),tile(2,410,0,400,290,'first_child'),tile(3,410,300,400,300,'second_child')}
  local target={X=410,Y=300,Width=400,Height=300}; local windows={}
  local c={}; function c:level() return self end; c.clickActivating=c.level; c.hide=c.level; c.show=c.level
  function c:frame(f) mark=f; return self end
  hs={canvas={new=function() return c end},eventtap={event={types={leftMouseDragged=6}},new=function(_,fn) handler=fn;return {start=function() end} end,checkMouseButtons=function() return {} end},
    timer={secondsSinceEpoch=function() return now end,doEvery=function(_,fn) poll=fn; return {stop=function() end} end,doAfter=function(_,fn) fn() end},window={list=function() return windows end},
    execute=function(cmd) if cmd:find('--toggle split',1,true) then command=cmd end;return '',true end,json={decode=function() return tiles end}}
  dofile('dwindle-drag.lua'); command=nil
  local function drag(x,y) handler({getFlags=function() return {alt=true} end,location=function() return {x=x,y=y} end}) end
  drag(500,100); windows={{kCGWindowOwnerName='yabai',kCGWindowBounds=target},{kCGWindowOwnerName='Test',kCGWindowLayer=0,kCGWindowNumber=3,kCGWindowBounds=target}}
  drag(center and 610 or 800,450); poll()
  if center then assert(mark.w==10) else assert(mark.w==48 and mark.y>580) end
  now=now+1; windows={}; tiles={tile(1,0,0,400,600,'first_child'),tile(3,410,0,195,600,'first_child'),tile(2,615,0,195,600,'second_child')}; poll()
  assert(center and command==nil or not center and command:match('window 3 %-%-toggle split$'))
end
simulate(false); simulate(true); print('Sibling edge cue, nested split correction and center swap passed.')
