local fit=dofile('settings-tile.lua').excess
local function tile(x,y,w,h) return {frame={x=x,y=y,w=w,h=h},['split-type']='vertical'} end
local settings=tile(17,55,723,1097)
assert(fit(settings,tile(908,55,875,1097),16)==152)
assert(fit(settings,tile(757,55,1025,1097),16)==1)
assert(not fit(settings,tile(17,612,875,540),16))
print('Settings divider geometry passed')
-- An offscreen tray window alone is insufficient: require an empty AX list, the same PID and two samples.
local tick, commands, axCount, onScreen=nil,{},0,false
local settings={id=10,space=2,app='System Settings',frame={x=0,y=0,w=723,h=800},['stack-index']=0}
local kp={id=20,pid=22,app='KeePassXC',subrole='AXStandardWindow',['stack-index']=0}
local bounds={X=0,Y=0,Width=723,Height=800}
hs={timer={doEvery=function(_,fn) tick=fn end},eventtap={checkMouseButtons=function() return {} end},
  application={get=function(name) return name=='com.apple.systempreferences' and {mainWindow=function() return {id=function() return 10 end} end} or {pid=function() return 22 end} end},
  axuielement={applicationElement=function() return {attributeValue=function() return axCount==0 and {} or {true} end} end},
  window={list=function() local v={{kCGWindowLayer=0,kCGWindowNumber=10,kCGWindowBounds=bounds}}; if onScreen then v[2]={kCGWindowLayer=0,kCGWindowNumber=20,kCGWindowBounds=bounds} end; return v end},
  execute=function(cmd) commands[#commands+1]=cmd; return cmd,true end,
  json={decode=function(cmd) return cmd:match('%-%-space 2') and {settings,kp} or settings end}}
local function check(ax,visible,shouldMinimize)
  commands={}; axCount,onScreen=ax,visible; dofile('settings-tile.lua').start(); tick(); assert(not table.concat(commands):find('--minimize',1,true)); tick()
  assert((table.concat(commands):find('window 20 --minimize',1,true)~=nil)==shouldMinimize)
end
check(0,true,false); check(1,false,false); check(0,false,true)
print('Hidden tray checks passed')
