local fields, HangarTemplates = {}, {}
for i,id in ipairs(FieldOrder) do
    local a = AirfieldData[id]
    fields[i] = {id=id, name=a.name, label=a.zh, owner=FieldConfig[id].owner=="BLUE" and BLUE or RED}
end
local winner
-- Campaign balance values, in DCS explosive payload points.
local runwayHP, hangarHP = 1200, 250
local repairTime = 15 * 60
local homeFlags = {[29]="COASTLINE_TBILISI_CLOSED", [12]="COASTLINE_ANAPA_CLOSED"}
-- Keep telemetry out of chat and off the players' HUDs. Zero means no data.
local function availableSlots(s)
    if s.closed then return 0 end
    return math.max(0, s.capacity - Patrol.count(s) - Patrol.extra(s) - s.players)
end
local function syncAirfields()
    for _,s in ipairs(fields) do
        local free = availableSlots(s)
        local state = s.closed and 2 or 1
        if s.sentCapacity ~= s.capacity or s.sentFree ~= free or s.sentState ~= state then
            act.setUserFlag("IRON_CAPACITY_"..s.id, s.capacity+1)
            act.setUserFlag("IRON_FREE_"..s.id, free+1)
            act.setUserFlag("IRON_RUNWAY_"..s.id, state)
            s.sentCapacity,s.sentFree,s.sentState = s.capacity,free,state
        end
    end
end
local function notice(text)
    for _, side in ipairs({BLUE, RED}) do act.outTextForCoalition(side, text, 10, false) end
end

local function onHit(site, damage)
    local now = timer.getTime()
    if site.reopen and now >= site.reopen then
        site.runway, site.closed = runwayHP, false
        if homeFlags[site.id] then act.setUserFlag(homeFlags[site.id], 0) end
    end
    site.attacked, site.reopen = true, now + repairTime
    site.runway = math.max(0, site.runway - damage)
    env.info("[Faultline] "..site.name.." runway HP="..site.runway)
    if site.runway == 0 and not site.closed then
        site.closed = true
        if homeFlags[site.id] then act.setUserFlag(homeFlags[site.id], 1) end
        notice(site.label .. "跑道关闭。暂停起飞，最后一次有效命中 15 分钟后修复。")
    end
    syncAirfields()
end

local function onHangar(site, h, damage)
    site.attacked = true
    h.hp = math.max(0, h.hp - damage)
    env.info("[Faultline] "..h.name.." HP="..h.hp)
    if h.hp > 0 then return end
    h.lost = true
    if h.seen then site.capacity = math.max(0, site.capacity - 1) end
    syncAirfields()
    notice(site.label .. "一座机库失效。本场玩家与 AI 合计上限降至 " .. site.capacity .. " 架。")
    local obj = StaticObject.getByName(h.name)
    if obj and obj:isExist() and obj:getLife() > 0 then obj:destroy() end
end

local function rebuildHangar(site, hangar)
    local data = {dead=false}
    for k, v in pairs(HangarTemplates[hangar.name]) do data[k] = v end
    local nation = site.owner == BLUE and country.id.USA or country.id.RUSSIA
    -- A retry may find that the previous creation actually succeeded.
    local old = StaticObject.getByName(hangar.name)
    if old and old:isExist() then
        if old:getLife() > 0 then return old end
        return nil
    end
    return coalition.addStaticObject(nation, data)
end

