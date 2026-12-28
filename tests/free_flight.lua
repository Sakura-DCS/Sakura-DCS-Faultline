-- Run from Faultline with Lua 5.1. Simulate DCS, including the runway shot timer.
local attacker = attacker or 1
local function noop() end
local now,flags,units,statics,pilots,bases,handlers=0,{},{},{},{},{},{}
local shot
timer={getTime=function() return now end,scheduleFunction=function(fn,arg,t)
    if arg then shot=function() fn(arg,t) end end
end}
env={info=noop,error=error,warning=error}
trigger={action={outTextForCoalition=noop,outTextForGroup=noop,
    setUserFlag=function(k,v) flags[k]=v end}}
missionCommands=nil  -- The mission must run with no custom F10 commands.
Object={Category={SCENERY=1}}
Weapon={Category={BOMB=3,ROCKET=2,MISSILE=1}}
world={VolumeType={SPHERE=1},event={S_EVENT_BIRTH=1,S_EVENT_SHOT=2,S_EVENT_HIT=3},searchObjects=noop,
    addEventHandler=function(h) handlers[#handlers+1]=h end,getAirbases=function() return bases end}
Airbase={Category={AIRDROME=0}}
country={id={USA=2,RUSSIA=0}}
atmosphere={getWind=function() return {x=0,z=0} end}
land={SurfaceType={LAND=1},getSurfaceType=function() return 1 end,getHeight=function() return 0 end,
    getIP=function(p) return p end,getClosestPointOnRoads=function(_,x,y) return x,y end,
    findPathOnRoads=function(_,x,y,u,v) return {{x=x,y=y},{x=u,y=v}} end}
Group={Category={GROUND=2,AIRPLANE=0}}
Unit={getByName=function(n) return units[n] end}
StaticObject={getByName=function(n) return statics[n] end}
coalition={side={BLUE=2,RED=1},getPlayers=function(side) local list={} for _,p in ipairs(pilots) do if p.side==side then list[#list+1]=p end end return list end}
local function object(row)
    local o={life=100,pos={x=row.x,y=0,z=row.y}}
    function o:isExist() return not self.removed end
    function o:getLife() return self.life end
    function o:getLife0() return 100 end
    function o:getPoint() return self.pos end
    function o:getFuel() return 1 end
    function o:getVelocity() return {x=0,y=0,z=0} end
    function o:inAir() return false end
    function o:destroy() assert(self.life>0,"destroying wreck") self.removed=true end
    return o
end
function coalition.addStaticObject(side,row)
    assert(not statics[row.name],"reused static")
    statics[row.name]=object(row)
    return statics[row.name]
end
function coalition.addGroup(side,category,data)
    local ctrl={setOption=noop,setOnOff=function(c,v) c.on=v end,setTask=function(c,t) c.task=t end}
    local g={units={},getController=function() return ctrl end,isExist=function() return true end}
    function g:destroy()
        for _,u in ipairs(self.units) do if u.life>0 then u:destroy() end end
    end
    function g:getUnits() return self.units end
    for i,row in ipairs(data.units) do
        assert(not units[row.name],"reused unit")
        local u=object(row)
        units[row.name],g.units[i]=u,u
    end
    return g
end

FieldConfig=dofile("data/fields.lua")
FieldOrder,AirfieldData,HeavyStands={}, {}, {}
Scenario,MissionTitle={log="test",start=0},"Faultline"
for id,spec in pairs(FieldConfig) do
    FieldOrder[spec.rank]=id
    local b={id=id,pos={x=50000*id,y=0,z=0},autoCapture=noop}
    function b:getName() return "base"..self.id end
    function b:getID() return self.id end
    function b:getDesc() return {category=0} end
    function b:getPoint() return self.pos end
    function b:getCoalition() return self.side end
    function b:setCoalition(v) self.side=v end
    function b:getRunways() return {{course=0,position=self.pos,length=2500,width=45}} end
    function b:getParking()
        local p={}
        for i=1,6 do
            p[i]={Term_Index=i,Term_Type=72,vTerminalPos={x=self.pos.x+40*i,y=0,z=150}}
        end
        return p
    end
    bases[id]=b
    AirfieldData[id]={id=id,name=b:getName(),zh=b:getName(),icao="T"..id,length_m=2500}
end
local function modules()
    local scripts={}
    for _,name in ipairs({"SiteLayout","AirTasking","AirOps","AirLoads","Patrol","Runway","Awacs","Carrier","Ground","Convoy","Coastline"}) do
        local f=assert(io.open(name..".lua"))
        scripts[#scripts+1]=f:read("*a")
        f:close()
    end
    return table.concat(scripts,"\n")
end
local script=... or modules()
local fields,tick=assert(loadstring(script.."\nreturn fields,tick"))()
local sites={}
for _,s in ipairs(fields) do
    sites[s.id]=s
    assert(s.aaCount==3 and s.capacity==FieldConfig[s.id].hangars)
    assert(s.owner==((s.id>=22) and 2 or 1))
end
assert(#fields==21)

local function advance(dt)
    for i=5,dt,5 do now=now+5 tick(now) end
end
local function addPilot(id,base,side)
    local u=object({})
    u.side=side
    u.pos=bases[base].pos
    function u:getID() return id end
    function u:getTypeName() return "F-14B" end
    function u:getGroup() return self end
    function u:getPlayerName() return "pilot"..id end
    pilots[#pilots+1]=u
    return u
end
local function bomb(s,mass,target,offset,category)
    local pos=target and statics[target.name].pos or s.base.pos
    local w=object({x=pos.x,y=pos.z+(offset or 0)})
    w.pos.y=1
    function w:getVelocity() return {x=0,y=-20,z=0} end
    function w:getDesc()
        local warhead=type(mass)=="table" and mass or {explosiveMass=mass}
        return {category=category or 3,warhead=warhead,mass=9999}
    end
    shot=nil
    for _,h in ipairs(handlers) do h:onEvent({id=2,weapon=w}) end
    if not shot then return false end
    if target and not offset then
        local hit={id=3,weapon=w,target={getName=function() return target.name end}}
        for _,h in ipairs(handlers) do h:onEvent(hit) h:onEvent(hit) end
    end
    w.removed=true
    shot()
    return true
end
local function clear(s)
    for _,d in ipairs(s.defenses) do units[d.name].life=0 end
    for _,n in ipairs(s.guards) do units[n].life=0 end
    if s.patrol then
        for _,u in ipairs(s.patrol.group:getUnits()) do u.life=0 end
    end
end

local red,blue=addPilot(1,12,1),addPilot(2,31,2)
assert(IronCoastCheckSpawns()=="OK")
advance(5)
assert(sites[12].players==1 and sites[31].players==1)
assert(not sites[12].guards and not sites[31].guards)
for side=1,2 do
    addPilot(3,side==1 and 31 or 12,side)
    assert(IronCoastCheckSpawns():match("^DENY"))
    table.remove(pilots)
end
local function seize(p,s)
    local origin=p.pos
    p.pos=s.base.pos
    advance(5)
    assert(s.guards and s.owner~=p.side)
    clear(s)
    advance(5)
    assert(s.holdStart)
    p.pos=origin
    advance(5)
    assert(not s.holdStart)
    p.pos=s.base.pos
    advance(60)
    assert(s.owner~=p.side and not flags[900])
    advance(5)
    assert(s.owner==p.side and s.base.side==p.side and s.aaCount==3 and s.convoy.side==p.side)
    p.pos=origin
end
local a=sites[20]
local h=a.hangars[1]
local ruins=statics[h.name]
assert(not bomb(a,nil) and not bomb(a,0))
bomb(a,2000,nil,50)
assert(a.runway==1200 and not a.closed)
bomb(a,100,h)
assert(h.hp==150 and a.hangars[2].hp==250 and a.capacity==4)
ruins.life=0
advance(5)
assert(h.hp==150 and statics[h.name].life==100 and a.capacity==4)
bomb(a,{shapedExplosiveMass=149},h,10,2)
assert(h.hp==1 and not h.lost and a.capacity==4)
bomb(a,1,h,0,1)
assert(h.hp==0 and h.lost and a.capacity==3)
for i=1,10 do bomb(a,100) end
assert(a.runway==200 and not a.closed and flags.IRON_RUNWAY_20==1)
bomb(a,199)
assert(a.runway==1 and not a.closed)
bomb(a,1)
assert(a.closed and flags.IRON_FREE_20==1 and flags.IRON_RUNWAY_20==2)
advance(5)
assert(a.closed and a.capacity==3)
seize(blue,a)
assert(not a.closed and a.runway==1200 and h.hp==250 and a.capacity==4 and ruins:isExist() and not flags[900])
seize(red,a)
seize(blue,a)
assert(not flags[900])
if attacker==1 then
    seize(red,sites[31])
    assert(flags[900]==2 and flags[920]==1 and not flags[910])
else
    seize(blue,sites[12])
    assert(flags[900]==1 and flags[910]==1 and not flags[920])
end
local r=sites[29]
bomb(r,10)
advance(900)
assert(r.runway==1200 and not r.closed)
bomb(r,1201)
assert(r.closed and flags.COASTLINE_TBILISI_CLOSED==1)
advance(10)
bomb(r,50)
advance(895)
assert(r.closed)
advance(5)
assert(r.runway==1200 and not r.closed and flags.COASTLINE_TBILISI_CLOSED==0)
print("PASS: payload, deduplication, thresholds, visual replacement, repair and reset")
print("PASS: both sides, recapture, hold reset and core victory",attacker)
