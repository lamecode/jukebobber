local ADDON_NAME = ...
local FEEDBACK_URL = "https://github.com/lamecode/jukebobber/issues"

------------------------------------------------------------
-- Sounds
------------------------------------------------------------
-- Sounds shipped with Jukebobber itself. Players should NOT edit this file (updates overwrite it):
-- they use the separate Jukebobber_UserSounds addon, and any sound registered with
-- LibSharedMedia-3.0 by other addons appears in the dropdowns automatically.
-- Put .ogg/.mp3 files in Jukebobber/sounds/ and list them:
--   ["My splash"] = "Interface\\AddOns\\Jukebobber\\sounds\\splash.ogg",
-- (WoW only loads new files after a full game restart, not /reload.)
local EXTRA_PATH = "Interface\\AddOns\\Jukebobber\\ExtraSounds\\"
local CUSTOM_SOUNDS = {
    ["Alarm Futuristic"]   = EXTRA_PATH .. "alarm_futuristic.ogg",
    ["DL High Funk"]       = EXTRA_PATH .. "DL_HighFunk.ogg",
    ["Error Futuristic"]   = EXTRA_PATH .. "error_futuristic.ogg",
    ["FLS Alright 001"]    = EXTRA_PATH .. "FLS_Alright001.ogg",
    ["FLS Tomn 06"]        = EXTRA_PATH .. "FLS_Tomn06.ogg",
    ["Halt Futuristic"]    = EXTRA_PATH .. "halt_futuristic.ogg",
    ["JHO Breath"]         = EXTRA_PATH .. "JHOBreath.ogg",
    ["No Futuristic"]      = EXTRA_PATH .. "no_futuristic.ogg",
    ["Over Lower Tom 002"] = EXTRA_PATH .. "OverLowerTom_002bogg.ogg",
    ["RD Clap Long"]       = EXTRA_PATH .. "RD_Clap_long.ogg",
    ["RD Clap Short"]      = EXTRA_PATH .. "RD_Clap_short.ogg",
    ["RD Snare 10"]        = EXTRA_PATH .. "RD_Snare_10.ogg",
    ["RD Wood"]            = EXTRA_PATH .. "RD_Wood.ogg",
    ["Rising Futuristic"]  = EXTRA_PATH .. "rising_futuristic.ogg",
    ["VidF Ping 01"]       = EXTRA_PATH .. "VidFPing_01.ogg",
    ["VOC Activate"]       = EXTRA_PATH .. "VOC_Activate.ogg",
    ["VOC Go"]             = EXTRA_PATH .. "VOC_Go.ogg",
    ["Warning Futuristic"] = EXTRA_PATH .. "warning_futuristic.ogg",
}

-- Built-in Blizzard sounds, looked up by SOUNDKIT name. Names missing from this client are skipped.
local BUILTIN_SOUNDS = {
    "MAP_PING", "UI_BNET_TOAST", "TUTORIAL_POPUP", "READY_CHECK", "RAID_WARNING",
    "LEVELUP", "IG_QUEST_LIST_COMPLETE", "IG_QUEST_FAILED", "ALARM_CLOCK_WARNING_2",
    "AUCTION_WINDOW_OPEN", "AUCTION_WINDOW_CLOSE", "LOOT_WINDOW_COIN_SOUND",
    "UI_EPICLOOT_TOAST", "IG_PLAYER_INVITE", "IG_MAINMENU_OPEN",
}

local EVENTS = {
    { key = "landed",      label = "Cast landed in water",              default = "VidF Ping 01" },
    { key = "badcast",     label = "Cast did not land",                 default = "Error Futuristic" },
    { key = "looted",      label = "Fish looted",                       default = "RD Wood" },
    { key = "escaped",     label = "Fish got away",                     default = "Error Futuristic" },
    { key = "nofish",      label = "No fish hooked (reeled too early)", default = "Halt Futuristic" },
    { key = "lureexpired", label = "Lure expired",                      default = "Rising Futuristic" },
}

local CHANNELS = {
    SFX      = { vol = "Sound_SFXVolume",      enable = "Sound_EnableSFX" },
    Ambience = { vol = "Sound_AmbienceVolume", enable = "Sound_EnableAmbience" },
    Dialog   = { vol = "Sound_DialogVolume",   enable = "Sound_EnableDialog" },
    Music    = { vol = "Sound_MusicVolume",    enable = "Sound_EnableMusic" },
}
local CHANNEL_ORDER = { "SFX", "Ambience", "Dialog", "Music" }

local DEFAULTS = {
    duck = false,
    keepChannel = "SFX",
    debug = false,
    showBar = true,
    barScale = 1.0,
    showMinimap = true,
    minimapAngle = 220,
    statsEnabled = true,
    statsMode = "session",
    pole = "Auto",
    castKey = "",
    setupShown = false,
}
for _, ev in ipairs(EVENTS) do
    DEFAULTS[ev.key] = ev.default
    DEFAULTS[ev.key .. "_vol"] = 1.0
end

local db

local function Print(...)
    print("|cff33ccffJukebobber:|r", ...)
end

local function GetCVarVal(name)
    if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
    if GetCVar then return GetCVar(name) end
end

local function SetCVarVal(name, value)
    if C_CVar and C_CVar.SetCVar then return C_CVar.SetCVar(name, value) end
    if SetCVar then return SetCVar(name, value) end
end

local function ItemInfoInstant(item)
    if C_Item and C_Item.GetItemInfoInstant then return C_Item.GetItemInfoInstant(item) end
    if GetItemInfoInstant then return GetItemInfoInstant(item) end
end

local function ItemCount(item)
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(item) end
    if GetItemCount then return GetItemCount(item) end
    return 0
end

local function EquipItem(item, slot)
    if C_Item and C_Item.EquipItemByName then return C_Item.EquipItemByName(item, slot) end
    if EquipItemByName then return EquipItemByName(item, slot) end
end

local function BagNumSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) end
    if GetContainerNumSlots then return GetContainerNumSlots(bag) end
    return 0
end

local function BagItemLink(bag, slot)
    if C_Container and C_Container.GetContainerItemLink then return C_Container.GetContainerItemLink(bag, slot) end
    if GetContainerItemLink then return GetContainerItemLink(bag, slot) end
end

local function BagItemID(bag, slot)
    if C_Container and C_Container.GetContainerItemID then return C_Container.GetContainerItemID(bag, slot) end
    if GetContainerItemID then return GetContainerItemID(bag, slot) end
end

local function LSM()
    return LibStub and LibStub("LibSharedMedia-3.0", true) or nil
end

-- Sound name -> file path (string) or sound kit id (number).
-- Lookup order: bundled sounds, saved userSounds (JukebobberDB), Jukebobber_UserSounds addon, LibSharedMedia, Blizzard SOUNDKIT.
local USER_SOUNDS_PATH = "Interface\\AddOns\\Jukebobber_UserSounds\\"

local function NormalizeUserSoundPath(path)
    if type(path) ~= "string" then return nil end
    path = strtrim(path):gsub("/", "\\")
    if path == "" then return nil end
    if not path:find("\\", 1, true) then
        path = USER_SOUNDS_PATH .. path
    end
    return path
end

local function ResolveSound(key)
    local custom = CUSTOM_SOUNDS[key]
        or (db and db.userSounds and db.userSounds[key])
        or (JukebobberUserSounds and JukebobberUserSounds[key])
    if custom then return custom end
    local lsm = LSM()
    if lsm and lsm:IsValid("sound", key) then return lsm:Fetch("sound", key) end
    if SOUNDKIT and SOUNDKIT[key] then return SOUNDKIT[key] end
end

local SEP_LABELS = {
    __SEP_EXTRA__  = "|cff888888── Extra Sounds ──|r",
    __SEP_CUSTOM__ = "|cff888888── Custom Sounds ──|r",
    __SEP_LSM__    = "|cff888888── SharedMedia ──|r",
}

local function IsSeparator(key)
    return SEP_LABELS[key] ~= nil
end

local function Label(key)
    if SEP_LABELS[key] then return SEP_LABELS[key] end
    if key == "None" then return "None" end
    if key:match("^[A-Z0-9_]+$") and SOUNDKIT and SOUNDKIT[key] then
        return (key:gsub("_", " "):lower():gsub("^%l", string.upper))
    end
    return key
end

