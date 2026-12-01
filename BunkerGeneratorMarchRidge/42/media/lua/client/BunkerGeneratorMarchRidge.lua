require "ISUI/ISCollapsableWindow"
require "ISUI/ISButton"
require "TimedActions/ISBaseTimedAction"

local STORAGE_TILE_NAMES = {}
local WORKING_TILE_NAMES = {}
for index = 64, 71 do
    STORAGE_TILE_NAMES["industry_02_" .. index] = true
end
for index = 72, 75 do
    WORKING_TILE_NAMES["industry_02_" .. index] = true
end
local MASTER_TILE_NAMES = {["industry_02_176"] = true}
local VENT_TILE_NAMES = {["rooftop_furniture_0"] = true}

local FACILITIES = {
    {
        id = "RiversideSchool",
        displayName = "Riverside School",
        master = {6485, 5449, -1},
        backend = {6485, 5449, -31},
        coverage = "underground",
        bounds = {6470, 5400, 6525, 5470, -2, 3},
        ventTiles = {
            ["6479,5454"] = true,
            ["6479,5455"] = true,
        },
    },
    {
        id = "RosewoodIndustrial",
        displayName = "Rosewood Industrial",
        master = {7961, 11274, 0},
        backend = {7961, 11274, -31},
        coverage = "surface",
        radius = 20,
        zMin = 0,
        zMax = 2,
        ventTiles = {
            ["7957,11278"] = true,
            ["7957,11279"] = true,
            ["7958,11278"] = true,
            ["7958,11279"] = true,
        },
    },
    {
        id = "MarchRidgeSchool",
        displayName = "March Ridge School",
        master = {9949, 12615, -4},
        backend = {9949, 12615, -31},
        coverage = "underground",
        bounds = {9910, 12590, 9990, 12670, -5, 0},
        areas = {
            {9910, 12590, 9990, 12670, -5, 0},
            {9988, 12635, 10018, 12682, 0, 2},
        },
        ventTiles = {
            ["9966,12633"] = true,
            ["9967,12633"] = true,
            ["9966,12634"] = true,
            ["9967,12634"] = true,
        },
    },
    {
        id = "PSDelilah",
        displayName = "PS Delilah",
        master = {2058, 5684, -1},
        backend = {2058, 5684, -31},
        coverage = "ship",
        bounds = {2010, 5665, 2090, 5715, -2, 2},
        intrinsicVentilation = true,
    },
    {
        id = "AnruisiUnderground",
        displayName = "Anruisi Underground Warehouse",
        master = {12569, 11564, -10},
        backend = {12569, 11564, -31},
        coverage = "underground",
        bounds = {12540, 11530, 12630, 11650, -11, 2},
    },
}

local STORAGE_CAPACITY = 500
local SURFACE_POWER_RADIUS = 20
local POWER_SCAN_INTERVAL = 30
local LARGE_GENERATOR_LOAD = 4.0
local STORAGE_FUEL_MOD_DATA_KEY = "BunkerGeneratorMarchRidgeStorageFuel"
local VENTILATION_MOD_DATA_KEY = "BunkerGeneratorMarchRidgeVentilation"
local DISCOVERED_FACILITIES_MOD_DATA_KEY = "BunkerGeneratorMarchRidgeDiscoveredFacilities"

_G.BunkerGeneratorMarchRidge = _G.BunkerGeneratorMarchRidge or {}
_G.BunkerGeneratorMarchRidgeExternalFacilities = _G.BunkerGeneratorMarchRidgeExternalFacilities or {}
local BunkerGeneratorMarchRidge = _G.BunkerGeneratorMarchRidge
local facilityStates = {}

for _, facility in ipairs(FACILITIES) do
    facilityStates[facility.id] = {
        lastPowered = false,
        tickCounter = 0,
    }
end

local function squareKey(x, y)
    return tostring(x) .. "," .. tostring(y)
end

local function startsWith(value, prefix)
    return string.sub(value, 1, string.len(prefix)) == prefix
end

local registeredFacilityIds = {}
for _, facility in ipairs(FACILITIES) do
    registeredFacilityIds[facility.id] = true
end

local function normalizeVentTiles(input)
    if not input then
        return nil
    end

    local result = {}
    for key, value in pairs(input) do
        if type(key) == "string" and value then
            result[key] = true
        elseif type(value) == "table" then
            local x = value.x or value[1]
            local y = value.y or value[2]
            if x and y then
                result[squareKey(x, y)] = true
            end
        end
    end
    return next(result) and result or nil
end

local function normalizeAreas(input)
    if not input then
        return nil
    end
    local result = {}
    for _, area in ipairs(input) do
        if area and area[1] and area[2] and area[3] and area[4] and area[5] and area[6] then
            result[#result + 1] = {
                area[1], area[2], area[3], area[4], area[5], area[6],
            }
        end
    end
    return #result > 0 and result or nil
end

