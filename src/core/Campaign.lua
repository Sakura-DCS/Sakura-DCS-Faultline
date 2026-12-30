local airbases = {}
for _,base in pairs(world.getAirbases()) do
    if base:getDesc().category == Airbase.Category.AIRDROME then airbases[base:getID()] = base end
end
for _, site in ipairs(fields) do
    site.generation, site.runway = 0, runwayHP
    site.base = assert(airbases[site.id] or Airbase.getByName(site.name), "Missing airbase " .. site.name)
    site.name = site.base:getName()
    setOwner(site.base, site.owner)
    SiteLayout.prepare(site, FieldConfig[site.id], HangarTemplates)
    site.hangars = {}
    site.capacity, site.players = 0, 0
    deployAA(site)
    if homeFlags[site.id] then act.setUserFlag(homeFlags[site.id], 0) end
    for i=1,FieldConfig[site.id].hangars do
        site.hangars[i] = {name="Hangar-" .. site.id .. "-" .. i, rebuild=0, hp=hangarHP}
    end
end
world.addEventHandler({onEvent=function(_, event)
    if event.id == world.event.S_EVENT_BIRTH and event.initiator and event.initiator.getID then
        launches[event.initiator:getID()] = nil
    end
end})
Runway.init(fields, HangarTemplates, onHit, onHangar)
Carrier.init()
AirOps.init(fields)
Patrol.init(fields)
Awacs.init(fields)
Convoy.init(fields, living, radius)
local nextReport = 0
local function tick(now)
    local total, airborne, hangars, defenses = 0, 0, 0, 0
    Carrier.update(now)
    Awacs.update(now)
    Ground.update(now)
    countPlayers()
    local points = samplePlayers()
    for _, site in ipairs(fields) do
        infrastructure(site, now)
        updateAA(site)
        Convoy.update(site, now)
        -- Ground losses stop replacement flights before the launch check.
        local inside = updateDefenders(site, points[enemy(site.owner)])
        Patrol.update(site, now)
        if not winner then updateCapture(site, now, inside) end
        hangars = hangars + site.capacity
        defenses = defenses + site.aaCount
        total = total + Patrol.count(site)
        if site.patrol then airborne = airborne + site.patrol.airCount end
    end
    if now >= nextReport then
        env.info("[Coastline] airfields=" .. #fields .. " hangars=" .. hangars .. " defenses=" .. defenses ..
            " CAP(total/air)=" .. total .. "/" .. airborne ..
            " support(total/air/station) AWACS=" .. Awacs.count(true) .. " tanker=" .. Awacs.count(false) ..
            " t=" .. math.floor(now))
        env.info("[Coastline] carriers "..Carrier.summary())
        env.info("[IronAir] BLUE "..Patrol.report(BLUE).." RED "..Patrol.report(RED))
        nextReport=now+(now<1200 and 60 or 300)
    end
    Patrol.sorties(now)
    syncAirfields()
    Convoy.dispatchPending(now)
end
local function run(_, now)
    local ok, why = pcall(tick, now)
    if not ok then
        env.error("[Coastline] " .. tostring(why))
        return now + 30
    end
    return now + (winner and 15 or step)
end
env.info("[Coastline] ready: " .. MissionTitle .. ", PvP, 21 fields, two carriers")
env.info("[Coastline] weather " .. Scenario.log)
timer.scheduleFunction(run, nil, run(nil, timer.getTime()))