local function GetSoundList()
    local list, seen = { "None" }, { None = true }
    for _, name in ipairs(BUILTIN_SOUNDS) do
        if SOUNDKIT and SOUNDKIT[name] and not seen[name] then
            seen[name] = true
            list[#list + 1] = name
        end
    end

    local function AppendGroup(sepKey, tbl, isArray)
        if not tbl then return end
        local group = {}
        if isArray then
            for _, name in ipairs(tbl) do
                if type(name) == "string" and not seen[name] then
                    seen[name] = true
                    group[#group + 1] = name
                end
            end
        else
            for name in pairs(tbl) do
                if type(name) == "string" and not seen[name] then
                    seen[name] = true
                    group[#group + 1] = name
                end
            end
        end
        if #group > 0 then
            table.sort(group, function(a, b) return a:lower() < b:lower() end)
            list[#list + 1] = sepKey
            for _, name in ipairs(group) do list[#list + 1] = name end
        end
    end

    AppendGroup("__SEP_EXTRA__", CUSTOM_SOUNDS, false)

    local userSounds = {}
    if JukebobberUserSounds then
        for k, v in pairs(JukebobberUserSounds) do userSounds[k] = v end
    end
    if db and db.userSounds then
        for k, v in pairs(db.userSounds) do userSounds[k] = v end
    end
    AppendGroup("__SEP_CUSTOM__", userSounds, false)

    local lsm = LSM()
    if lsm then
        AppendGroup("__SEP_LSM__", lsm:List("sound"), true)
    end

    return list
end

local origMasterVolume
local masterRestoreToken = 0

local function RestoreMasterVolume()
    if origMasterVolume ~= nil then
        SetCVarVal("Sound_MasterVolume", origMasterVolume)
        origMasterVolume = nil
    end
end

local function Play(key, volume)
    if not key or key == "None" or IsSeparator(key) then return end
    volume = tonumber(volume)
    if volume == nil then volume = 1.0 end
    if volume <= 0 then return end
    -- Alerts play on the Master channel so they stay audible while other channels are ducked.
    local value = ResolveSound(key)
    if type(value) ~= "number" and (type(value) ~= "string" or value == "") then
        if db and db.debug then Print("sound not found:", tostring(key)) end
        return
    end

    if volume < 0.99 and C_Timer and C_Timer.After then
        if origMasterVolume == nil then
            origMasterVolume = GetCVarVal("Sound_MasterVolume")
        end
        local base = tonumber(origMasterVolume) or 1.0
        SetCVarVal("Sound_MasterVolume", string.format("%.3f", base * volume))
        masterRestoreToken = masterRestoreToken + 1
        local token = masterRestoreToken
        C_Timer.After(1.8, function()
            if token == masterRestoreToken then
                RestoreMasterVolume()
            end
        end)
    end

    if type(value) == "number" then
        PlaySound(value, "Master")
    else
        PlaySoundFile(value, "Master")
    end
end

local function PlayEvent(evKey)
    if not db then return end
    Play(db[evKey], db[evKey .. "_vol"])
end

------------------------------------------------------------
-- Volume ducking
------------------------------------------------------------
-- Original volumes are kept in db.saved so they can be restored after a crash or disconnect.
local function Duck()
    if not db or not db.duck or db.saved then return end
    db.saved = {}
    for channel, info in pairs(CHANNELS) do
        if channel ~= db.keepChannel then
            for _, cvar in pairs(info) do
                local cur = GetCVarVal(cvar)
                if cur ~= nil then
                    db.saved[cvar] = cur
                    SetCVarVal(cvar, "0")
                end
            end
        end
    end
    if db.debug then Print("channels ducked, keeping:", db.keepChannel) end
end

local function Restore()
    if not db or not db.saved then return end
    for cvar, value in pairs(db.saved) do
        SetCVarVal(cvar, value)
    end
    db.saved = nil
    if db.debug then Print("channels restored") end
end

------------------------------------------------------------
-- Fishing detection
------------------------------------------------------------
local FISHING_IDS = {
    [7620] = true, [7731] = true, [7732] = true, [18248] = true,
    [33095] = true, [51294] = true, [131474] = true, [131490] = true,
}
local fishingName

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function IsFishing(spellID)
    if not spellID then return false end
    if FISHING_IDS[spellID] then return true end
    if not fishingName then
        for id in pairs(FISHING_IDS) do
            fishingName = SpellName(id)
            if fishingName then break end
        end
    end
    return fishingName ~= nil and SpellName(spellID) == fishingName
end

local state = { casting = false, channeling = false, outcome = nil, stopTime = 0, sentTime = 0, badcastTime = 0, lootRecorded = false }

local function NewStatsTable()
    return {
        castsWithLure = 0,
        castsWithoutLure = 0,
        caught = 0,
        missed = 0,
        premature = 0,
        escaped = 0,
        items = {},
        lures = {},
    }
end

local sessionStats = NewStatsTable()
local UpdateStatsFrame

local function EnsureSavedStats()
    if not db then return end
    if not db.savedStats then
        db.savedStats = NewStatsTable()
    else
        local def = NewStatsTable()
        for k, v in pairs(def) do
            if db.savedStats[k] == nil then db.savedStats[k] = v end
        end
    end
end

local function RecordStat(field, amount)
    amount = amount or 1
    sessionStats[field] = (sessionStats[field] or 0) + amount
    if db then
        EnsureSavedStats()
        db.savedStats[field] = (db.savedStats[field] or 0) + amount
    end
    if UpdateStatsFrame then UpdateStatsFrame() end
end

local function RecordStatItem(bucket, itemID, amount, name, link)
    if not itemID or not amount or amount <= 0 then return end
    local function AddTo(tbl)
        local entry = tbl[bucket][itemID]
        if not entry then
            entry = { count = 0, name = name, link = link }
            tbl[bucket][itemID] = entry
        end
        entry.count = entry.count + amount
        if name and not entry.name then entry.name = name end
        if link and not entry.link then entry.link = link end
    end
    AddTo(sessionStats)
    if db then
        EnsureSavedStats()
        AddTo(db.savedStats)
    end
    if UpdateStatsFrame then UpdateStatsFrame() end
end

local function PlayBadCast()
    local now = GetTime()
    if (now - state.badcastTime) < 0.5 then return end
    state.badcastTime = now
    RecordStat("missed", 1)
    PlayEvent("badcast")
end

local function Finish(outcome)
    if state.outcome then return end
    state.outcome = outcome
    if outcome == "looted" then
        RecordStat("caught", 1)
    elseif outcome == "nofish" then
        RecordStat("premature", 1)
    elseif outcome == "escaped" then
        RecordStat("escaped", 1)
    end
    if db.debug then Print("outcome:", outcome, "sound:", tostring(db[outcome])) end
    PlayEvent(outcome)
end

local function Matches(msg, ...)
    if type(msg) ~= "string" then return false end
    for i = 1, select("#", ...) do
        local g = select(i, ...)
        if g and msg == g then return true end
    end
    return false
end

------------------------------------------------------------
-- Fishing pole, lures & floating bar
------------------------------------------------------------
local LURES = {
    118391, -- Worm Supreme (+200)
    68049,  -- Heat-Treated Spinning Lure (+150)
    46006,  -- Glow Worm (+100)
    34861,  -- Sharpened Fish Hook (+100)
    6533,   -- Aquadynamic Fish Attractor (+100)
    7307,   -- Flesh Eating Worm (+75)
    6532,   -- Bright Baubles (+75)
    6811,   -- Aquadynamic Fish Lens (+50)
    6530,   -- Nightcrawlers (+50)
    6529,   -- Shiny Bauble (+25)
    67404,  -- Glass Fishing Bobber (+15)
}

local DEFAULT_POLE_ICON = "Interface\\Icons\\INV_Fishingpole_02"
local DEFAULT_LURE_ICON = "Interface\\Icons\\INV_Misc_Orb_03"

local function IsFishingPoleItem(item)
    if not item then return false end
    local _, _, subType, _, _, classID, subClassID = ItemInfoInstant(item)
    return (classID == 2 and subClassID == 20) or subType == "Fishing Poles"
end

local function IsPoleEquipped()
    local link = GetInventoryItemLink("player", 16)
    return link ~= nil and IsFishingPoleItem(link)
end

local function ScanPolesInBags()
    local poles, seen = {}, {}
    local function Add(link)
        if not link or not IsFishingPoleItem(link) then return end
        local id = ItemInfoInstant(link)
        local key = id and tostring(id) or link
        if not seen[key] then
            seen[key] = true
            local name = link:match("%[(.-)%]") or link
            poles[#poles + 1] = { key = key, link = link, name = name, icon = select(5, ItemInfoInstant(link)) }
        end
    end
    Add(GetInventoryItemLink("player", 16))
    for bag = 0, 4 do
        for slot = 1, BagNumSlots(bag) do
            Add(BagItemLink(bag, slot))
        end
    end
    return poles
end

local function ResolveTargetPole()
    if db and db.pole and db.pole ~= "Auto" and db.pole ~= "" then
        local num = tonumber(db.pole)
        return num or db.pole
    end
    local poles = ScanPolesInBags()
    if poles[1] then return poles[1].link end
end

local function FindBestLure()
    for _, itemID in ipairs(LURES) do
        if ItemCount(itemID) > 0 then
            return itemID
        end
    end
end

local function FormatTimeShort(ms)
    local sec = math.floor((ms or 0) / 1000)
    if sec >= 60 then
        return math.ceil(sec / 60) .. "m"
    elseif sec > 0 then
        return sec .. "s"
    end
    return ""
end

local function FormatTimerMMSS(ms)
    local sec = math.max(0, math.floor((ms or 0) / 1000))
    if sec <= 0 then return "" end
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local bar, poleBtn, lureBtn
local pendingBarUpdate = false
local lureGlowSuppressed = false
local wasLureActive = false

local function SaveBarPosition()
    if not bar or not db then return end
    local point, _, relPoint, x, y = bar:GetPoint(1)
    if point then
        db.barPos = { point = point, relPoint = relPoint, x = x, y = y }
    end
end

local function EquipFishingPole()
    if InCombatLockdown() then
        Print("Cannot swap weapons while in combat.")
        return
    end
    local pole = ResolveTargetPole()
    if not pole then
        Print("No fishing pole found in your bags.")
        return
    end
    local cur16 = GetInventoryItemLink("player", 16)
    if not (cur16 and IsFishingPoleItem(cur16)) then
        db.savedWeapons = {
            mainHand = cur16,
            offHand  = GetInventoryItemLink("player", 17),
        }
    end
    EquipItem(pole, 16)
    if db.debug then Print("equipping pole:", tostring(pole)) end
end

local function RestoreWeapons()
    if InCombatLockdown() then
        Print("Cannot swap weapons while in combat.")
        return
    end
    if not db.savedWeapons or (not db.savedWeapons.mainHand and not db.savedWeapons.offHand) then
        Print("No saved weapons to restore.")
        return
    end
    if db.savedWeapons.mainHand then
        EquipItem(db.savedWeapons.mainHand, 16)
    end
    if db.savedWeapons.offHand then
        EquipItem(db.savedWeapons.offHand, 17)
    end
    db.savedWeapons = nil
    if db.debug then Print("restored saved weapons") end
end

local function UpdateBar()
    if not bar or not db then return end

    -- Pole button visuals
    local pole = ResolveTargetPole()
    local equipped = IsPoleEquipped()
    local savedItem = db.savedWeapons and (db.savedWeapons.mainHand or db.savedWeapons.offHand)
    local poleIcon
    if equipped and savedItem then
        poleIcon = select(5, ItemInfoInstant(savedItem)) or GetInventoryItemTexture("player", 16) or DEFAULT_POLE_ICON
    else
        poleIcon = (equipped and GetInventoryItemTexture("player", 16))
            or (pole and select(5, ItemInfoInstant(pole)))
            or DEFAULT_POLE_ICON
    end
    poleBtn.icon:SetTexture(poleIcon)
    poleBtn.icon:SetDesaturated(not pole and not equipped)
    if equipped then
        poleBtn.border:SetColorTexture(0.2, 0.9, 0.2, 0.9)
    else
        poleBtn.border:SetColorTexture(0.35, 0.35, 0.35, 0.9)
    end

    -- Lure button visuals + secure macro
    local hasEnchant, enchantExp = GetWeaponEnchantInfo()
    local lureActive = (equipped and hasEnchant) and true or false
    if wasLureActive and not lureActive and equipped then
        PlayEvent("lureexpired")
        if db.debug then Print("lure expired") end
    end
    wasLureActive = lureActive
    local bestLure = FindBestLure()

    if lureActive then
        lureBtn.border:SetColorTexture(0.2, 0.9, 0.2, 0.9)
        lureBtn.icon:SetTexture((bestLure and select(5, ItemInfoInstant(bestLure))) or DEFAULT_LURE_ICON)
        lureBtn.icon:SetDesaturated(false)
        lureBtn.text:SetText("")
        lureBtn.timerText:SetText(FormatTimerMMSS(enchantExp))
        lureBtn.glow:Hide()
    elseif bestLure then
        lureBtn.border:SetColorTexture(0.85, 0.65, 0.15, 0.9)
        lureBtn.icon:SetTexture(select(5, ItemInfoInstant(bestLure)) or DEFAULT_LURE_ICON)
        lureBtn.icon:SetDesaturated(not equipped)
        local count = ItemCount(bestLure)
        lureBtn.text:SetText(count > 0 and tostring(count) or "")
        lureBtn.timerText:SetText("")
        if equipped and not lureGlowSuppressed then
            lureBtn.glow:Show()
        else
            lureBtn.glow:Hide()
        end
    else
        lureBtn.border:SetColorTexture(0.35, 0.35, 0.35, 0.9)
        lureBtn.icon:SetTexture(DEFAULT_LURE_ICON)
        lureBtn.icon:SetDesaturated(true)
        lureBtn.text:SetText("")
        lureBtn.timerText:SetText("")
        if equipped and not lureGlowSuppressed then
            lureBtn.glow:Show()
        else
            lureBtn.glow:Hide()
        end
    end

    if InCombatLockdown() then
        pendingBarUpdate = true
        return
    end
    pendingBarUpdate = false

    bar:SetScale(db.barScale or 1.0)
    if db.showBar then bar:Show() else bar:Hide() end

    if equipped and not lureActive and bestLure then
        lureBtn:SetAttribute("type1", "macro")
        lureBtn:SetAttribute("macrotext1", "/use item:" .. bestLure .. "\n/use 16")
    else
        lureBtn:SetAttribute("type1", "macro")
        lureBtn:SetAttribute("macrotext1", "")
    end
end

local function CreateSquareButton(parent, size, isSecure)
    local btn = CreateFrame("Button", nil, parent, isSecure and "SecureActionButtonTemplate" or nil)
    btn:SetSize(size, size)

    local border = btn:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.35, 0.35, 0.35, 0.9)
    btn.border = border

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 2, -2)
    hl:SetPoint("BOTTOMRIGHT", -2, 2)
    hl:SetColorTexture(1, 1, 1, 0.2)

    local text = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    text:SetPoint("BOTTOMRIGHT", -3, 3)
    btn.text = text

    return btn
end

local function BuildFloatingBar()
    if bar then return end
    bar = CreateFrame("Frame", "JukebobberBar", UIParent)
    bar:SetSize(82, 42)
    bar:SetMovable(true)
    bar:EnableMouse(true)
    bar:SetClampedToScreen(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function(self) self:StartMoving() end)
    bar:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveBarPosition()
    end)

    if db.barPos and db.barPos.point then
        bar:SetPoint(db.barPos.point, UIParent, db.barPos.relPoint or db.barPos.point, db.barPos.x or 0, db.barPos.y or 0)
    else
        bar:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
    end

    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.7)

    poleBtn = CreateSquareButton(bar, 34, false)
    poleBtn:SetPoint("LEFT", bar, "LEFT", 4, 0)
    poleBtn:RegisterForClicks("LeftButtonUp")
    poleBtn:RegisterForDrag("LeftButton")
    poleBtn:SetScript("OnDragStart", function()
        if IsShiftKeyDown() then bar:StartMoving() end
    end)
    poleBtn:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        SaveBarPosition()
    end)
    poleBtn:SetScript("OnClick", function()
        if IsPoleEquipped() and db.savedWeapons and (db.savedWeapons.mainHand or db.savedWeapons.offHand) then
            RestoreWeapons()
        else
            EquipFishingPole()
        end
    end)
    poleBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Jukebobber: Fishing Pole")
        if IsPoleEquipped() and db.savedWeapons and (db.savedWeapons.mainHand or db.savedWeapons.offHand) then
            GameTooltip:AddLine("Left-Click: Re-equip saved weapons", 1, 1, 1)
            GameTooltip:AddLine("Saved: " .. (db.savedWeapons.mainHand or "None") ..
                (db.savedWeapons.offHand and (" / " .. db.savedWeapons.offHand) or ""), 0.4, 0.9, 0.4)
        else
            GameTooltip:AddLine("Left-Click: Equip fishing pole (saves weapons)", 1, 1, 1)
        end
        GameTooltip:AddLine("Shift-Drag: Move bar", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    poleBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    lureBtn = CreateSquareButton(bar, 34, true)
    lureBtn:SetPoint("LEFT", poleBtn, "RIGHT", 6, 0)
    lureBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    lureBtn:SetAttribute("useOnKeyDown", false)
    lureBtn:RegisterForDrag("LeftButton")

    local glow = CreateFrame("Frame", nil, lureBtn)
    glow:SetSize(46, 46)
    glow:SetPoint("CENTER")
    glow:Hide()

    local glowBorder = glow:CreateTexture(nil, "OVERLAY")
    glowBorder:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glowBorder:SetBlendMode("ADD")
    glowBorder:SetVertexColor(1, 0.82, 0.15, 0.9)
    glowBorder:SetSize(64, 64)
    glowBorder:SetPoint("CENTER")

    local sparks = {}
    for i = 1, 4 do
        local s = glow:CreateTexture(nil, "OVERLAY")
        s:SetTexture("Interface\\Cooldown\\star4")
        s:SetBlendMode("ADD")
        s:SetVertexColor(1, 0.9, 0.25, 1)
        s:SetSize(16, 16)
        sparks[i] = s
    end

    local glowAngle = 0
    glow:SetScript("OnUpdate", function(_, dt)
        glowAngle = (glowAngle + dt * 2.8) % (math.pi * 2)
        for i = 1, 4 do
            local a = glowAngle + (i - 1) * (math.pi / 2)
            sparks[i]:SetPoint("CENTER", lureBtn, "CENTER", math.cos(a) * 19, math.sin(a) * 19)
        end
        glowBorder:SetAlpha(0.55 + 0.45 * math.abs(math.sin(glowAngle * 1.5)))
    end)
    lureBtn.glow = glow

    local timerText = lureBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    timerText:SetPoint("TOP", lureBtn, "BOTTOM", 0, -3)
    timerText:SetTextColor(0.2, 0.95, 0.2)
    lureBtn.timerText = timerText

    lureBtn:SetScript("OnDragStart", function()
        if IsShiftKeyDown() then bar:StartMoving() end
    end)
    lureBtn:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        SaveBarPosition()
    end)
    lureBtn:HookScript("OnClick", function(_, button)
        if button == "RightButton" then
            lureGlowSuppressed = true
            UpdateBar()
        end
    end)
    lureBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Jukebobber: Fishing Lure")
        local equipped = IsPoleEquipped()
        local hasEnchant, enchantExp = GetWeaponEnchantInfo()
        local bestLure = FindBestLure()
        if equipped and hasEnchant then
            GameTooltip:AddLine("Lure active (" .. FormatTimerMMSS(enchantExp) .. " remaining)", 0.2, 0.9, 0.2)
        elseif not equipped then
            GameTooltip:AddLine("Equip a fishing pole first.", 0.9, 0.4, 0.4)
        elseif bestLure then
            local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(bestLure)
                or (GetItemInfo and GetItemInfo(bestLure))
                or ("Item " .. bestLure)
            GameTooltip:AddLine("Left-Click: Apply " .. name, 1, 1, 1)
            if not lureGlowSuppressed then
                GameTooltip:AddLine("Right-Click: Hide glow until next load", 0.7, 0.7, 0.7)
            end
        else
            GameTooltip:AddLine("No fishing lures found in bags.", 0.9, 0.4, 0.4)
        end
        GameTooltip:Show()
    end)
    lureBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local elapsed = 0
    bar:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.5 then return end
        elapsed = 0
        if IsPoleEquipped() then
            local hasEnchant, enchantExp = GetWeaponEnchantInfo()
            if hasEnchant then
                lureBtn.timerText:SetText(FormatTimerMMSS(enchantExp))
            elseif lureBtn.timerText:GetText() ~= "" then
                UpdateBar()
            end
        elseif lureBtn.timerText:GetText() ~= "" then
            UpdateBar()
        end
    end)

    UpdateBar()