local function registerFacility(config)
    if not config or not config.master or not config.master[1] or not config.master[2] or not config.master[3] then
        return nil
    end

    local id = config.id or ("Auto_" .. squareKey(config.master[1], config.master[2]) .. "_" .. config.master[3])
    if registeredFacilityIds[id] then
        return nil
    end

    local facility = {
        id = id,
        displayName = config.displayName or ("Generator " .. config.master[1] .. "," .. config.master[2]),
        master = {config.master[1], config.master[2], config.master[3]},
        backend = config.backend
            and {config.backend[1], config.backend[2], -31}
            or {config.master[1], config.master[2], -31},
        coverage = config.coverage or (config.master[3] < 0 and "underground" or "surface"),
        ventTiles = normalizeVentTiles(config.ventTiles),
        areas = normalizeAreas(config.areas),
        intrinsicVentilation = config.intrinsicVentilation == true,
    }

    if facility.coverage == "surface" then
        facility.radius = config.radius or SURFACE_POWER_RADIUS
        facility.zMin = config.zMin or config.master[3]
        facility.zMax = config.zMax or (facility.zMin + 1)
    else
        facility.bounds = config.bounds
            and {
                config.bounds[1],
                config.bounds[2],
                config.bounds[3],
                config.bounds[4],
                config.bounds[5],
                config.bounds[6],
            }
            or {
                config.master[1] - 50,
                config.master[2] - 50,
                config.master[1] + 50,
                config.master[2] + 50,
                math.max(-32, config.master[3] - 8),
                0,
            }
    end

    FACILITIES[#FACILITIES + 1] = facility
    facilityStates[facility.id] = {
        lastPowered = false,
        tickCounter = 0,
    }
    registeredFacilityIds[facility.id] = true
    return facility
end

BunkerGeneratorMarchRidge.RegisterFacility = registerFacility

for _, externalFacility in ipairs(_G.BunkerGeneratorMarchRidgeExternalFacilities) do
    registerFacility(externalFacility)
end

local function tileIsInSet(object, tileSet)
    if not object then
        return false
    end
    local spriteName = object:getSpriteName()
    local tileName = object:getTileName()
    return (spriteName and tileSet[spriteName]) or (tileName and tileSet[tileName]) or false
end

local function squareIsNearMaster(square, facility)
    if not square or square:getZ() ~= facility.master[3] then
        return false
    end
    return math.abs(square:getX() - facility.master[1]) <= 18
        and math.abs(square:getY() - facility.master[2]) <= 14
end

local function facilityForMasterSquare(square)
    if not square then
        return nil
    end
    for _, facility in ipairs(FACILITIES) do
        if square:getX() == facility.master[1]
            and square:getY() == facility.master[2]
            and square:getZ() == facility.master[3] then
            return facility
        end
    end
    return nil
end

local function facilityForStorageObject(object)
    if not object or not tileIsInSet(object, STORAGE_TILE_NAMES) then
        return nil
    end
    local square = object:getSquare()
    for _, facility in ipairs(FACILITIES) do
        if squareIsNearMaster(square, facility) then
            return facility
        end
    end
    return nil
end

local function facilityForVentSquare(square)
    if not square then
        return nil
    end
    local key = squareKey(square:getX(), square:getY())
    for _, facility in ipairs(FACILITIES) do
        if facility.ventTiles
            and square:getZ() == facility.master[3]
            and facility.ventTiles[key] then
            return facility
        end
    end
    return nil
end

local function squareHasTileSet(square, tileSet)
    if not square then
        return false
    end
    local objects = square:getObjects()
    if not objects then
        return false
    end
    for index = 0, objects:size() - 1 do
        if tileIsInSet(objects:get(index), tileSet) then
            return true
        end
    end
    return false
end

local function findBackendSquare(masterSquare)
    local cell = getCell()
    for radius = 0, 3 do
        for dx = -radius, radius do
            for dy = -radius, radius do
                local square = cell:getGridSquare(
                    masterSquare:getX() + dx,
                    masterSquare:getY() + dy,
                    masterSquare:getZ()
                )
                if square then
                    local objects = square:getObjects()
                    local hasFloor = false
                    local hasWall = false
                    for index = 0, objects:size() - 1 do
                        local name = objects:get(index):getSpriteName() or ""
                        hasFloor = hasFloor or startsWith(name, "floors_") or startsWith(name, "blends_")
                        hasWall = hasWall or startsWith(name, "walls_") or startsWith(name, "fixtures_doors")
                    end
                    if hasFloor and not hasWall then
                        return {square:getX(), square:getY(), square:getZ()}
                    end
                end
            end
        end
    end
    return {masterSquare:getX(), masterSquare:getY(), masterSquare:getZ()}
end

local function findAutoVentTiles(masterSquare)
    local cell = getCell()
    local best
    local bestDistance
    for x = masterSquare:getX() - 32, masterSquare:getX() + 31 do
        for y = masterSquare:getY() - 32, masterSquare:getY() + 31 do
            local z = masterSquare:getZ()
            local squares = {
                cell:getGridSquare(x, y, z),
                cell:getGridSquare(x + 1, y, z),
                cell:getGridSquare(x, y + 1, z),
                cell:getGridSquare(x + 1, y + 1, z),
            }
            if squares[1] and squares[2] and squares[3] and squares[4]
                and squareHasTileSet(squares[1], VENT_TILE_NAMES)
                and squareHasTileSet(squares[2], VENT_TILE_NAMES)
                and squareHasTileSet(squares[3], VENT_TILE_NAMES)
                and squareHasTileSet(squares[4], VENT_TILE_NAMES) then
                local distance = math.abs(x + 0.5 - masterSquare:getX())
                    + math.abs(y + 0.5 - masterSquare:getY())
                if not bestDistance or distance < bestDistance then
                    bestDistance = distance
                    best = {
                        [squareKey(x, y)] = true,
                        [squareKey(x + 1, y)] = true,
                        [squareKey(x, y + 1)] = true,
                        [squareKey(x + 1, y + 1)] = true,
                    }
                end
            end
        end
    end
    return best
end

local function saveDiscoveredFacility(facility)
    local saved = ModData.getOrCreate(DISCOVERED_FACILITIES_MOD_DATA_KEY)
    saved[facility.id] = {
        id = facility.id,
        displayName = facility.displayName,
        master = {facility.master[1], facility.master[2], facility.master[3]},
        backend = {facility.backend[1], facility.backend[2], facility.backend[3]},
        coverage = facility.coverage,
        bounds = facility.bounds,
        areas = facility.areas,
        radius = facility.radius,
        zMin = facility.zMin,
        zMax = facility.zMax,
        ventTiles = facility.ventTiles,
        intrinsicVentilation = facility.intrinsicVentilation,
    }
end

local function discoverFacilityFromMaster(masterSquare)
    local existing = facilityForMasterSquare(masterSquare)
    if existing then
        return existing
    end

    local cell = getCell()
    local storageCount = 0
    local workingCount = 0
    local minX, maxX = masterSquare:getX(), masterSquare:getX()
    local minY, maxY = masterSquare:getY(), masterSquare:getY()

    for x = masterSquare:getX() - 18, masterSquare:getX() + 18 do
        for y = masterSquare:getY() - 14, masterSquare:getY() + 14 do
            local square = cell:getGridSquare(x, y, masterSquare:getZ())
            if square then
                if squareHasTileSet(square, STORAGE_TILE_NAMES) then
                    storageCount = storageCount + 1
                end
                if squareHasTileSet(square, WORKING_TILE_NAMES) then
                    workingCount = workingCount + 1
                end
                if storageCount + workingCount > 0 then
                    minX, maxX = math.min(minX, x), math.max(maxX, x)
                    minY, maxY = math.min(minY, y), math.max(maxY, y)
                end
            end
        end
    end

    if storageCount < 4 or workingCount < 4 then
        return nil
    end

    local masterX = masterSquare:getX()
    local masterY = masterSquare:getY()
    local masterZ = masterSquare:getZ()
    local config = {
        id = "Auto_" .. squareKey(masterX, masterY) .. "_" .. masterZ,
        displayName = "Discovered Generator " .. masterX .. "," .. masterY .. ",z" .. masterZ,
        master = {masterX, masterY, masterZ},
        backend = findBackendSquare(masterSquare),
        ventTiles = findAutoVentTiles(masterSquare),
    }

    if masterZ < 0 then
        local bounds
        pcall(function()
            local building = masterSquare:getBuilding()
            local rect = building and building.bounds or nil
            if rect then
                bounds = {
                    rect.x,
                    rect.y,
                    rect.x + rect.width - 1,
                    rect.y + rect.height - 1,
                    math.max(-32, masterZ - 8),
                    0,
                }
            end
        end)
        config.coverage = "underground"
        config.bounds = bounds or {
            math.min(minX, masterX) - 40,
            math.min(minY, masterY) - 40,
            math.max(maxX, masterX) + 40,
            math.max(maxY, masterY) + 40,
            math.max(-32, masterZ - 8),
            0,
        }
    else
        config.coverage = "surface"
        config.radius = 20
        config.zMin = masterZ
        config.zMax = masterZ + 1
    end

    local facility = registerFacility(config)
    if facility then
        saveDiscoveredFacility(facility)
        print("[BunkerGeneratorMarchRidge] auto-discovered facility: " .. facility.id)
    end
    return facility
end

local function loadDiscoveredFacilities()
    local saved = ModData.getOrCreate(DISCOVERED_FACILITIES_MOD_DATA_KEY)
    for _id, config in pairs(saved) do
        registerFacility(config)
    end
end

local function hasVentilation(facility)
    return facility.ventTiles ~= nil or facility.intrinsicVentilation == true
end

local function betterGasSystemEnabled()
    local options = SandboxVars and SandboxVars.BunkerGeneratorMarchRidge
    if options and options.BetterGasSystem ~= nil then
        return options.BetterGasSystem
    end
    return true
end

local function getGenerator(facility)
    local cell = getCell()
    local square = cell:getGridSquare(
        facility.backend[1],
        facility.backend[2],
        facility.backend[3]
    ) or cell:getOrCreateGridSquare(
        facility.backend[1],
        facility.backend[2],
        facility.backend[3]
    )
    return square and square:getGenerator() or nil
end

local function getStorageFuel(generator)
    if not generator then
        return 0
    end
    return tonumber(generator:getModData()[STORAGE_FUEL_MOD_DATA_KEY]) or 0
end

local function setStorageFuel(generator, amount)
    amount = math.max(0, math.min(STORAGE_CAPACITY, amount))
    generator:getModData()[STORAGE_FUEL_MOD_DATA_KEY] = amount
    generator:sync()
    if generator.transmitModData then
        generator:transmitModData()
    end
    return amount
end

local function isVentilationOn(facility, generator)
    if facility.intrinsicVentilation then
        return true
    end
    if not facility.ventTiles or not generator then
        return false
    end
    return generator:getModData()[VENTILATION_MOD_DATA_KEY] ~= false
end

local function applyGeneratorToxicity(facility, generator)
    if not generator or not hasVentilation(facility) then
        -- Facilities without a ventilation system keep vanilla generator toxicity.
        return
    end
    local masterSquare = getCell():getGridSquare(
        facility.master[1],
        facility.master[2],
        facility.master[3]
    )
    local building = masterSquare and masterSquare:getBuilding() or nil
    if facility.intrinsicVentilation then
        if building then
            building:setToxic(false)
        end
        return
    end
    if not betterGasSystemEnabled() then
        return
    end

    if building then
        building:setToxic(generator:isActivated() and not isVentilationOn(facility, generator))
    end
end

local function setVentilation(facility, generator, enabled)
    if not facility.ventTiles or not generator then
        return
    end
    generator:getModData()[VENTILATION_MOD_DATA_KEY] = enabled
    generator:sync()
    if generator.transmitModData then
        generator:transmitModData()
    end
    applyGeneratorToxicity(facility, generator)
end

local function hideGeneratorBackend(generator)
    if not generator then
        return
    end
    generator:setDoRender(false)
    generator:setAlphaAndTarget(0)
    generator:setHighlighted(false)
    generator:setOutlineOnMouseover(false)
end

local function ensureGenerator(facility)
    local existing = getGenerator(facility)
    if existing then
        if not existing:isConnected() then
            existing:setConnected(true)
            existing:sync()
        end
        hideGeneratorBackend(existing)
        return existing
    end

    local square = getCell():getGridSquare(
        facility.backend[1],
        facility.backend[2],
        facility.backend[3]
    )
    if not square then
        return nil
    end

    local item = instanceItem("Base.Generator_Old")
    item:setCondition(100)

    local generator = IsoGenerator.new(item, getCell(), square)
    generator:setCondition(100)
    generator:setFuel(0)
    generator:setConnected(true)
    hideGeneratorBackend(generator)
    generator:setName(getText("IGUI_BunkerGenerator_Name") .. " - " .. facility.displayName)
    generator:setTotalPowerUsing(LARGE_GENERATOR_LOAD)
    generator:getModData().BunkerGeneratorMarchRidge = true
    generator:getModData()[STORAGE_FUEL_MOD_DATA_KEY] = 0
    generator:sync()
    print("[BunkerGeneratorMarchRidge] generator backend created: " .. facility.id)
    return generator
end

local function refillWorkingTank(generator)
    if not generator then
        return 0
    end

    local storage = getStorageFuel(generator)
    local free = generator:getMaxFuel() - generator:getFuel()
    if storage <= 0 or free <= 0 then
        return 0
    end

    local transfer = math.min(storage, free)
    generator:setFuel(generator:getFuel() + transfer)
    setStorageFuel(generator, storage - transfer)
    generator:sync()
    return transfer
end

local function primeWorkingTank(generator)
    if not generator then
        return false
    end
    if generator:getFuel() <= 0 then
        refillWorkingTank(generator)
    end
    return generator:getFuel() > 0 and generator:getCondition() > 0
end

local function refreshSquareElectricity(square)
    local objects = square:getObjects()
    if not objects then
        return
    end

    for index = 0, objects:size() - 1 do
        local object = objects:get(index)
        if object and object.checkHaveElectricity then
            pcall(function()
                object:checkHaveElectricity()
            end)
        end
    end
end

local function setSquarePowered(square, powered, modDataKey)
    local modData = square:getModData()
    if powered then
        if not square:haveElectricity() or not modData[modDataKey] then
            square:setHaveElectricity(true)
            refreshSquareElectricity(square)
        end
        modData[modDataKey] = true
        return
    end

    if not modData[modDataKey] then
        return
    end

    if not square:hasGridPower() then
        square:setHaveElectricity(false)
        refreshSquareElectricity(square)
    end
    modData[modDataKey] = nil
end

local function facilityPowerAreas(facility)
    if facility.coverage == "surface" then
        local radius = facility.radius or SURFACE_POWER_RADIUS
        return {{
            facility.master[1] - radius,
            facility.master[2] - radius,
            facility.master[1] + radius,
            facility.master[2] + radius,
            facility.zMin,
            facility.zMax,
        }}
    end
    return facility.areas or {facility.bounds}
end

local function facilityPowerRelays(facility)
    if facility._powerRelays then
        return facility._powerRelays
    end

    local generatorRadius = tonumber(SandboxVars and SandboxVars.GeneratorTileRange) or 20
    local verticalRange = tonumber(SandboxVars and SandboxVars.GeneratorVerticalPowerRange) or 3
    local horizontalSpacing = math.max(8, math.floor(generatorRadius * 1.3))
    local verticalSpacing = math.max(1, verticalRange)
    local relays = {}

    for _, bounds in ipairs(facilityPowerAreas(facility)) do
        for z = bounds[5], bounds[6], verticalSpacing do
            for x = bounds[1], bounds[3], horizontalSpacing do
                for y = bounds[2], bounds[4], horizontalSpacing do
                    relays[#relays + 1] = {x, y, z}
                end
            end
        end

        -- Ensure the far edges are covered when the range is not an exact multiple.
        for z = bounds[5], bounds[6], verticalSpacing do
            for x = bounds[1], bounds[3], horizontalSpacing do
                relays[#relays + 1] = {x, bounds[4], z}
            end
            for y = bounds[2], bounds[4], horizontalSpacing do
                relays[#relays + 1] = {bounds[3], y, z}
            end
        end
    end

    facility._powerRelays = relays
    return relays
end

local function updateFacilityPowerRelays(facility, enabled)
    local cell = getCell()
    if not cell then
        return
    end

    local generatorRadius = tonumber(SandboxVars and SandboxVars.GeneratorTileRange) or 20
    for _, relay in ipairs(facilityPowerRelays(facility)) do
        local relayX, relayY, relayZ = relay[1], relay[2], relay[3]
        local minChunkX = math.floor((relayX - generatorRadius) / 8)
        local maxChunkX = math.floor((relayX + generatorRadius) / 8)
        local minChunkY = math.floor((relayY - generatorRadius) / 8)
        local maxChunkY = math.floor((relayY + generatorRadius) / 8)

        for chunkX = minChunkX, maxChunkX do
            for chunkY = minChunkY, maxChunkY do
                local chunk = cell:getChunk(chunkX, chunkY)
                if chunk then
                    if enabled then
                        chunk:addGeneratorPos(relayX, relayY, relayZ)
                    else
                        chunk:removeGeneratorPos(relayX, relayY, relayZ)
                    end
                end
            end
        end
    end
end

local function setFacilityPowered(facility, powered)
    local cell = getCell()
    if not cell then
        return
    end

    local modDataKey = "BunkerGeneratorPowered_" .. facility.id
    updateFacilityPowerRelays(facility, powered)
    if facility.coverage == "surface" then
        local radius = facility.radius or SURFACE_POWER_RADIUS
        for z = facility.zMin, facility.zMax do
            for x = facility.master[1] - radius, facility.master[1] + radius do
                for y = facility.master[2] - radius, facility.master[2] + radius do
                    local square = cell:getGridSquare(x, y, z)
                    if square then
                        setSquarePowered(square, powered, modDataKey)
                    end
                end
            end
        end
        return
    end

    for _, bounds in ipairs(facilityPowerAreas(facility)) do
        for z = bounds[5], bounds[6] do
            for x = bounds[1], bounds[3] do
                for y = bounds[2], bounds[4] do
                    local square = cell:getGridSquare(x, y, z)
                    if square then
                        setSquarePowered(square, powered, modDataKey)
                    end
                end
            end
        end
    end
end

local function generatorIsRunning(generator)
    return generator
        and generator:isActivated()
        and generator:getFuel() > 0
        and generator:getCondition() > 0
end

local function findFacilityById(id)
    for _, facility in ipairs(FACILITIES) do
        if facility.id == id then
            return facility
        end
    end
    return nil
end

local LEGACY_BACKENDS = {
    {facility = "MarchRidgeSchool", coords = {9968, 12634, -4}},
    {facility = "MarchRidgeSchool", coords = {9949, 12616, -4}},
    {facility = "RiversideSchool", coords = {6485, 5450, -1}},
    {facility = "RosewoodIndustrial", coords = {7961, 11275, 0}},
    {facility = "PSDelilah", coords = {2058, 5684, -1}},
    {facility = "AnruisiUnderground", coords = {12569, 11563, -10}},
}
local migratedLegacyBackends = {}

local function migrateLegacyBackends()
    local cell = getCell()
    if not cell then
        return
    end

    for _, legacy in ipairs(LEGACY_BACKENDS) do
        local key = legacy.facility
            .. ":" .. tostring(legacy.coords[1])
            .. ":" .. tostring(legacy.coords[2])
            .. ":" .. tostring(legacy.coords[3])
        if not migratedLegacyBackends[key] then
            local square = cell:getGridSquare(legacy.coords[1], legacy.coords[2], legacy.coords[3])
            if square then
                local oldGenerator = square:getGenerator()
                if oldGenerator and oldGenerator:getModData().BunkerGeneratorMarchRidge then
                    local facility = findFacilityById(legacy.facility)
                    local newGenerator = facility and ensureGenerator(facility) or nil
                    if newGenerator and newGenerator ~= oldGenerator then
                        if newGenerator:getFuel() <= 0 and oldGenerator:getFuel() > 0 then
                            newGenerator:setFuel(oldGenerator:getFuel())
                        end
                        if newGenerator:getCondition() >= 100 and oldGenerator:getCondition() < 100 then
                            newGenerator:setCondition(oldGenerator:getCondition())
                        end

                        local newData = newGenerator:getModData()
                        local oldData = oldGenerator:getModData()
                        if getStorageFuel(newGenerator) <= 0 and getStorageFuel(oldGenerator) > 0 then
                            setStorageFuel(newGenerator, getStorageFuel(oldGenerator))
                        end
                        if newData[VENTILATION_MOD_DATA_KEY] == nil and oldData[VENTILATION_MOD_DATA_KEY] ~= nil then
                            newData[VENTILATION_MOD_DATA_KEY] = oldData[VENTILATION_MOD_DATA_KEY]
                        end
                        if oldGenerator:isActivated() and not newGenerator:isActivated() then
                            newGenerator:setActivated(true)
                        end
                        newGenerator:setConnected(true)
                        hideGeneratorBackend(newGenerator)
                        newGenerator:sync()

                        oldGenerator:setActivated(false)
                        oldGenerator:sync()
                        oldGenerator:remove()
                        print("[BunkerGeneratorMarchRidge] migrated backend: " .. key)
                    end
                end
                migratedLegacyBackends[key] = true
            end
        end
    end
end

local function playerInsideFacilityArea(facility)
    local playerObj = getPlayer()
    local square = playerObj and playerObj:getCurrentSquare() or nil
    if not square then
        return false
    end

    local x = square:getX()
    local y = square:getY()
    local z = square:getZ()
    if facility.coverage == "surface" then
        local radius = (facility.radius or SURFACE_POWER_RADIUS) + 12
        return math.abs(x - facility.master[1]) <= radius
            and math.abs(y - facility.master[2]) <= radius
            and z >= facility.zMin - 2
            and z <= facility.zMax + 2
    end

    for _, bounds in ipairs(facilityPowerAreas(facility)) do
        if x >= bounds[1] - 12
            and x <= bounds[3] + 12
            and y >= bounds[2] - 12
            and y <= bounds[4] + 12
            and z >= bounds[5] - 2
            and z <= bounds[6] + 2 then
            return true
        end
    end
    return false
end

local function onTick()
    migrateLegacyBackends()
    for _, facility in ipairs(FACILITIES) do
        local generator = getGenerator(facility)
        local state = facilityStates[facility.id]
        state.tickCounter = state.tickCounter + 1

        if generator then
            hideGeneratorBackend(generator)

            local running = generatorIsRunning(generator)

            if running then
                generator:setTotalPowerUsing(LARGE_GENERATOR_LOAD)
                if state.tickCounter >= POWER_SCAN_INTERVAL then
                    refillWorkingTank(generator)
                    if playerInsideFacilityArea(facility) then
                        setFacilityPowered(facility, true)
                    end
                    applyGeneratorToxicity(facility, generator)
                    state.tickCounter = 0
                elseif not state.lastPowered then
                    refillWorkingTank(generator)
                    if playerInsideFacilityArea(facility) then
                        setFacilityPowered(facility, true)
                    end
                    applyGeneratorToxicity(facility, generator)
                    print("[BunkerGeneratorMarchRidge] power enabled: " .. facility.id)
                end
                state.lastPowered = true
            elseif state.lastPowered then
                setFacilityPowered(facility, false)
                applyGeneratorToxicity(facility, generator)
                print("[BunkerGeneratorMarchRidge] power disabled: " .. facility.id)
                state.lastPowered = false
                state.tickCounter = 0
            end
        elseif state.lastPowered
            and state.tickCounter >= POWER_SCAN_INTERVAL
            and playerInsideFacilityArea(facility) then
            -- Keep remote facility squares powered even when the hidden backend
            -- generator object is outside the currently loaded chunk map.
            setFacilityPowered(facility, true)
            state.tickCounter = 0
        end
    end
end

ISBunkerGeneratorAddFuel = ISBaseTimedAction:derive("ISBunkerGeneratorAddFuel")

function ISBunkerGeneratorAddFuel:isValid()
    if not self.generator or self.generator:getObjectIndex() == -1 then
        return false
    end
    if getStorageFuel(self.generator) >= STORAGE_CAPACITY then
        return false
    end
    if not self.fluidContainer or self.fluidContainer:getAmount() <= 0 then
        return false
    end
    return self.character:isPrimaryHandItem(self.fuelItem)
        or self.character:isSecondaryHandItem(self.fuelItem)
end

function ISBunkerGeneratorAddFuel:waitToStart()
    self.character:faceThisObject(self.tankObject)
    return self.character:shouldBeTurning()
end

function ISBunkerGeneratorAddFuel:update()
    self.fuelItem:setJobDelta(self:getJobDelta())
    self.character:faceThisObject(self.tankObject)
    self.character:setMetabolicTarget(Metabolics.HeavyDomestic)
end

function ISBunkerGeneratorAddFuel:start()
    self:setActionAnim("refuelgascan")
    self.fuelItem:setJobType(getText("IGUI_BunkerGenerator_AddFuel"))
    self.fuelItem:setJobDelta(0)
    self:setOverrideHandModels(self.fuelItem:getStaticModel(), nil)
    self.sound = self.character:playSound("GeneratorAddFuel")
end

function ISBunkerGeneratorAddFuel:stop()
    self.character:stopOrTriggerSound(self.sound)
    self.fuelItem:setJobDelta(0)
    ISBaseTimedAction.stop(self)
end

function ISBunkerGeneratorAddFuel:perform()
    self.character:stopOrTriggerSound(self.sound)
    self.fuelItem:setJobDelta(0)
    ISBaseTimedAction.perform(self)
end

function ISBunkerGeneratorAddFuel:complete()
    local storage = getStorageFuel(self.generator)
    local transfer = math.min(
        self.fluidContainer:getAmount(),
        STORAGE_CAPACITY - storage
    )
    if transfer <= 0 then
        return false
    end

    self.fluidContainer:adjustAmount(self.fluidContainer:getAmount() - transfer)
    self.fuelItem:syncItemFields()
    setStorageFuel(self.generator, storage + transfer)
    HaloTextHelper.addGoodText(
        self.character,
        getText("IGUI_BunkerGenerator_FuelAdded", math.floor(transfer))
    )
    return true
end

function ISBunkerGeneratorAddFuel:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 70 + math.min(50, self.fluidContainer:getAmount()) * 20
end

function ISBunkerGeneratorAddFuel:new(character, generator, tankObject, fuelItem)
    local o = ISBaseTimedAction.new(self, character)
    o.generator = generator
    o.tankObject = tankObject
    o.fuelItem = fuelItem
    o.fluidContainer = fuelItem:getFluidContainer()
    o.maxTime = o:getDuration()
    return o
end

ISBunkerGeneratorToggle = ISBaseTimedAction:derive("ISBunkerGeneratorToggle")

function ISBunkerGeneratorToggle:isValid()
    if not self.generator or self.generator:getObjectIndex() == -1 then
        return false
    end
    if self.activate == self.generator:isActivated() then
        return false
    end
    if self.activate then
        return self.generator:isConnected()
            and self.generator:getFuel() > 0
            and self.generator:getCondition() > 0
    end
    return true
end

function ISBunkerGeneratorToggle:faceMaster()
    self.character:faceLocation(self.facility.master[1] + 0.5, self.facility.master[2] + 0.5)
end

function ISBunkerGeneratorToggle:waitToStart()
    self:faceMaster()
    return self.character:shouldBeTurning()
end

function ISBunkerGeneratorToggle:update()
    self:faceMaster()
end

function ISBunkerGeneratorToggle:start()
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Low")
    self.character:reportEvent("EventLootItem")
end

function ISBunkerGeneratorToggle:stop()
    ISBaseTimedAction.stop(self)
end

function ISBunkerGeneratorToggle:perform()
    ISBaseTimedAction.perform(self)
end

function ISBunkerGeneratorToggle:complete()
    if self.activate and self.generator:getCondition() <= 50 and ZombRand(2) == 0 then
        self.generator:failToStart()
    else
        self.generator:setActivated(self.activate)
    end
    self.generator:sync()
    applyGeneratorToxicity(self.facility, self.generator)
    return true
end

function ISBunkerGeneratorToggle:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return 30
end

function ISBunkerGeneratorToggle:new(character, generator, facility, activate)
    local o = ISBaseTimedAction.new(self, character)
    o.generator = generator
    o.facility = facility
    o.activate = activate
    o.maxTime = o:getDuration()
    return o
end

local function onFillStorageTank(_worldobjects, playerNum, generator, tankObject, fuelItem)
    local playerObj = getSpecificPlayer(playerNum)
    if not luautils.walkAdj(playerObj, tankObject:getSquare()) then
        return
    end

    ISWorldObjectContextMenu.transferIfNeeded(playerObj, fuelItem)
    ISWorldObjectContextMenu.equip(playerObj, playerObj:getPrimaryHandItem(), fuelItem, true, false)
    ISTimedActionQueue.add(ISBunkerGeneratorAddFuel:new(playerObj, generator, tankObject, fuelItem))
end

local function addFuelOptions(playerNum, context, worldobjects, generator, tankObject)
    local storage = getStorageFuel(generator)
    local playerObj = getSpecificPlayer(playerNum)
    local playerInv = playerObj:getInventory()
    local containers = playerInv:getAllEvalRecurse(function(item)
        return item:getFluidContainer()
            and item:getFluidContainer():contains(Fluid.Petrol)
            and item:getFluidContainer():getAmount() > 0
    end)

    local fillLabel = getText("IGUI_BunkerGenerator_AddFuel")
        .. string.format(" (%d/%d L)", math.floor(storage), STORAGE_CAPACITY)
    local fillOption = context:addOption(fillLabel)
    local fillMenu = ISContextMenu:getNew(context)
    context:addSubMenu(fillOption, fillMenu)

    if storage >= STORAGE_CAPACITY or containers:isEmpty() then
        fillOption.notAvailable = true
        return
    end

    for index = 0, containers:size() - 1 do
        local item = containers:get(index)
        local amount = math.floor(item:getFluidContainer():getAmount())
        fillMenu:addOption(
            item:getName() .. " (" .. amount .. " L)",
            worldobjects,
            onFillStorageTank,
            playerNum,
            generator,
            tankObject,
            item
        )
    end
end

local function openControlWindow(_worldobjects, playerNum, generator, facility)
    local windowKey = facility.id .. ":" .. tostring(playerNum)
    local window = ISBunkerGeneratorControlWindow.windows[windowKey]
    if not window then
        local playerObj = getSpecificPlayer(playerNum)
        local screenWidth = getCore():getScreenWidth()
        local screenHeight = getCore():getScreenHeight()
        window = ISBunkerGeneratorControlWindow:new(
            screenWidth / 2 - 230,
            screenHeight / 2 - 190,
            460,
            380,
            playerObj,
            generator,
            facility
        )
        window:initialise()
        ISBunkerGeneratorControlWindow.windows[windowKey] = window
        ISLayoutManager.RegisterWindow("bunkerGeneratorControl" .. facility.id, ISBunkerGeneratorControlWindow, window)
    end

    window.generator = generator
    window.facility = facility
    window:addToUIManager()
    window:setVisible(true)
    window:bringToTop()
end

function BunkerGeneratorMarchRidge.toggleGenerator(playerNum, generator, facility)
    if not generator then
        return
    end

    local playerObj = getSpecificPlayer(playerNum)
    if not generator:isActivated() then
        if not primeWorkingTank(generator) then
            HaloTextHelper.addBadText(playerObj, getText("IGUI_BunkerGenerator_NoFuel"))
            return
        end
        refillWorkingTank(generator)
    end

    local masterSquare = getCell():getGridSquare(
        facility.master[1],
        facility.master[2],
        facility.master[3]
    )
    if not masterSquare or not luautils.walkAdj(playerObj, masterSquare) then
        return
    end

    ISTimedActionQueue.add(
        ISBunkerGeneratorToggle:new(playerObj, generator, facility, not generator:isActivated())
    )
end

ISBunkerGeneratorControlWindow = ISCollapsableWindow:derive("ISBunkerGeneratorControlWindow")
ISBunkerGeneratorControlWindow.windows = {}

function ISBunkerGeneratorControlWindow:createChildren()
    ISCollapsableWindow.createChildren(self)

    self.toggleButton = ISButton:new(
        20,
        self:getHeight() - 50,
        self:getWidth() - 40,
        34,
        getText("IGUI_BunkerGenerator_Start"),
        self,
        self.onToggle
    )
    self.toggleButton:initialise()
    self.toggleButton:instantiate()
    self:addChild(self.toggleButton)
end

function ISBunkerGeneratorControlWindow:update()
    ISCollapsableWindow.update(self)
    if not self.generator or self.generator:getObjectIndex() == -1 then
        self:close()
    end
end

function ISBunkerGeneratorControlWindow:onToggle()
    BunkerGeneratorMarchRidge.toggleGenerator(self.playerNum, self.generator, self.facility)
end

function ISBunkerGeneratorControlWindow:drawFuelBar(x, y, width, ratio, color)
    self:drawRect(x, y, width, 18, 0.55, 0.08, 0.09, 0.11)
    self:drawRect(x, y, width * math.max(0, math.min(1, ratio)), 18, 1, color[1], color[2], color[3])
    self:drawRectBorder(x, y, width, 18, 0.8, 0.5, 0.53, 0.58)
end

function ISBunkerGeneratorControlWindow:render()
    ISCollapsableWindow.render(self)
    if self.isCollapsed or not self.generator then
        return
    end

    local generator = self.generator
    local facility = self.facility
    local storage = getStorageFuel(generator)
    local working = generator:getFuel()
    local maxWorking = generator:getMaxFuel()
    local condition = generator:getCondition()
    local active = generator:isActivated()
    local running = generatorIsRunning(generator)
    local rate = math.max(generator:getTotalPowerUsing(), 0.01)
    local totalHours = (storage + working) / rate

    local x = 20
    local y = self:titleBarHeight() + 16
    local width = self:getWidth() - 40

    self:drawText(facility.displayName, x, y, 0.72, 0.82, 0.95, 1, UIFont.Medium)
    y = y + 28

    local statusText
    local statusColor
    if not active then
        statusText = getText("IGUI_BunkerGenerator_StatusStopped")
        statusColor = {0.75, 0.78, 0.82}
    elseif running then
        statusText = getText("IGUI_BunkerGenerator_StatusRunning")
        statusColor = {0.35, 0.9, 0.45}
    elseif condition <= 0 then
        statusText = getText("IGUI_BunkerGenerator_StatusDamaged")
        statusColor = {0.95, 0.35, 0.35}
    else
        statusText = getText("IGUI_BunkerGenerator_StatusNoFuel")
        statusColor = {0.95, 0.65, 0.25}
    end

    self:drawText(getText("IGUI_BunkerGenerator_StatusLabel") .. ": " .. statusText, x, y, statusColor[1], statusColor[2], statusColor[3], 1, UIFont.Small)
    y = y + 28

    self:drawText(
        getText("IGUI_BunkerGenerator_StorageFuel")
            .. string.format(": %d / %d L", math.floor(storage), STORAGE_CAPACITY),
        x,
        y,
        0.95,
        0.95,
        0.95,
        1,
        UIFont.Small
    )
    y = y + 24
    self:drawFuelBar(x, y, width, storage / STORAGE_CAPACITY, {0.96, 0.68, 0.16})
    y = y + 32

    self:drawText(
        getText("IGUI_BunkerGenerator_WorkingFuel")
            .. string.format(": %d / %d L", math.floor(working), math.floor(maxWorking)),
        x,
        y,
        0.95,
        0.95,
        0.95,
        1,
        UIFont.Small
    )
    y = y + 24
    self:drawFuelBar(x, y, width, working / maxWorking, {0.25, 0.72, 0.96})
    y = y + 32

    self:drawText(
        getText("IGUI_BunkerGenerator_Condition") .. string.format(": %d%%", condition),
        x,
        y,
        0.95,
        0.95,
        0.95,
        1,
        UIFont.Small
    )
    y = y + 24

    self:drawText(
        getText("IGUI_BunkerGenerator_PowerCoverage") .. ": "
            .. (running and getText("IGUI_BunkerGenerator_PowerOn") or getText("IGUI_BunkerGenerator_PowerOff")),
        x,
        y,
        running and 0.35 or 0.85,
        running and 0.9 or 0.45,
        running and 0.45 or 0.45,
        1,
        UIFont.Small
    )
    y = y + 24

    local ventilationText
    if facility.intrinsicVentilation then
        ventilationText = getText("IGUI_BunkerGenerator_VentilationBuiltIn")
    elseif facility.ventTiles then
        ventilationText = isVentilationOn(facility, generator)
            and getText("IGUI_BunkerGenerator_VentilationOn")
            or getText("IGUI_BunkerGenerator_VentilationOff")
    else
        ventilationText = getText("IGUI_BunkerGenerator_VentilationNone")
    end

    self:drawText(
        getText("IGUI_BunkerGenerator_Ventilation") .. ": " .. ventilationText,
        x,
        y,
        0.75,
        0.82,
        0.9,
        1,
        UIFont.Small
    )
    y = y + 24

    self:drawText(
        getText("IGUI_BunkerGenerator_Load") .. string.format(": %.2f L/h", rate),
        x,
        y,
        0.8,
        0.82,
        0.86,
        1,
        UIFont.Small
    )
    y = y + 24

    self:drawText(
        getText("IGUI_BunkerGenerator_Remaining") .. string.format(": %.1f h", totalHours),
        x,
        y,
        0.8,
        0.82,
        0.86,
        1,
        UIFont.Small
    )

    if self.toggleButton then
        self.toggleButton:setTitle(
            active
                and getText("IGUI_BunkerGenerator_Stop")
                or getText("IGUI_BunkerGenerator_Start")
        )
    end
end

function ISBunkerGeneratorControlWindow:close()
    self:removeFromUIManager()
    ISBunkerGeneratorControlWindow.windows[self.facility.id .. ":" .. tostring(self.playerNum)] = nil
end

function ISBunkerGeneratorControlWindow:new(x, y, width, height, playerObj, generator, facility)
    local o = ISCollapsableWindow:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.title = getText("IGUI_BunkerGenerator_ControlTitle")
    o.playerObj = playerObj
    o.playerNum = playerObj:getPlayerNum()
    o.generator = generator
    o.facility = facility
    o:setResizable(false)
    return o
end

local function addTankMenu(playerNum, context, worldobjects, generator, tankObject)
    local storage = getStorageFuel(generator)
    local option = context:addOption(
        getText("IGUI_BunkerGenerator_TankMenu")
            .. string.format(" (%d/%d L)", math.floor(storage), STORAGE_CAPACITY)
    )
    local subMenu = ISContextMenu:getNew(context)
    context:addSubMenu(option, subMenu)
    addFuelOptions(playerNum, subMenu, worldobjects, generator, tankObject)
end

local function addMasterSwitchMenu(playerNum, context, worldobjects, generator, facility)
    context:addOption(
        getText("IGUI_BunkerGenerator_OpenControl"),
        worldobjects,
        openControlWindow,
        playerNum,
        generator,
        facility
    )
end

local function onToggleVentilation(_worldobjects, playerNum, generator, facility)
    local enabled = not isVentilationOn(facility, generator)
    setVentilation(facility, generator, enabled)
    HaloTextHelper.addText(
        getSpecificPlayer(playerNum),
        enabled
            and getText("IGUI_BunkerGenerator_VentilationTurnedOn")
            or getText("IGUI_BunkerGenerator_VentilationTurnedOff")
    )
end

local function addVentilationMenu(playerNum, context, worldobjects, generator, facility)
    local enabled = isVentilationOn(facility, generator)
    local option = context:addOption(
        getText("IGUI_BunkerGenerator_VentilationMenu")
            .. ": "
            .. (enabled
                and getText("IGUI_BunkerGenerator_VentilationOn")
                or getText("IGUI_BunkerGenerator_VentilationOff"))
    )
    local subMenu = ISContextMenu:getNew(context)
    context:addSubMenu(option, subMenu)

    subMenu:addOption(
        enabled
            and getText("IGUI_BunkerGenerator_VentilationTurnOff")
            or getText("IGUI_BunkerGenerator_VentilationTurnOn"),
        worldobjects,
        onToggleVentilation,
        playerNum,
        generator,
        facility
    )
end

local function isHiddenGeneratorObject(object)
    return object
        and instanceof(object, "IsoGenerator")
        and object:getModData().BunkerGeneratorMarchRidge == true
end

BunkerGeneratorMarchRidge.IsHiddenGenerator = isHiddenGeneratorObject

local function onFillWorldObjectContextMenu(playerNum, context, worldobjects, test)
    if test or not ISWorldObjectContextMenu then
        return
    end

    local storageEntries = {}
    local masterEntries = {}
    local ventEntries = {}

    for _, object in ipairs(worldobjects) do
        local square = object and object.getSquare and object:getSquare()
        if square then
            local masterFacility = facilityForMasterSquare(square)
            if not masterFacility and tileIsInSet(object, MASTER_TILE_NAMES) then
                masterFacility = discoverFacilityFromMaster(square)
            end
            if masterFacility and not masterEntries[masterFacility.id] then
                masterEntries[masterFacility.id] = masterFacility
            end

            local storageFacility = facilityForStorageObject(object)
            if storageFacility and not storageEntries[storageFacility.id] then
                storageEntries[storageFacility.id] = {facility = storageFacility, object = object}
            end

            local ventFacility = facilityForVentSquare(square)
            if ventFacility and not ventEntries[ventFacility.id] then
                ventEntries[ventFacility.id] = ventFacility
            end
        end
    end

    for facilityId, entry in pairs(storageEntries) do
        local generator = ensureGenerator(entry.facility)
        if generator then
            addTankMenu(playerNum, context, worldobjects, generator, entry.object)
        end
    end

    for facilityId, facility in pairs(masterEntries) do
        local generator = ensureGenerator(facility)
        if generator then
            addMasterSwitchMenu(playerNum, context, worldobjects, generator, facility)
        end
    end

    for facilityId, facility in pairs(ventEntries) do
        local generator = ensureGenerator(facility)
        if generator then
            addVentilationMenu(playerNum, context, worldobjects, generator, facility)
        end
    end

end

Events.OnGameStart.Add(loadDiscoveredFacilities)
Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)
Events.OnTick.Add(onTick)
