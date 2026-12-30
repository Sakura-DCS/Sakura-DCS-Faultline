-- Run in Faultline with Lua 5.1. Exercise the server callbacks without DCS.
local hooks,side,moved,messages=nil,0,0,0
local file="C:\\Missions\\Caucasus-Faultline.miz"
DCS={
    isServer=function() return true end,
    isMultiplayer=function() return true end,
    getMissionFilename=function() return file end,
    setUserCallbacks=function(h) hooks=h end,
    getRealTime=function() return 10 end,
}
net={
    log=function() end,
    get_slot=function() return side,"" end,
    get_player_info=function() return "pilot" end,
    get_player_list=function() return {7} end,
    dostring_in=function() return "OK" end,
    force_player_slot=function(id,s,slot)
        assert(id==7 and s==0 and slot=="")
        side,moved=0,moved+1
    end,
    send_chat_to=function(text,id)
        assert(id==7 and text:find("跑道关闭",1,true))
        messages=messages+1
    end,
}
dofile("hooks/FaultlineSlots.lua")
assert(not hooks.onPlayerTryChangeCoalition and not hooks.onPlayerTryChangeSlot)
for i=1,2 do
    side=i
    hooks.onMissionLoadBegin()
    hooks.onSimulationFrame()
    assert(side==i)
    net.dostring_in=function() return "DENY 跑道关闭\npilot" end
    hooks.onMissionLoadBegin()
    hooks.onSimulationFrame()
    assert(side==0 and moved==i and messages==i)
    net.dostring_in=function() return "OK" end
end
file="Caucasus-Coastline-2-5.miz"
net.dostring_in=function() error("unrelated mission") end
hooks.onMissionLoadBegin()
hooks.onSimulationFrame()
assert(moved==2)
print("PASS: red and blue slot checks")