end

------------------------------------------------------------
-- Cast & reel keybind
------------------------------------------------------------
local keyOwner = CreateFrame("Frame")
local castBtn = CreateFrame("Button", "JukebobberCastButton", UIParent, "SecureActionButtonTemplate")
castBtn:SetAttribute("type", "spell")
castBtn:SetAttribute("spell", "Fishing")
castBtn:RegisterForClicks("AnyUp", "AnyDown")

local pendingBindingUpdate = false

local function UpdateCastKeyBinding()
    if InCombatLockdown() then
        pendingBindingUpdate = true
        return
    end
    pendingBindingUpdate = false
    ClearOverrideBindings(keyOwner)
    local fishing = SpellName(7620) or "Fishing"
    castBtn:SetAttribute("spell", fishing)
    if db and db.castKey and db.castKey ~= "" then
        if state.channeling then
            SetOverrideBinding(keyOwner, true, db.castKey, "INTERACTTARGET")
        else
            SetOverrideBindingClick(keyOwner, true, db.castKey, "JukebobberCastButton")
        end
    end
end

local bindFrame
local function OpenKeybindCapture(onBound)
    if not bindFrame then
        bindFrame = CreateFrame("Frame", "JukebobberKeybindFrame", UIParent)
        bindFrame:SetSize(300, 110)
        bindFrame:SetPoint("CENTER")
        bindFrame:SetFrameStrata("DIALOG")
        bindFrame:EnableKeyboard(true)
        bindFrame:EnableMouse(true)

        local bg = bindFrame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.08, 0.08, 0.1, 0.95)

        local title = bindFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOP", 0, -14)
        title:SetText("Press a key to bind Cast / Reel")

        local sub = bindFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOP", title, "BOTTOM", 0, -10)
        sub:SetText("Press ESC to cancel, or Backspace to clear.")

        local cur = bindFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        cur:SetPoint("BOTTOM", 0, 16)
        bindFrame.cur = cur
    end

    bindFrame.cur:SetText("Current: " .. (db.castKey ~= "" and db.castKey or "Unbound"))
    bindFrame:SetScript("OnKeyDown", function(self, key)
        if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL"
            or key == "LALT" or key == "RALT" or key == "UNKNOWN" then
            return
        end
        if key == "ESCAPE" then
            self:Hide()
            return
        end
        if key == "BACKSPACE" then
            db.castKey = ""
        else
            local prefix = ""
            if IsAltKeyDown() then prefix = prefix .. "ALT-" end
            if IsControlKeyDown() then prefix = prefix .. "CTRL-" end
            if IsShiftKeyDown() then prefix = prefix .. "SHIFT-" end
            db.castKey = prefix .. key
        end
        UpdateCastKeyBinding()
        Print("Cast/Reel key:", db.castKey ~= "" and db.castKey or "Unbound")
        self:Hide()
        if onBound then onBound() end
    end)
    bindFrame:Show()
