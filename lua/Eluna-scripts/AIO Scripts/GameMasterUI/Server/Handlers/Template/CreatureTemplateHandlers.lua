--[[
    GameMasterUI Creature Template Handlers Module

    This module handles all creature template operations:
    - Get creature template data
    - Update creature template data
    - Duplicate creature templates
    - Find next available creature entry

    Extracted from GameMasterUI_TemplateHandlers.lua (2,393 lines) to improve maintainability
    and follow single responsibility principle.
]]--

local CreatureTemplateHandlers = {}

-- Module dependencies (will be injected)
local Config, Utils, DatabaseHelper, TemplateValidation

-- Editor fields that are rows in another table: field -> creature_template_model.Idx
local MODEL_FIELDS = { modelid1 = 0, modelid2 = 1, modelid3 = 2, modelid4 = 3 }

-- field -> creature_template_resistance.School
local RESISTANCE_FIELDS = {
    resistance1 = 1, resistance2 = 2, resistance3 = 3, resistance4 = 4, resistance5 = 5, resistance6 = 6
}

-- Editor fields that are one byte of a number in creature_template_addon
local ADDON_BYTE_FIELDS = {
    StandState = { column = "bytes1", factor = 1 },
    VisFlags = { column = "bytes1", factor = 0x10000 },
    AnimTier = { column = "bytes1", factor = 0x1000000 },
    SheathState = { column = "bytes2", factor = 1 },
}

-- =====================================================
-- Module Initialization
-- =====================================================

function CreatureTemplateHandlers.Initialize(config, utils, dbHelper, validation)
    Config = config
    Utils = utils
    DatabaseHelper = dbHelper
    TemplateValidation = validation
end

-- =====================================================
-- Creature Template Data Retrieval
-- =====================================================

