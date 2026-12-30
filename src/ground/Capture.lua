local function setOwner(field, side)
    field:autoCapture(false)
    field:setCoalition(side)
end

-- launches is keyed by aircraft ID, so additional crew do not count twice.
local function samplePlayers()
    local points={[RED]={},[BLUE]={}}
    for _,flight in pairs(launches) do
        if not flight.denied then
            local group=points[flight.side]
            group[#group+1]=flight.plane:getPoint()
        end
    end
    return points
end

-- Each field is independent. Leaving it only resets an unfinished hold.
local function updateDefenders(site, points)
    local center, nearby, inside = site.base:getPoint(), 0, false
    for _, p in ipairs(points) do
        local d = (p.x-center.x)^2 + (p.z-center.z)^2
        if d <= alertRadius^2 then nearby = nearby + 1 end
        if d <= radius^2 then inside = true end
    end
    site.nearby = nearby
    if not site.guards then
        if nearby == 0 and not site.attacked then return false end
        site.guards = {}
        site.guardCount = math.max(4, math.min(#redTypes, 2+nearby))
    end
    if #site.guards < site.guardCount then
        for i=#site.guards+1,site.guardCount do
            local name = "Coast-Guard-" .. site.id .. "-" .. i .. "-" .. site.generation
            local types = site.owner == BLUE and blueTypes or redTypes
            spawnVehicle(site, name, types[i], site.positions[i+1], i+1)
            site.guards[i] = name
        end
        Convoy.replace(site)
        env.info("[Coastline] alerted " .. site.name .. " guards=" .. site.guardCount)
    end
    local remaining = site.aaCount + (site.convoy and site.convoy.arrived or 0)
    for _,name in ipairs(site.guards) do
        if living(name) then remaining = remaining+1 end
    end
    site.halt = remaining == 0
    return inside
end

local function capture(site, now)
    local side = enemy(site.owner)
    setOwner(site.base, side)
    if site.base:getCoalition() ~= side then return end
    site.owner, site.halt, site.attacked = side, false, nil
    site.generation = site.generation + 1
    site.guards, site.guardCount, site.nearby, site.holdStart = nil, nil, nil, nil
    -- The departing side's turnaround timer must not delay the new patrol.
    Patrol.retire(site)
    site.nextLaunch, site.nextParkingLog = now, nil
    site.players = 0
    -- Subsequent captures need new footprints beyond the first reserve.
    if site.generation > 1 then
        for i,h in ipairs(site.hangars) do
            if h.lost then site.replacements.hangars[i] = site.position(i) end
        end
        for i=1,3 do site.replacements.aa[i] = site.position(i+7) end
    end
    for i=2,8 do site.positions[i] = site.position(i+10) end
    refreshFacilities(site, now)
    deployAA(site, site.replacements.aa)
    updateAA(site)
    Convoy.replace(site)
    act.setUserFlag(1000+site.id, side)
    if core[site.id] and side ~= core[site.id] then
        winner = side
        act.setUserFlag(900, side == BLUE and 1 or 2)
        act.setUserFlag(side == BLUE and 910 or 920, 1)
        notice(sideName[side] .. "已攻占对方核心机场" .. site.label .. "，战役胜利。")
    end
    Patrol.plan()
    Patrol.update(site, now)
    env.info("[Coastline] " .. site.name .. " captured by " .. sideName[side] .. " hangars=" .. site.capacity ..
        " defenses=" .. site.aaCount .. " patrol=" .. Patrol.count(site))
    notice(site.label .. "已由" .. sideName[side] .. "接管。跑道开放，机库 " .. site.capacity .. "/" .. #site.hangars ..
        "，防空 " .. site.aaCount .. "。可从此场动态出生。")
end

local function updateCapture(site, now, inside)
    if not inside or not site.halt or Patrol.count(site) > 0 then
        if site.holdStart then notice(site.label .. "占领中断，计时已重置。") end
        site.holdStart = nil
    elseif not site.holdStart then
        site.holdStart = now
        notice(site.label .. "已清场，" .. sideName[enemy(site.owner)] .. "在 6 公里内连续停留 60 秒即可接管。")
    elseif now-site.holdStart >= holdSeconds then
        capture(site, now)
    end
end