end

------------------------------------------------------------
-- Minimap button
------------------------------------------------------------
local minimapBtn

local function UpdateMinimapPosition()
    if not minimapBtn or not Minimap then return end
    local angle = math.rad((db and db.minimapAngle) or 220)
    local radius = (Minimap:GetWidth() / 2) + 6
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function UpdateMinimapButton()
    if not minimapBtn or not db then return end
    if db.showMinimap then minimapBtn:Show() else minimapBtn:Hide() end
    UpdateMinimapPosition()
end

local function BuildMinimapButton()
    if minimapBtn or not Minimap then return end
    minimapBtn = CreateFrame("Button", "JukebobberMinimapButton", Minimap)
    minimapBtn:SetSize(31, 31)
    minimapBtn:SetFrameStrata("MEDIUM")
    minimapBtn:SetFrameLevel(8)
    minimapBtn:RegisterForClicks("AnyUp")
    minimapBtn:RegisterForDrag("LeftButton")
    minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = minimapBtn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(25, 25)
    bg:SetPoint("CENTER")

    local icon = minimapBtn:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\Jukebobber\\icon")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")

    local border = minimapBtn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    minimapBtn:SetScript("OnClick", function(_, button)
        if IsShiftKeyDown() then
            db.statsEnabled = not db.statsEnabled
            if UpdateStatsFrame then UpdateStatsFrame(true) end
            Print("statistics:", db.statsEnabled and "enabled" or "disabled")
        elseif button == "RightButton" then
            SlashCmdList["JUKEBOBBER"]("")
        else
            db.showBar = not db.showBar
            UpdateBar()
        end
    end)

    minimapBtn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            db.minimapAngle = math.deg(math.atan2(cy - my, cx - mx))
            UpdateMinimapPosition()
        end)
    end)

    minimapBtn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    minimapBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Jukebobber")
        GameTooltip:AddLine("Left-Click: Toggle floating Pole & Lure bar", 1, 1, 1)
        GameTooltip:AddLine("Right-Click: Open settings", 1, 1, 1)
        GameTooltip:AddLine("Shift-Click: Toggle statistics", 1, 1, 1)
        GameTooltip:AddLine("Drag: Move icon", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    UpdateMinimapButton()
end

------------------------------------------------------------
-- Statistics window
------------------------------------------------------------
local lastLureCounts = {}
local lastEnchantExp = 0

local function SnapshotLureCounts()
    for _, id in ipairs(LURES) do
        lastLureCounts[id] = ItemCount(id)
    end
end

local function CheckLureUsage()
    local equipped = IsPoleEquipped()
    local hasEnchant, enchantExp = GetWeaponEnchantInfo()
    enchantExp = enchantExp or 0
    if equipped and hasEnchant and (enchantExp > lastEnchantExp + 5000 or lastEnchantExp == 0) then
        for _, id in ipairs(LURES) do
            local cur = ItemCount(id)
            local prev = lastLureCounts[id] or cur
            if cur < prev then
                RecordStatItem("lures", id, prev - cur)
            end
        end
    end
    lastEnchantExp = (equipped and hasEnchant) and enchantExp or 0
    SnapshotLureCounts()
end

local function HasAuctionator()
    return Auctionator and Auctionator.API and Auctionator.API.v1
        and (Auctionator.API.v1.GetAuctionPriceByItemID or Auctionator.API.v1.GetAuctionPriceByItemLink)
end

local function GetVendorPrice(itemID)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not fn then return nil end
    local sellPrice = select(11, fn(itemID))
    return sellPrice and sellPrice > 0 and sellPrice or nil
end

local function GetAuctionPrice(itemID, link)
    if not HasAuctionator() then return nil end
    local api = Auctionator.API.v1
    local ok, price
    if api.GetAuctionPriceByItemID then
        ok, price = pcall(api.GetAuctionPriceByItemID, "Jukebobber", itemID)
        if ok and price and price > 0 then return price end
    end
    if link and api.GetAuctionPriceByItemLink then
        ok, price = pcall(api.GetAuctionPriceByItemLink, "Jukebobber", link)
        if ok and price and price > 0 then return price end
    end
end

local function FormatMoney(copper, color)
    if not copper or copper <= 0 then
        return "|cff7777770|r|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t"
    end
    local cPrefix = color or ""
    local cSuffix = color and "|r" or ""
    copper = math.floor(copper)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local out = ""
    if g > 0 then out = out .. cPrefix .. g .. cSuffix .. "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:0:0|t " end
    if s > 0 or g > 0 then out = out .. cPrefix .. s .. cSuffix .. "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:0:0|t " end
    out = out .. cPrefix .. c .. cSuffix .. "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t"
    return out
end

local function FormatPriceLine(vendorUnit, ahUnit, count, hasAH)
    local labelColor = "|cff888888"
    local numColor = "|cffb0b0b0"
    local out = labelColor .. "Vendor|r " .. FormatMoney(vendorUnit and vendorUnit * count, numColor)
    if hasAH then
        out = out .. "  |cff555555|||r  " .. labelColor .. "AH|r " .. FormatMoney(ahUnit and ahUnit * count, numColor)
    end
    return out
end

local statsFrame
local statsManualHide = false

local function SaveStatsPosition()
    if not statsFrame or not db then return end
    local point, _, relPoint, x, y = statsFrame:GetPoint(1)
    if point then
        db.statsPos = { point = point, relPoint = relPoint, x = x, y = y }
    end
    local w, h = statsFrame:GetSize()
    if w and h then
        db.statsSize = { w = math.floor(w + 0.5), h = math.floor(h + 0.5) }
    end
end

local function CreateSectionDivider(parent, anchorTo, offsetY)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", anchorTo, "BOTTOMLEFT", 0, offsetY or -6)
    line:SetPoint("RIGHT", parent, "RIGHT", -10, 0)
    line:SetColorTexture(0.35, 0.35, 0.4, 0.7)
    return line
end

UpdateStatsFrame = function(forceShow)
    if not statsFrame or not db then return end
    if forceShow then statsManualHide = false end
    local shouldShow = db.statsEnabled and IsPoleEquipped() and not statsManualHide
    if shouldShow then
        statsFrame:Show()
    else
        statsFrame:Hide()
        return
    end

    EnsureSavedStats()
    local isSaved = (db.statsMode == "saved")
    local data = isSaved and db.savedStats or sessionStats

    statsFrame.modeBtn:SetText(isSaved and "Mode: Since Reset" or "Mode: Session")

    statsFrame.castsBody:SetText(string.format(
        "With Lure: |cffffffff%d|r\nWithout Lure: |cffffffff%d|r",
        data.castsWithLure or 0, data.castsWithoutLure or 0))

    statsFrame.outcomesBody:SetText(string.format(
        "Caught: |cff44ff44%d|r\nMissed Casts: |cffff6666%d|r\nPremature Reels: |cffffcc44%d|r\nFish Escaped: |cffff8844%d|r",
        data.caught or 0, data.missed or 0, data.premature or 0, data.escaped or 0))

    local hasAH = HasAuctionator()
    local lureVendorTotal, lureAHTotal, lureCountTotal = 0, 0, 0
    local lureLines = {}
    for itemID, entry in pairs(data.lures or {}) do
        lureCountTotal = lureCountTotal + entry.count
        local v = GetVendorPrice(itemID)
        local a = GetAuctionPrice(itemID, entry.link)
        if v then lureVendorTotal = lureVendorTotal + v * entry.count end
        if a then lureAHTotal = lureAHTotal + a * entry.count end
        local name = entry.link or entry.name or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID))
            or (GetItemInfo and GetItemInfo(itemID)) or ("Item " .. itemID)
        local priceStr = FormatPriceLine(v, a, entry.count, hasAH)
        lureLines[#lureLines + 1] = string.format("|cffffd100%dx|r |cffffffff%s|r\n   %s", entry.count, name, priceStr)
    end
    table.sort(lureLines)

    statsFrame.luresHeader:SetText(string.format("|cffffd100Lures Used (%d)|r  |cff999999Vendor|r %s%s",
        lureCountTotal,
        FormatMoney(lureVendorTotal, "|cffcccccc"),
        hasAH and ("  |cff555555|||r  |cff999999AH|r " .. FormatMoney(lureAHTotal, "|cffcccccc")) or ""))
    statsFrame.luresBody:SetText(#lureLines > 0 and table.concat(lureLines, "\n") or "|cff888888None used yet.|r")

    local fishVendorTotal, fishAHTotal, fishCountTotal = 0, 0, 0
    local sortedItems = {}
    for itemID, entry in pairs(data.items or {}) do
        sortedItems[#sortedItems + 1] = { id = itemID, entry = entry }
    end
    table.sort(sortedItems, function(a, b)
        if a.entry.count ~= b.entry.count then return a.entry.count > b.entry.count end
        return (a.entry.name or "") < (b.entry.name or "")
    end)

    local fishRowsHeight = 0
    for _, r in ipairs(statsFrame.fishRows) do r:Hide() end

    for idx, item in ipairs(sortedItems) do
        local entry = item.entry
        fishCountTotal = fishCountTotal + entry.count
        local v = GetVendorPrice(item.id)
        local a = GetAuctionPrice(item.id, entry.link)
        if v then fishVendorTotal = fishVendorTotal + v * entry.count end
        if a then fishAHTotal = fishAHTotal + a * entry.count end
        local label = entry.link or entry.name or ("Item " .. item.id)
        local priceStr = FormatPriceLine(v, a, entry.count, hasAH)

        local row = statsFrame.fishRows[idx]
        if not row then
            row = CreateFrame("Frame", nil, statsFrame.fishScrollChild)
            row:EnableMouse(true)
            row:SetHeight(24)

            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.08)

            local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            text:SetAllPoints()
            text:SetJustifyH("LEFT")
            text:SetJustifyV("TOP")
            row.text = text

            row:SetScript("OnEnter", function(self)
                if not self.itemLink and not self.itemID then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if self.itemLink then
                    GameTooltip:SetHyperlink(self.itemLink)
                elseif GameTooltip.SetItemByID then
                    GameTooltip:SetItemByID(self.itemID)
                end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)

            statsFrame.fishRows[idx] = row
        end

        row.itemID = item.id
        row.itemLink = entry.link
        row.text:SetText(string.format("|cffffd100%dx|r |cffffffff%s|r\n   %s", entry.count, label, priceStr))
        local rowH = math.max(22, row.text:GetStringHeight() + 4)
        row:SetHeight(rowH)
        row:ClearAllPoints()
        if idx == 1 then
            row:SetPoint("TOPLEFT", statsFrame.fishScrollChild, "TOPLEFT", 6, -2)
        else
            row:SetPoint("TOPLEFT", statsFrame.fishRows[idx - 1], "BOTTOMLEFT", 0, -2)
        end
        row:SetPoint("RIGHT", statsFrame.fishScrollChild, "RIGHT", -4, 0)
        row:Show()
        fishRowsHeight = fishRowsHeight + rowH + 2
    end

    statsFrame.fishHeader:SetText(string.format("|cffffd100Fish / Loot (%d)|r  |cff999999Vendor|r %s%s",
        fishCountTotal,
        FormatMoney(fishVendorTotal, "|cffcccccc"),
        hasAH and ("  |cff555555|||r  |cff999999AH|r " .. FormatMoney(fishAHTotal, "|cffcccccc")) or ""))
    if #sortedItems == 0 then
        statsFrame.fishEmpty:Show()
        fishRowsHeight = statsFrame.fishEmpty:GetStringHeight() + 6
    else
        statsFrame.fishEmpty:Hide()
    end

    statsFrame.fishScrollChild:SetHeight(math.max(1, fishRowsHeight + 4))
    if statsFrame.fishScroll.UpdateScrollChildRect then
        statsFrame.fishScroll:UpdateScrollChildRect()
    end
end

local function BuildStatsFrame()
    if statsFrame then return end
    statsFrame = CreateFrame("Frame", "JukebobberStatsFrame", UIParent)
    local initW = (db.statsSize and db.statsSize.w) or 330
    local initH = (db.statsSize and db.statsSize.h) or 460
    statsFrame:SetSize(initW, initH)
    statsFrame:SetMovable(true)
    statsFrame:SetResizable(true)
    if statsFrame.SetResizeBounds then
        statsFrame:SetResizeBounds(260, 260, 650, 900)
    elseif statsFrame.SetMinResize then
        statsFrame:SetMinResize(260, 260)
        statsFrame:SetMaxResize(650, 900)
    end
    statsFrame:EnableMouse(true)
    statsFrame:SetClampedToScreen(true)
    statsFrame:RegisterForDrag("LeftButton")
    statsFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    statsFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveStatsPosition()
    end)

    if db.statsPos and db.statsPos.point then
        statsFrame:SetPoint(db.statsPos.point, UIParent, db.statsPos.relPoint or db.statsPos.point, db.statsPos.x or 0, db.statsPos.y or 0)
    else
        statsFrame:SetPoint("CENTER", UIParent, "CENTER", 260, 0)
    end

    local bg = statsFrame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.07, 0.9)

    local title = statsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -10)
    title:SetText("Jukebobber Stats")

    local closeBtn = CreateFrame("Button", nil, statsFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -2, -2)
    closeBtn:SetScript("OnClick", function()
        statsManualHide = true
        UpdateStatsFrame()
    end)

    local modeBtn = CreateFrame("Button", nil, statsFrame, "UIPanelButtonTemplate")
    modeBtn:SetSize(125, 20)
    modeBtn:SetPoint("TOPLEFT", 10, -28)
    modeBtn:SetScript("OnClick", function()
        db.statsMode = (db.statsMode == "saved") and "session" or "saved"
        UpdateStatsFrame()
    end)
    statsFrame.modeBtn = modeBtn

    local resetBtn = CreateFrame("Button", nil, statsFrame, "UIPanelButtonTemplate")
    resetBtn:SetSize(65, 20)
    resetBtn:SetPoint("LEFT", modeBtn, "RIGHT", 6, 0)
    resetBtn:SetText("Reset")
    resetBtn:SetScript("OnClick", function()
        if db.statsMode == "saved" then
            db.savedStats = NewStatsTable()
        else
            sessionStats = NewStatsTable()
        end
        UpdateStatsFrame()
    end)

    local castsHeader = statsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    castsHeader:SetPoint("TOPLEFT", 10, -58)
    castsHeader:SetText("|cffffd100Casts|r")

    local castsBody = statsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    castsBody:SetPoint("TOPLEFT", castsHeader, "BOTTOMLEFT", 6, -3)
    castsBody:SetPoint("RIGHT", -10, 0)
    castsBody:SetJustifyH("LEFT")
    statsFrame.castsBody = castsBody

    local div1 = CreateSectionDivider(statsFrame, castsBody, -7)

    local outcomesHeader = statsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    outcomesHeader:SetPoint("TOPLEFT", div1, "BOTTOMLEFT", 0, -7)
    outcomesHeader:SetText("|cffffd100Outcomes|r")

    local outcomesBody = statsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    outcomesBody:SetPoint("TOPLEFT", outcomesHeader, "BOTTOMLEFT", 6, -3)
    outcomesBody:SetPoint("RIGHT", -10, 0)
    outcomesBody:SetJustifyH("LEFT")
    statsFrame.outcomesBody = outcomesBody

    local div2 = CreateSectionDivider(statsFrame, outcomesBody, -7)

    local luresHeader = statsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    luresHeader:SetPoint("TOPLEFT", div2, "BOTTOMLEFT", 0, -7)
    luresHeader:SetPoint("RIGHT", -10, 0)
    luresHeader:SetJustifyH("LEFT")
    statsFrame.luresHeader = luresHeader

    local luresBody = statsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    luresBody:SetPoint("TOPLEFT", luresHeader, "BOTTOMLEFT", 6, -3)
    luresBody:SetPoint("RIGHT", -10, 0)
    luresBody:SetJustifyH("LEFT")
    statsFrame.luresBody = luresBody

    local div3 = CreateSectionDivider(statsFrame, luresBody, -7)

    local fishHeader = statsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fishHeader:SetPoint("TOPLEFT", div3, "BOTTOMLEFT", 0, -7)
    fishHeader:SetPoint("RIGHT", -10, 0)
    fishHeader:SetJustifyH("LEFT")
    statsFrame.fishHeader = fishHeader

    local fishScroll = CreateFrame("ScrollFrame", "JukebobberStatsFishScrollFrame", statsFrame, "UIPanelScrollFrameTemplate")
    fishScroll:SetPoint("TOPLEFT", fishHeader, "BOTTOMLEFT", 0, -4)
    fishScroll:SetPoint("BOTTOMRIGHT", statsFrame, "BOTTOMRIGHT", -28, 18)

    local fishScrollChild = CreateFrame("Frame", nil, fishScroll)
    fishScrollChild:SetSize(math.max(100, initW - 38), 1)
    fishScroll:SetScrollChild(fishScrollChild)
    statsFrame.fishScroll = fishScroll
    statsFrame.fishScrollChild = fishScrollChild

    fishScroll:SetScript("OnSizeChanged", function(self, width)
        fishScrollChild:SetWidth(math.max(100, width))
        for _, r in ipairs(statsFrame.fishRows) do
            if r:IsShown() and r.text then
                local rowH = math.max(22, r.text:GetStringHeight() + 4)
                r:SetHeight(rowH)
            end
        end
        if self.UpdateScrollChildRect then
            self:UpdateScrollChildRect()
        end
    end)

    local fishEmpty = fishScrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fishEmpty:SetPoint("TOPLEFT", fishScrollChild, "TOPLEFT", 6, -3)
    fishEmpty:SetPoint("RIGHT", fishScrollChild, "RIGHT", -4, 0)
    fishEmpty:SetJustifyH("LEFT")
    fishEmpty:SetText("|cff888888No fish caught yet.|r")
    statsFrame.fishEmpty = fishEmpty
    statsFrame.fishRows = {}

    local resizeBtn = CreateFrame("Button", nil, statsFrame)
    resizeBtn:SetSize(16, 16)
    resizeBtn:SetPoint("BOTTOMRIGHT", -2, 2)
    resizeBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeBtn:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeBtn:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            statsFrame:StartSizing("BOTTOMRIGHT")
        end
    end)
    resizeBtn:SetScript("OnMouseUp", function()
        statsFrame:StopMovingOrSizing()
        SaveStatsPosition()
    end)

    UpdateStatsFrame()