-- Get creature template data
function CreatureTemplateHandlers.getCreatureTemplateData(player, entry)
    entry = tonumber(entry)
    if not entry or entry <= 0 then
        Utils.sendMessage(player, "error", "Invalid creature entry")
        return
    end

    -- Query basic fields first (these should exist in all cores)
    local basicQuery = WorldDBQuery(string.format([[
        SELECT
            entry, name, subname, minlevel, maxlevel, faction
        FROM creature_template
        WHERE entry = %d
    ]], entry))

    if not basicQuery then
        Utils.sendMessage(player, "error", "Creature not found in database")
        return
    end

    -- Build basic data object with all fields initialized to defaults
    local data = {
        entry = basicQuery:GetUInt32(0),
        name = basicQuery:GetString(1) or "",
        subname = basicQuery:GetString(2) or "",
        minlevel = basicQuery:GetUInt32(3),
        maxlevel = basicQuery:GetUInt32(4),
        faction = basicQuery:GetUInt32(5),
        -- Default values for all other fields
        rank = 0,
        family = 0,
        type = 0,
        exp = 0,
        IconName = "",
        gossip_menu_id = 0,
        difficulty_entry_1 = 0,
        difficulty_entry_2 = 0,
        difficulty_entry_3 = 0,
        KillCredit1 = 0,
        KillCredit2 = 0,
        modelid1 = 0,
        modelid2 = 0,
        modelid3 = 0,
        modelid4 = 0,
        npcflag = 0,
        unit_flags = 0,
        unit_flags2 = 0,
        type_flags = 0,
        flags_extra = 0,
        dynamicflags = 0,
        dmgschool = 0,
        unit_class = 0,
        BaseAttackTime = 2000,
        RangeAttackTime = 2000,
        BaseVariance = 1.0,
        RangeVariance = 1.0,
        HealthModifier = 1.0,
        ManaModifier = 1.0,
        ArmorModifier = 1.0,
        DamageModifier = 1.0,
        ExperienceModifier = 1.0,
        speed_walk = 1.0,
        speed_run = 1.14286,
        scale = 1.0,
        HoverHeight = 1.0,
        MovementType = 0,
        movementId = 0,
        -- Movement override defaults (creature_template_movement)
        Ground = 1,
        Swim = 1,
        Flight = 0,
        Rooted = 0,
        Chase = 0,
        Random = 0,
        InteractionPauseTimer = 0,
        lootid = 0,
        pickpocketloot = 0,
        skinloot = 0,
        mingold = 0,
        maxgold = 0,
        PetSpellDataId = 0,
        VehicleId = 0,
        RacialLeader = 0,
        RegenHealth = 1,
        CreatureImmunitiesId = 0,
        resistance1 = 0,
        resistance2 = 0,
        resistance3 = 0,
        resistance4 = 0,
        resistance5 = 0,
        resistance6 = 0,
        AIName = "",
        ScriptName = "",
        -- Addon fields defaults
        StandState = 0,
        AnimTier = 0,
        VisFlags = 0,
        SheathState = 1,
        emote = 0,
        visibilityDistanceType = 0,
        mount = 0,
        path_id = 0,
        auras = "",
    }

    -- Query all available fields from the actual database schema
    local fullQuery = WorldDBQuery(string.format([[
        SELECT
            `rank`, family, type, npcflag, unit_flags, unit_flags2, dynamicflags,
            speed_walk, speed_run, dmgschool, BaseAttackTime, RangeAttackTime,
            BaseVariance, RangeVariance, unit_class, type_flags,
            lootid, pickpocketloot, skinloot, mingold, maxgold,
            AIName, MovementType, HoverHeight,
            HealthModifier, ManaModifier, ArmorModifier, DamageModifier, ExperienceModifier,
            CreatureImmunitiesId, flags_extra,
            ScriptName, IconName, gossip_menu_id, exp,
            difficulty_entry_1, difficulty_entry_2, difficulty_entry_3,
            KillCredit1, KillCredit2,
            PetSpellDataId, VehicleId, RacialLeader, movementId, RegenHealth
        FROM creature_template
        WHERE entry = %d
    ]], entry))

    if fullQuery then
        -- Override defaults with actual values
        data.rank = fullQuery:GetUInt32(0)
        data.family = fullQuery:GetInt32(1)  -- tinyint signed
        data.type = fullQuery:GetUInt32(2)
        data.npcflag = fullQuery:GetUInt32(3)
        data.unit_flags = fullQuery:GetUInt32(4)
        data.unit_flags2 = fullQuery:GetUInt32(5)
        data.dynamicflags = fullQuery:GetUInt32(6)
        data.speed_walk = fullQuery:GetFloat(7)
        data.speed_run = fullQuery:GetFloat(8)
        data.dmgschool = fullQuery:GetInt32(9)
        data.BaseAttackTime = fullQuery:GetUInt32(10)
        data.RangeAttackTime = fullQuery:GetUInt32(11)
        data.BaseVariance = fullQuery:GetFloat(12)
        data.RangeVariance = fullQuery:GetFloat(13)
        data.unit_class = fullQuery:GetUInt32(14)
        data.type_flags = fullQuery:GetUInt32(15)
        data.lootid = fullQuery:GetUInt32(16)
        data.pickpocketloot = fullQuery:GetUInt32(17)
        data.skinloot = fullQuery:GetUInt32(18)
        data.mingold = fullQuery:GetUInt32(19)
        data.maxgold = fullQuery:GetUInt32(20)
        data.AIName = fullQuery:GetString(21) or ""
        data.MovementType = fullQuery:GetUInt32(22)
        data.HoverHeight = fullQuery:GetFloat(23)
        data.HealthModifier = fullQuery:GetFloat(24)
        data.ManaModifier = fullQuery:GetFloat(25)
        data.ArmorModifier = fullQuery:GetFloat(26)
        data.DamageModifier = fullQuery:GetFloat(27)
        data.ExperienceModifier = fullQuery:GetFloat(28)
        data.CreatureImmunitiesId = fullQuery:GetInt32(29)
        data.flags_extra = fullQuery:GetUInt32(30)
        data.ScriptName = fullQuery:GetString(31) or ""
        data.IconName = fullQuery:GetString(32) or ""
        data.gossip_menu_id = fullQuery:GetUInt32(33)
        data.exp = fullQuery:GetInt32(34)
        data.difficulty_entry_1 = fullQuery:GetUInt32(35)
        data.difficulty_entry_2 = fullQuery:GetUInt32(36)
        data.difficulty_entry_3 = fullQuery:GetUInt32(37)
        data.KillCredit1 = fullQuery:GetUInt32(38)
        data.KillCredit2 = fullQuery:GetUInt32(39)
        data.PetSpellDataId = fullQuery:GetUInt32(40)
        data.VehicleId = fullQuery:GetUInt32(41)
        data.RacialLeader = fullQuery:GetUInt32(42)
        data.movementId = fullQuery:GetUInt32(43)
        data.RegenHealth = fullQuery:GetUInt32(44)
    end

    -- Query addon data from creature_template_addon
    local addonQuery = WorldDBQuery(string.format([[
        SELECT
            path_id, mount, bytes1, bytes2, emote, visibilityDistanceType, auras
        FROM creature_template_addon
        WHERE entry = %d
    ]], entry))

    if addonQuery then
        data.path_id = addonQuery:GetUInt32(0)
        data.mount = addonQuery:GetUInt32(1)
        local bytes = { bytes1 = addonQuery:GetUInt32(2), bytes2 = addonQuery:GetUInt32(3) }
        for fieldName, info in pairs(ADDON_BYTE_FIELDS) do
            data[fieldName] = math.floor(bytes[info.column] / info.factor) % 256
        end
        data.emote = addonQuery:GetUInt32(4)
        data.visibilityDistanceType = addonQuery:GetUInt32(5)
        data.auras = addonQuery:GetString(6) or ""
    end

    -- Query models and scale from creature_template_model (the scale is the same for all models)
    local modelQuery = WorldDBQuery(string.format(
            "SELECT Idx, CreatureDisplayID, DisplayScale FROM creature_template_model WHERE CreatureID = %d",
            entry
    ))

    if modelQuery then
        data.scale = modelQuery:GetFloat(2)
        repeat
            for fieldName, idx in pairs(MODEL_FIELDS) do
                if idx == modelQuery:GetUInt32(0) then
                    data[fieldName] = modelQuery:GetUInt32(1)
                end
            end
        until not modelQuery:NextRow()
    end

    -- Query resistances from creature_template_resistance
    local resistanceQuery = WorldDBQuery(string.format(
            "SELECT School, Resistance FROM creature_template_resistance WHERE CreatureID = %d",
            entry
    ))

    if resistanceQuery then
        repeat
            data["resistance" .. resistanceQuery:GetUInt32(0)] = resistanceQuery:GetInt32(1)
        until not resistanceQuery:NextRow()
    end

    -- Query movement override data from creature_template_movement
    local movementQuery = WorldDBQuery(string.format([[
        SELECT Ground, Swim, Flight, Rooted, Chase, Random, InteractionPauseTimer
        FROM creature_template_movement WHERE CreatureId = %d
    ]], entry))

    if movementQuery then
        data.Ground = movementQuery:GetUInt32(0)
        data.Swim = movementQuery:GetUInt32(1)
        data.Flight = movementQuery:GetUInt32(2)
        data.Rooted = movementQuery:GetUInt32(3)
        data.Chase = movementQuery:GetUInt32(4)
        data.Random = movementQuery:GetUInt32(5)
        data.InteractionPauseTimer = movementQuery:GetUInt32(6)
    end

    -- Send data to client
    AIO.Handle(player, "CreatureTemplateEditor", "ReceiveTemplateData", data)
