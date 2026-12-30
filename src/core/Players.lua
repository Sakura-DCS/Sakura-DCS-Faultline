-- Dynamic aircraft have no preassigned slot IDs. Pin each live airframe
-- to its first parking location, even after takeoff or a change of owner.
local launches = {}
local function departure(u)
    local pos, nearest, limit = u:getPoint(), nil, 120^2
    -- Tbilisi and Soganlug overlap within the capture radius.
    for _, site in ipairs(fields) do
        for _, stand in ipairs(site.stands) do
            local d = (pos.x-stand.x)^2 + (pos.z-stand.z)^2
            if d < limit then nearest, limit = site, d end
        end
    end
    if nearest then return nearest end
    limit = radius * radius
    for _, site in ipairs(fields) do
        local p = site.base:getPoint()
        local d = (pos.x-p.x)^2 + (pos.z-p.z)^2
        if d < limit then nearest, limit = site, d end
    end
    return nearest
end

local function countPlayers()
    local live, fresh = {}, {}
    for _, site in ipairs(fields) do site.players = 0 end
    for _, side in ipairs({BLUE, RED}) do
        for _, u in ipairs(coalition.getPlayers(side) or {}) do
            if u:isExist() and u:getLife() > 0 and u:getPlayerName() then
                local id = u:getID()
                if not live[id] then
                    local flight = launches[id]
                    if not flight then
                        flight = {site=departure(u), side=side}
                        fresh[#fresh+1] = flight
                    elseif flight.site and flight.site.owner == side and not flight.denied then
                        flight.site.players = flight.site.players + 1
                    end
                    flight.pilot, flight.plane = u:getPlayerName(), u
                    live[id] = flight
                end
            end
        end
    end
    -- Give existing flights priority when a hangar is lost.
    for _, flight in ipairs(fresh) do
        local s = flight.site
        if not s or s.owner ~= flight.side or s.base:getCoalition() ~= flight.side then
            flight.denied = "请选择己方作战机场。"
        elseif s.closed then
            flight.denied = s.label .. "跑道关闭。"
        elseif s.players + Patrol.count(s) + Patrol.extra(s) >= s.capacity then
            flight.denied = s.label .. "出动名额已满。"
        else
            s.players = s.players + 1
        end
    end
    launches = live
end

-- Host hooks read these functions in the mission scripting environment.
function IronCoastCheckSpawns()
    countPlayers()
    for _, flight in pairs(launches) do
        if flight.denied then return "DENY " .. flight.denied .. "\n" .. flight.pilot end
    end
    return "OK"
end

function IronCoastPlayers(id, side)
    for _, site in ipairs(fields) do
        if site.id == id and site.owner == side then return site.players end
    end
    return -1
end