end

------------------------------------------------------------
-- Events
------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")

f:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if (...) ~= ADDON_NAME then return end
        JukebobberDB = JukebobberDB or {}
        db = JukebobberDB
        for k, v in pairs(DEFAULTS) do
            if db[k] == nil then db[k] = v end
        end
        if type(db.userSounds) ~= "table" then db.userSounds = {} end
        self:UnregisterEvent("ADDON_LOADED")
        self:RegisterEvent("PLAYER_LOGIN")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("PLAYER_LOGOUT")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        self:RegisterEvent("BAG_UPDATE_DELAYED")
        self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
        self:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
        pcall(self.RegisterEvent, self, "LOOT_READY")
        self:RegisterEvent("LOOT_OPENED")
        self:RegisterEvent("UI_ERROR_MESSAGE")
        self:RegisterEvent("UI_INFO_MESSAGE")
        self:RegisterEvent("CHAT_MSG_SYSTEM")
        self:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
        self:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
        self:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
        self:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
        self:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")

    elseif event == "PLAYER_LOGIN" then
        Restore() -- undo a duck left over from a crash/disconnect
        EnsureSavedStats()
        BuildFloatingBar()
        BuildMinimapButton()
        BuildStatsFrame()
        SnapshotLureCounts()
        UpdateCastKeyBinding()

    elseif event == "PLAYER_ENTERING_WORLD" then
        lureGlowSuppressed = false
        statsManualHide = false
        local equipped = IsPoleEquipped()
        local hasEnchant, enchantExp = GetWeaponEnchantInfo()
        wasLureActive = (equipped and hasEnchant) and true or false
        lastEnchantExp = (equipped and hasEnchant and enchantExp) or 0
        SnapshotLureCounts()
        UpdateBar()
        UpdateStatsFrame()

    elseif event == "PLAYER_LOGOUT" then
        Restore()
        RestoreMasterVolume()
        ClearOverrideBindings(keyOwner)

    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingBarUpdate then UpdateBar() end
        if pendingBindingUpdate then UpdateCastKeyBinding() end

    elseif event == "BAG_UPDATE_DELAYED" then
        CheckLureUsage()
        UpdateBar()
        UpdateStatsFrame()

    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "UNIT_INVENTORY_CHANGED" then
        UpdateBar()
        UpdateStatsFrame()

    elseif event == "UNIT_SPELLCAST_SENT" then
        local _, _, _, spellID = ...
        if IsFishing(spellID) then
            state.casting, state.channeling, state.outcome, state.lootRecorded = true, false, nil, false
            state.sentTime = GetTime()
            if db.debug then Print("cast sent", spellID) end
        end

    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
        local _, _, spellID = ...
        if IsFishing(spellID) then
            state.casting, state.channeling, state.outcome, state.lootRecorded = false, true, nil, false
            if IsPoleEquipped() and GetWeaponEnchantInfo() then
                RecordStat("castsWithLure", 1)
            else
                RecordStat("castsWithoutLure", 1)
            end
            PlayEvent("landed")
            Duck()
            UpdateCastKeyBinding()
            if db.debug then Print("bobber landed") end
        end

    elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
        local _, _, spellID = ...
        if state.casting and not state.channeling and IsFishing(spellID) then
            state.casting = false
            PlayBadCast()
            if db.debug then Print("cast failed to land") end
        end

    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        local _, _, spellID = ...
        if state.channeling and IsFishing(spellID) then
            state.channeling = false
            state.stopTime = GetTime()
            Restore()
            UpdateCastKeyBinding()
            if db.debug then Print("line reeled in / ended") end
        end

    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        local fishingLoot = IsFishingLoot and IsFishingLoot()
        local recent = state.channeling or (GetTime() - state.stopTime) < 1.5
        if db.debug then Print(event, "IsFishingLoot:", tostring(fishingLoot), "recent:", tostring(recent)) end
        if fishingLoot or recent then
            if not state.lootRecorded and GetNumLootItems then
                state.lootRecorded = true
                for i = 1, GetNumLootItems() do
                    local _, lootName, lootQuantity = GetLootSlotInfo(i)
                    local link = GetLootSlotLink(i)
                    if link and lootQuantity and lootQuantity > 0 then
                        local itemID = ItemInfoInstant(link)
                        if itemID then
                            RecordStatItem("items", itemID, lootQuantity, lootName, link)
                        end
                    end
                end
            end
            Finish("looted")
        end

    elseif event == "UI_ERROR_MESSAGE" or event == "UI_INFO_MESSAGE" or event == "CHAT_MSG_SYSTEM" then
        local arg1, arg2 = ...
        local msg = (event == "CHAT_MSG_SYSTEM") and arg1
            or (type(arg2) == "string" and arg2 or (type(arg1) == "string" and arg1 or nil))
        if db.debug then Print(event .. ":", tostring(msg)) end
        if not state.channeling and Matches(msg, _G.SPELL_FAILED_NOT_FISHABLE) then
            state.casting = false
            PlayBadCast()
            return
        end
        local recent = state.channeling or (GetTime() - state.stopTime) < 2
        if not recent or state.outcome then return end
        if Matches(msg, _G.ERR_FISH_ESCAPED, "Your fish got away!", "Your fish got away.") then
            Finish("escaped")
        elseif Matches(msg, _G.ERR_FISH_NOT_HOOKED, "No fish are hooked.", "No fish are hooked!") then
            Finish("nofish")
        end
    end