end

-- =====================================================
-- Creature Template Data Updates
-- =====================================================

-- Update creature template
function CreatureTemplateHandlers.updateCreatureTemplate(player, data)
    if not data or not data.entry then
        Utils.sendMessage(player, "error", "Invalid update data")
        return
    end

    local entry = tonumber(data.entry)
    if not entry or entry <= 0 then
        Utils.sendMessage(player, "error", "Invalid creature entry")
        return
    end

    -- Check GM permission
    if player:GetGMRank() < 2 then
        Utils.sendMessage(player, "error", "Insufficient permissions")
        return
    end

    -- Handle entry ID change if custom entry is provided
    if data.customEntry then
        local newEntry = tonumber(data.customEntry)
        if not newEntry or newEntry <= 0 then
            Utils.sendMessage(player, "error", "Invalid custom entry ID")
            return
        end

        if newEntry ~= entry then
            -- Check if new entry already exists
            local existsQuery = WorldDBQuery("SELECT entry FROM creature_template WHERE entry = " .. newEntry)
            if existsQuery then
                Utils.sendMessage(player, "error",
                        string.format("Entry ID %d already exists. Please choose a different ID.", newEntry))
                return
            end

            -- Update the entry ID, also in the related tables and the spawned creatures
            DatabaseHelper.ChangeTemplateEntry(DatabaseHelper.CREATURE_TEMPLATE_TABLES, newEntry, entry)
            WorldDBQuery(string.format("UPDATE creature SET id = %d WHERE id = %d", newEntry, entry))

            -- Update entry for further processing
            entry = newEntry

            Utils.sendMessage(player, "info",
                    string.format("Entry ID changed to %d", newEntry))
        end
    end

    -- Validate all changes
    if data.changes then
        for fieldName, value in pairs(data.changes) do
            local valid, error = TemplateValidation.ValidateCreatureField(fieldName, value)
            if not valid then
                Utils.sendMessage(player, "error", error)
                return
            end
        end
    end

    -- Separate changes by the table they are in
    local templateChanges = {}
    local addonChanges = {}
    local addonFields = {
        emote = true, visibilityDistanceType = true, mount = true, path_id = true, auras = true
    }
    local movementOverrideFields = {
        Ground = true, Swim = true, Flight = true, Rooted = true,
        Chase = true, Random = true, InteractionPauseTimer = true
    }
    local movementOverrideChanges = {}
    local modelChanges = {}
    local resistanceChanges = {}
    local scaleChange
    -- Bytes to set in the packed addon columns, and the bits to clear for them first
    local addonBits, addonMasks = {}, {}

    -- Write the changes, if there are any
    if data.changes and next(data.changes) then
        for fieldName, value in pairs(data.changes) do
            if addonFields[fieldName] then
                addonChanges[fieldName] = value
            elseif ADDON_BYTE_FIELDS[fieldName] then
                local info = ADDON_BYTE_FIELDS[fieldName]
                addonBits[info.column] = (addonBits[info.column] or 0) + tonumber(value) * info.factor
                addonMasks[info.column] = (addonMasks[info.column] or 0) + 255 * info.factor
            elseif movementOverrideFields[fieldName] then
                movementOverrideChanges[fieldName] = value
            elseif MODEL_FIELDS[fieldName] then
                modelChanges[MODEL_FIELDS[fieldName]] = tonumber(value)
            elseif RESISTANCE_FIELDS[fieldName] then
                resistanceChanges[RESISTANCE_FIELDS[fieldName]] = tonumber(value)
            elseif fieldName == "scale" then
                scaleChange = tonumber(value)
            else
                templateChanges[fieldName] = value
            end
        end

        -- Update creature_template
        if next(templateChanges) then
            local setParts = {}
            for fieldName, value in pairs(templateChanges) do
                table.insert(setParts, string.format("`%s` = %s", fieldName, DatabaseHelper.QuoteValue(value)))
            end

            WorldDBQuery(string.format(
                    "UPDATE creature_template SET %s WHERE entry = %d",
                    table.concat(setParts, ", "), entry
            ))
        end

        -- Update creature_template_addon
        local addonUpdates = {}
        for column, bits in pairs(addonBits) do
            addonChanges[column] = bits
            addonUpdates[column] = string.format("(`%s` & ~%.0f) | %.0f", column, addonMasks[column], bits)
        end
        if next(addonChanges) then
            DatabaseHelper.UpsertTemplateRow("creature_template_addon", "entry", entry, addonChanges, addonUpdates)
        end

        -- Update creature_template_movement
        if next(movementOverrideChanges) then
            DatabaseHelper.UpsertTemplateRow("creature_template_movement", "CreatureId", entry, movementOverrideChanges)
        end

        -- Update creature_template_model. A new model gets the scale of the others, and a model ID of 0
        -- removes that model. Removing comes last, so the scale isn't lost with it.
        for idx, displayId in pairs(modelChanges) do
            if displayId ~= 0 then
                WorldDBQuery(string.format([[
                    INSERT INTO creature_template_model (CreatureID, Idx, CreatureDisplayID, DisplayScale, Probability)
                    SELECT %d, %d, %d, COALESCE(MAX(DisplayScale), 1), 1
                    FROM creature_template_model WHERE CreatureID = %d
                    ON DUPLICATE KEY UPDATE CreatureDisplayID = %d
                ]], entry, idx, displayId, entry, displayId))
            end
        end
        for idx, displayId in pairs(modelChanges) do
            if displayId == 0 then
                WorldDBQuery(string.format(
                        "DELETE FROM creature_template_model WHERE CreatureID = %d AND Idx = %d",
                        entry, idx
                ))
            end
        end
        if scaleChange then
            WorldDBQuery(string.format(
                    "UPDATE creature_template_model SET DisplayScale = %s WHERE CreatureID = %d",
                    tostring(scaleChange), entry
            ))
        end

        -- Update creature_template_resistance
        for school, resistance in pairs(resistanceChanges) do
            WorldDBQuery(string.format([[
                INSERT INTO creature_template_resistance (CreatureID, School, Resistance) VALUES (%d, %d, %d)
                ON DUPLICATE KEY UPDATE Resistance = %d
            ]], entry, school, resistance, resistance))
        end

        Utils.sendMessage(player, "success",
                string.format("Successfully updated creature template %d", entry))

        -- Send updated data back to client
        CreatureTemplateHandlers.getCreatureTemplateData(player, entry)
    else
        Utils.sendMessage(player, "info", "No changes to save")
    end