local function infrastructure(site, now)
    if site.reopen and now >= site.reopen then
        local closed = site.closed
        site.runway, site.closed, site.reopen = runwayHP, false, nil
        if homeFlags[site.id] then
            act.setUserFlag(homeFlags[site.id], 0)
        end
        if closed then notice(site.label .. "跑道已修复。") end
        env.info("[Coastline] runway repaired " .. site.name)
    end
    local capacity = 0
    for i, hangar in ipairs(site.hangars) do
        if not hangar.lost then
            -- DCS can destroy the visual model before the campaign HP runs out.
            -- Preserve the same logical hangar, HP and slot across model changes.
            local current = StaticObject.getByName(hangar.name)
            if hangar.seen and not hangar.rebuild and
               (not current or not current:isExist() or current:getLife() <= 0) then
                local data = HangarTemplates[hangar.name]
                local ok, point = pcall(site.position, 20 + i)
                if not ok then
                    env.warning("[Faultline] no free replacement position for "..hangar.name)
                    point = {data.x, data.y}
                end
                HangarTemplates[hangar.name] = nil
                hangar.models = (hangar.models or 0) + 1
                hangar.name = "Hangar-"..site.id.."-"..i.."-"..site.generation.."-m"..hangar.models
                data.name, data.x, data.y = hangar.name, point[1], point[2]
                HangarTemplates[hangar.name] = data
                hangar.rebuild = now
            end
            if hangar.rebuild and now >= hangar.rebuild then
                local ok, obj = pcall(rebuildHangar, site, hangar)
                if ok and obj then
                    hangar.rebuild, hangar.seen = nil, true
                else
                    hangar.rebuild = now + 15
                    env.warning("[Coastline] retry rebuild " .. hangar.name .. " " .. tostring(obj))
                end
            end
            if hangar.seen then capacity = capacity + 1 end
        end
    end
    site.capacity = capacity
end

-- Never reuse a dead object's name or its footprint. Re-flag only intact
-- hangars in place. The original ruins stay outside the active roster.
local function refreshFacilities(site, now)
    site.closed, site.reopen, site.capacity, site.runway = false, nil, 0, runwayHP
    if homeFlags[site.id] then act.setUserFlag(homeFlags[site.id], 0) end
    for i, h in ipairs(site.hangars) do
        local old = StaticObject.getByName(h.name)
        local template = HangarTemplates[h.name]
        if not h.lost and old and old:isExist() and old:getLife() > 0 then
            old:destroy()
        else
            local point = site.replacements.hangars[i]
            template.x, template.y = point[1], point[2]
        end
        HangarTemplates[h.name] = nil
        h.name = "Hangar-" .. site.id .. "-" .. i .. "-" .. site.generation
        template.name = h.name
        HangarTemplates[h.name] = template
        h.seen, h.lost, h.rebuild, h.hp = false, false, now, hangarHP
    end
    infrastructure(site, now)
end

local function living(name)
    local u = Unit.getByName(name)
    if u and u:isExist() and u:getLife() > 0 then return u end
end

local function spawnVehicle(site, name, kind, pos, i, isAA)
    local x, y = pos[1], pos[2]
    local nation = site.owner == BLUE and country.id.USA or country.id.RUSSIA
    local data = {
        name=name .. "-grp", task="Ground Nothing", start_time=0, x=x, y=y,
        hidden=false, visible=false, route={}, tasks={}, units={{
            name=name, type=kind, skill="Average", x=x, y=y,
            heading=(i*2.3)%6.28, playerCanDrive=false,
        }},
    }
    local group = assert(coalition.addGroup(nation, Group.Category.GROUND, data), "Cannot create " .. name)
    Ground.register(site, group, name, kind, isAA == true)
end

-- These units persist even when the front moves or there are no players nearby.
local function deployAA(site, positions)
    site.defenses = {}
    for i, pos in ipairs(positions or FieldConfig[site.id].aa) do
        local name = "Coast-AA-" .. site.id .. "-" .. i .. "-" .. site.generation
        local kind = aaTypes[site.owner][i]
        spawnVehicle(site, name, kind, pos, i, true)
        site.defenses[i] = {name=name, kind=kind}
    end
end

local function updateAA(site)
    local n = 0
    for _, g in ipairs(site.defenses) do
        local u = living(g.name)
        if u then n = n + 1 end
    end
    if site.aaCount and n < site.aaCount then site.attacked = true end
    site.aaCount = n
    return n
end