end)

------------------------------------------------------------
-- Settings panel
------------------------------------------------------------
local category

local function OpenFeedbackDialog()
    if not StaticPopupDialogs["JUKEBOBBER_FEEDBACK_URL"] then
        StaticPopupDialogs["JUKEBOBBER_FEEDBACK_URL"] = {
            text = "Jukebobber Feature Requests & Bug Reports\nPress Ctrl+C to copy the link:",
            button1 = CLOSE,
            hasEditBox = true,
            editBoxWidth = 320,
            OnShow = function(self)
                local eb = self.editBox or self.EditBox
                if eb then
                    eb:SetText(FEEDBACK_URL)
                    eb:HighlightText()
                    eb:SetFocus()
                end
            end,
            EditBoxOnEscapePressed = function(self)
                self:GetParent():Hide()
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }
    end
    if StaticPopup_Show then
        StaticPopup_Show("JUKEBOBBER_FEEDBACK_URL")
    else
        Print("Feedback link:", FEEDBACK_URL)
    end
end

local function AddUserSound(name, path)
    if not db then return false end
    name = strtrim(name or "")
    local normalized = NormalizeUserSoundPath(path)
    if name == "" or not normalized then
        Print("usage: /juke addsound <name> <file_or_path>")
        return false
    end
    if CUSTOM_SOUNDS[name] or IsSeparator(name) or name == "None" then
        Print("cannot overwrite built-in sound name:", name)
        return false
    end
    db.userSounds[name] = normalized
    Print("saved custom sound:", name, "->", normalized)
    return true