end

-- =====================================================
-- Creature Template Duplication
-- =====================================================

-- Duplicate creature with template
function CreatureTemplateHandlers.duplicateCreatureWithTemplate(player, data)
    if not data or not data.entry then
        Utils.sendMessage(player, "error", "Invalid duplication data")
        return
    end

    local sourceEntry = tonumber(data.entry)
    if not sourceEntry or sourceEntry <= 0 then
        Utils.sendMessage(player, "error", "Invalid source creature entry")
        return
    end

    -- Check GM permission
    if player:GetGMRank() < 2 then
        Utils.sendMessage(player, "error", "Insufficient permissions")
        return
    end

    -- Use the custom entry if one is given, or find the next available one
    local newEntry = tonumber(data.customEntry)
    if newEntry and WorldDBQuery(string.format("SELECT entry FROM creature_template WHERE entry = %d", newEntry)) then
        Utils.sendMessage(player, "error",
                string.format("Entry ID %d already exists. Please choose a different ID.", newEntry))
        return
    end
    newEntry = newEntry or CreatureTemplateHandlers.getNextAvailableEntry()
    if not newEntry then
        Utils.sendMessage(player, "error", "Could not find available entry ID")
        return
    end

    -- Get source template data
    local sourceQuery = WorldDBQuery(string.format(
            "SELECT * FROM creature_template WHERE entry = %d",
            sourceEntry
    ))

    if not sourceQuery then
        Utils.sendMessage(player, "error", "Source creature template not found")
        return
    end

    -- Clone the creature template and its rows in the related tables
    DatabaseHelper.CloneTemplate(DatabaseHelper.CREATURE_TEMPLATE_TABLES, newEntry, sourceEntry)

    -- Apply any changes from the data
    if data.changes and next(data.changes) then
        local updateData = {
            entry = newEntry,
            changes = data.changes
        }
        CreatureTemplateHandlers.updateCreatureTemplate(player, updateData)
    end

    Utils.sendMessage(player, "success",
            string.format("Successfully duplicated creature %d as %d", sourceEntry, newEntry))

    -- Send new template data to client
    CreatureTemplateHandlers.getCreatureTemplateData(player, newEntry)