end

local function RemoveUserSound(name)
    if not db or not db.userSounds then return false end
    name = strtrim(name or "")
    if name == "" or not db.userSounds[name] then
        Print("custom sound not found in saved config:", name)
        return false
    end
    db.userSounds[name] = nil
    Print("removed custom sound:", name)
    return true
end

local addSoundFrame
local function OpenAddCustomSoundDialog()
    if not addSoundFrame then
        addSoundFrame = CreateFrame("Frame", "JukebobberAddSoundFrame", UIParent)
        addSoundFrame:SetSize(380, 185)
        addSoundFrame:SetPoint("CENTER")
        addSoundFrame:SetFrameStrata("DIALOG")
        addSoundFrame:EnableMouse(true)
        addSoundFrame:SetMovable(true)
        addSoundFrame:RegisterForDrag("LeftButton")
        addSoundFrame:SetScript("OnDragStart", addSoundFrame.StartMoving)
        addSoundFrame:SetScript("OnDragStop", addSoundFrame.StopMovingOrSizing)

        local bg = addSoundFrame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.08, 0.08, 0.1, 0.96)

        local border = addSoundFrame:CreateTexture(nil, "BORDER")
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
        border:SetColorTexture(0.35, 0.35, 0.4, 0.8)
        border:SetDrawLayer("BACKGROUND", -1)

        local title = addSoundFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOP", 0, -12)
        title:SetText("Add Custom Sound")

        local hint = addSoundFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOP", title, "BOTTOM", 0, -6)
        hint:SetWidth(350)
        hint:SetText("Saved to JukebobberDB (persists across addon updates).\nBare filenames load from Interface\\AddOns\\Jukebobber_UserSounds\\")

        local nameLabel = addSoundFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nameLabel:SetPoint("TOPLEFT", 18, -66)
        nameLabel:SetText("Sound name:")

        local nameBox = CreateFrame("EditBox", nil, addSoundFrame, "InputBoxTemplate")
        nameBox:SetSize(230, 22)
        nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 12, 0)
        nameBox:SetAutoFocus(false)
        addSoundFrame.nameBox = nameBox

        local pathLabel = addSoundFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        pathLabel:SetPoint("TOPLEFT", 18, -98)
        pathLabel:SetText("File or path:")

        local pathBox = CreateFrame("EditBox", nil, addSoundFrame, "InputBoxTemplate")
        pathBox:SetSize(230, 22)
        pathBox:SetPoint("LEFT", pathLabel, "RIGHT", 15, 0)
        pathBox:SetAutoFocus(false)
        addSoundFrame.pathBox = pathBox

        local saveBtn = CreateFrame("Button", nil, addSoundFrame, "UIPanelButtonTemplate")
        saveBtn:SetSize(90, 24)
        saveBtn:SetPoint("BOTTOMRIGHT", addSoundFrame, "BOTTOM", -8, 14)
        saveBtn:SetText("Save")
        saveBtn:SetScript("OnClick", function()
            if AddUserSound(nameBox:GetText(), pathBox:GetText()) then
                Play(strtrim(nameBox:GetText()), 1.0)
                addSoundFrame:Hide()
            end
        end)

        local cancelBtn = CreateFrame("Button", nil, addSoundFrame, "UIPanelButtonTemplate")
        cancelBtn:SetSize(90, 24)
        cancelBtn:SetPoint("BOTTOMLEFT", addSoundFrame, "BOTTOM", 8, 14)
        cancelBtn:SetText("Cancel")
        cancelBtn:SetScript("OnClick", function()
            addSoundFrame:Hide()
        end)

        nameBox:SetScript("OnTabPressed", function() pathBox:SetFocus() end)
        pathBox:SetScript("OnTabPressed", function() nameBox:SetFocus() end)
        nameBox:SetScript("OnEscapePressed", function() addSoundFrame:Hide() end)
        pathBox:SetScript("OnEscapePressed", function() addSoundFrame:Hide() end)
        pathBox:SetScript("OnEnterPressed", function() saveBtn:Click() end)
    end
    addSoundFrame.nameBox:SetText("")
    addSoundFrame.pathBox:SetText("")
    addSoundFrame:Show()
    addSoundFrame.nameBox:SetFocus()
end

local function BuildSettings()
    category = Settings.RegisterVerticalLayoutCategory("Jukebobber")

    local function SoundOptions()
        local container = Settings.CreateControlTextContainer()
        for _, key in ipairs(GetSoundList()) do container:Add(key, Label(key)) end
        return container:GetData()
    end

    for _, ev in ipairs(EVENTS) do
        local setting = Settings.RegisterAddOnSetting(category, "Jukebobber_" .. ev.key, ev.key, db,
            Settings.VarType.String, ev.label, ev.default)
        Settings.CreateDropdown(category, setting, SoundOptions, "Sound played for: " .. ev.label)
        setting:SetValueChangedCallback(function(_, value)
            if IsSeparator(value) then
                setting:SetValue(ev.default)
                return
            end
            Play(value, db[ev.key .. "_vol"])
        end)

        local volSetting = Settings.RegisterAddOnSetting(category, "Jukebobber_" .. ev.key .. "_vol", ev.key .. "_vol", db,
            Settings.VarType.Number, "  " .. ev.label .. " volume", 1.0)
        if Settings.CreateSlider and Settings.CreateSliderOptions then
            pcall(function()
                local options = Settings.CreateSliderOptions(0.0, 1.0, 0.05)
                if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label and MinimalSliderWithSteppersMixin.Label.Right then
                    options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
                        return string.format("%.0f%%", value * 100)
                    end)
                end
                Settings.CreateSlider(category, volSetting, options, "Volume for: " .. ev.label)
            end)
        end
        volSetting:SetValueChangedCallback(function(_, value)
            Play(db[ev.key], value)
        end)
    end

    local duck = Settings.RegisterAddOnSetting(category, "Jukebobber_duck", "duck", db,
        Settings.VarType.Boolean, "Mute other channels while line is out", DEFAULTS.duck)
    Settings.CreateCheckbox(category, duck,
        "While your bobber is in the water, mute every volume channel except the one below. Original volumes are restored when the line ends.")
    duck:SetValueChangedCallback(function(_, value)
        if not value then Restore() end
    end)

    local keep = Settings.RegisterAddOnSetting(category, "Jukebobber_keep", "keepChannel", db,
        Settings.VarType.String, "Channel to keep audible", DEFAULTS.keepChannel)
    Settings.CreateDropdown(category, keep, function()
        local container = Settings.CreateControlTextContainer()
        for _, ch in ipairs(CHANNEL_ORDER) do container:Add(ch, ch) end
        return container:GetData()
    end, "The channel the bobber splash plays on (SFX by default).")

    local showBar = Settings.RegisterAddOnSetting(category, "Jukebobber_showBar", "showBar", db,
        Settings.VarType.Boolean, "Show floating fishing bar", DEFAULTS.showBar)
    Settings.CreateCheckbox(category, showBar,
        "Show the floating Pole & Lure buttons on screen. Shift-drag to move.")
    showBar:SetValueChangedCallback(function() UpdateBar() end)

    local barScale = Settings.RegisterAddOnSetting(category, "Jukebobber_barScale", "barScale", db,
        Settings.VarType.Number, "Floating bar scale", DEFAULTS.barScale)
    if Settings.CreateSlider and Settings.CreateSliderOptions then
        pcall(function()
            local options = Settings.CreateSliderOptions(0.5, 2.0, 0.05)
            if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label and MinimalSliderWithSteppersMixin.Label.Right then
                options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
                    return string.format("%.0f%%", value * 100)
                end)
            end
            Settings.CreateSlider(category, barScale, options, "Scale of the floating Pole & Lure buttons (50% - 200%).")
        end)
    end
    barScale:SetValueChangedCallback(function() UpdateBar() end)

    local showMinimap = Settings.RegisterAddOnSetting(category, "Jukebobber_showMinimap", "showMinimap", db,
        Settings.VarType.Boolean, "Show minimap icon", DEFAULTS.showMinimap)
    Settings.CreateCheckbox(category, showMinimap,
        "Show the Jukebobber minimap button (Left-Click toggles floating bar, Right-Click opens settings, Shift-Click toggles stats).")
    showMinimap:SetValueChangedCallback(function() UpdateMinimapButton() end)

    local statsEnabled = Settings.RegisterAddOnSetting(category, "Jukebobber_statsEnabled", "statsEnabled", db,
        Settings.VarType.Boolean, "Enable statistics window", DEFAULTS.statsEnabled)
    Settings.CreateCheckbox(category, statsEnabled,
        "Show the fishing statistics window automatically when a fishing pole is equipped (also toggleable via Shift-Click on the minimap icon or /juke stats).")
    statsEnabled:SetValueChangedCallback(function()
        if UpdateStatsFrame then UpdateStatsFrame(true) end
    end)

    local pole = Settings.RegisterAddOnSetting(category, "Jukebobber_pole", "pole", db,
        Settings.VarType.String, "Fishing pole", DEFAULTS.pole)
    Settings.CreateDropdown(category, pole, function()
        local container = Settings.CreateControlTextContainer()
        container:Add("Auto", "Auto (first pole in bags)")
        for _, p in ipairs(ScanPolesInBags()) do
            container:Add(p.key, p.name)
        end
        if db.pole ~= "Auto" and db.pole ~= "" then
            local found = false
            for _, p in ipairs(ScanPolesInBags()) do
                if p.key == db.pole then found = true; break end
            end
            if not found then
                container:Add(db.pole, "Custom (" .. db.pole .. ")")
            end
        end
        return container:GetData()
    end, "Which fishing pole to equip when clicking the floating pole button (or use /juke pole <name>).")
    pole:SetValueChangedCallback(function() UpdateBar() end)

    if CreateSettingsButtonInitializer and SettingsPanel and SettingsPanel.GetLayout then
        pcall(function()
            local layout = SettingsPanel:GetLayout(category)
            if layout then
                local btnInit = CreateSettingsButtonInitializer(
                    "Cast / Reel keybind",
                    "Bind Key",
                    function() OpenKeybindCapture() end,
                    "Bind a single key to cast Fishing, and automatically switch to Interact With Target (reel) while your bobber is out. Enable Interact Key / Soft Target Interact in WoW Controls for hands-free reeling. (Or use /juke key <KEY>)",
                    true
                )
                layout:AddInitializer(btnInit)

                local customSoundInit = CreateSettingsButtonInitializer(
                    "Custom sounds",
                    "Add Sound",
                    function() OpenAddCustomSoundDialog() end,
                    "Register a custom .ogg or .mp3 sound in your SavedVariables config (persists across addon updates). Or use /juke addsound <name> <file_or_path>.",
                    true
                )
                layout:AddInitializer(customSoundInit)

                local feedbackInit = CreateSettingsButtonInitializer(
                    "Feature requests & bug reports",
                    "Copy Link",
                    function() OpenFeedbackDialog() end,
                    "Opens a copy-able link to the Jukebobber feedback / bug report form (" .. FEEDBACK_URL .. ").",
                    true
                )
                layout:AddInitializer(feedbackInit)
            end
        end)
    end

    Settings.RegisterAddOnCategory(category)
end

------------------------------------------------------------
-- Slash commands
------------------------------------------------------------
SLASH_JUKEBOBBER1 = "/juke"
SLASH_JUKEBOBBER2 = "/jukebobber"
SlashCmdList["JUKEBOBBER"] = function(input)
    local cmd, arg = strsplit(" ", strtrim(input or ""), 2)
    cmd = cmd and cmd:lower() or ""

    if cmd == "test" then
        local found
        for _, ev in ipairs(EVENTS) do
            if ev.key == arg then found = true; PlayEvent(ev.key) end
        end
        if not found then Print("usage: /juke test landed|badcast|looted|escaped|nofish|lureexpired") end
    elseif cmd == "duck" then
        db.duck = (arg == "on")
        if not db.duck then Restore() end
        Print("mute other channels:", db.duck and "on" or "off")
    elseif cmd == "bar" or cmd == "show" or cmd == "hide" or cmd == "toggle" then
        if cmd == "show" then
            db.showBar = true
        elseif cmd == "hide" then
            db.showBar = false
        else
            db.showBar = not db.showBar
        end
        UpdateBar()
        Print("floating bar:", db.showBar and "shown" or "hidden")
    elseif cmd == "scale" then
        local s = tonumber(arg)
        if s and s >= 0.5 and s <= 2.0 then
            db.barScale = s
            UpdateBar()
            Print(string.format("floating bar scale: %.0f%%", s * 100))
        else
            Print("usage: /juke scale <0.5 - 2.0>")
        end
    elseif cmd == "pole" then
        if not arg or arg == "" then
            Print("current pole:", db.pole, "— usage: /juke pole auto|<item name or ID>")
        elseif arg:lower() == "auto" then
            db.pole = "Auto"
            UpdateBar()
            Print("fishing pole set to Auto")
        else
            db.pole = strtrim(arg)
            UpdateBar()
            Print("fishing pole set to:", db.pole)
        end
    elseif cmd == "key" then
        if not arg or arg == "" then
            OpenKeybindCapture()
        elseif arg:lower() == "clear" or arg:lower() == "none" then
            db.castKey = ""
            UpdateCastKeyBinding()
            Print("Cast/Reel key cleared")
        else
            db.castKey = strtrim(arg):upper()
            UpdateCastKeyBinding()
            Print("Cast/Reel key bound to:", db.castKey)
        end
    elseif cmd == "stats" then
        db.statsEnabled = not db.statsEnabled
        if UpdateStatsFrame then UpdateStatsFrame(true) end
        Print("statistics:", db.statsEnabled and "enabled" or "disabled")
    elseif cmd == "setup" then
        if arg and arg:lower() == "reset" then
            db.setupShown = false
        end
        if category then
            Settings.OpenToCategory(category:GetID())
        else
            Print("settings panel unavailable")
        end
    elseif cmd == "addsound" then
        local s = strtrim(arg or "")
        local name, path = s:match('^"([^"]+)"%s+(.+)$')
        if not name then
            name, path = s:match("^'([^']+)'%s+(.+)$")
        end
        if not name then
            name, path = strsplit(" ", s, 2)
        end
        AddUserSound(name, path)
    elseif cmd == "delsound" then
        RemoveUserSound(arg)
    elseif cmd == "sounds" then
        local count = 0
        if db and db.userSounds then
            for name, path in pairs(db.userSounds) do
                count = count + 1
                Print("saved:", name, "->", path)
            end
        end
        if JukebobberUserSounds then
            for name, path in pairs(JukebobberUserSounds) do
                if not (db and db.userSounds and db.userSounds[name]) then
                    count = count + 1
                    Print("addon:", name, "->", path)
                end
            end
        end
        if count == 0 then
            Print("no custom user sounds registered. Use /juke addsound <name> <file_or_path>")
        end
    elseif cmd == "feedback" or cmd == "bug" then
        OpenFeedbackDialog()
    elseif cmd == "debug" then
        db.debug = not db.debug
        Print("debug", db.debug and "on" or "off")
    elseif cmd == "restore" then
        Restore()
        Print("volumes restored")
    else
        if category then
            Settings.OpenToCategory(category:GetID())
        else
            Print("commands: /juke test <event>, /juke duck on|off, /juke bar, /juke pole <name|auto>, /juke key <KEY|clear>, /juke addsound <name> <file>, /juke delsound <name>, /juke sounds, /juke debug, /juke restore")
        end
    end
end

local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent", function()
    local ok, err = pcall(BuildSettings)
    if not ok then
        Print("settings panel failed to build, use /juke commands instead:", err)
        return
    end
    if db and not db.setupShown and category then
        db.setupShown = true
        C_Timer.After(0.5, function()
            if category then
                pcall(Settings.OpenToCategory, category:GetID())
            end
        end)
    end
end)

function Jukebobber_OnAddonCompartmentClick(_, buttonName)
    if IsShiftKeyDown() then
        db.statsEnabled = not db.statsEnabled
        if UpdateStatsFrame then UpdateStatsFrame(true) end
        Print("statistics:", db.statsEnabled and "enabled" or "disabled")
    elseif buttonName == "RightButton" then
        SlashCmdList["JUKEBOBBER"]("")
    else
        db.showBar = not db.showBar
        UpdateBar()
    end
end

function Jukebobber_OnAddonCompartmentEnter(_, menuButtonFrame)
    GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_LEFT")
    GameTooltip:SetText("Jukebobber")
    GameTooltip:AddLine("Left-Click: Toggle floating Pole & Lure bar", 1, 1, 1)
    GameTooltip:AddLine("Right-Click: Open settings", 1, 1, 1)
    GameTooltip:AddLine("Shift-Click: Toggle statistics", 1, 1, 1)
    GameTooltip:Show()
end

function Jukebobber_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