end

-- =====================================================
-- Utility Functions
-- =====================================================

-- Get next available creature entry
function CreatureTemplateHandlers.getNextAvailableEntry(player)
    -- Start from a high number to avoid conflicts with official content
    local startEntry = 500000

    -- Find the highest existing custom entry
    local maxQuery = WorldDBQuery("SELECT MAX(entry) FROM creature_template WHERE entry >= " .. startEntry)
    if maxQuery then
        local maxEntry = maxQuery:GetUInt32(0)
        if maxEntry and maxEntry >= startEntry then
            startEntry = maxEntry + 1
        end
    end

    -- Find next available entry (check for gaps)
    for i = startEntry, startEntry + 1000 do
        local existsQuery = WorldDBQuery("SELECT entry FROM creature_template WHERE entry = " .. i)
        if not existsQuery then
            if player then
                AIO.Handle(player, "CreatureTemplateEditor", "ReceiveNextAvailableEntry", i)
            end
            return i
        end
    end

    -- If we get here, couldn't find an available entry
    if player then
        Utils.sendMessage(player, "error", "Could not find available entry ID")
    end
    return nil
end

-- Create blank creature template
function CreatureTemplateHandlers.createBlankCreatureTemplate(player)
    -- Check GM permission
    if player:GetGMRank() < 2 then
        Utils.sendMessage(player, "error", "Insufficient permissions")
        return
    end

    local newEntry = CreatureTemplateHandlers.getNextAvailableEntry()
    if not newEntry then
        Utils.sendMessage(player, "error", "Could not find available entry ID")
        return
    end

    -- Create minimal creature template
    local insertQuery = string.format([[
        INSERT INTO creature_template
        (entry, name, subname, minlevel, maxlevel, faction, npcflag, speed_walk, speed_run, `rank`,
         dmgschool, BaseAttackTime, RangeAttackTime, BaseVariance, RangeVariance, unit_class, unit_flags,
         unit_flags2, dynamicflags, family, type, type_flags, lootid, pickpocketloot, skinloot,
         mingold, maxgold, AIName, MovementType, HoverHeight, HealthModifier, ManaModifier,
         ArmorModifier, DamageModifier, ExperienceModifier, RacialLeader, RegenHealth,
         CreatureImmunitiesId, flags_extra)
        VALUES
        (%d, 'New Creature', '', 1, 1, 35, 0, 1.0, 1.14286, 0,
         0, 2000, 2000, 1.0, 1.0, 0, 0,
         0, 0, 0, 0, 0, 0, 0, 0,
         0, 0, '', 0, 1.0, 1.0, 1.0,
         1.0, 1.0, 1.0, 0, 1,
         0, 0)
    ]], newEntry)

    WorldDBQuery(insertQuery)
    Utils.sendMessage(player, "success",
            string.format("Created blank creature template with entry %d", newEntry))

    -- Send new template data to client
    CreatureTemplateHandlers.getCreatureTemplateData(player, newEntry)
end

return CreatureTemplateHandlers