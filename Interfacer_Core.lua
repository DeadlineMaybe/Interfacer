Global("Interfacer_S", {
    cfg = {}, order = {}, rowsByName = {}, rowTargetY = {}, stockSizes = {},
    evCfg = {}, evOrder = {}, evRowsByName = {}, evRowTargetY = {}, evStockSizes = {},
    genCfg = {
        autoHidePanels = true,
        hideQuestPanel = true,
        hideEmotesPanel = true,
        hideRaidPanel = true,
        actionBarLocked = false,
        classPanelMode = "classic",
        spellPanelMode = "classic",
        hideSoulExpPanel = false,
        hideCharExpPanel = false,
        showFpsPing = true,

        showSparkName = true,
        minimapMarkerMode = "class",

        minimapPlacedOnce = false,

        bankView = "classic",
        hideEnemyFx = false,
        enemyFxPrevIndex = -1,

        dmgDisplayOn = false,
        dmgOutDamage = "on",
        dmgOutHealing = "on",
        dmgInDamage = "on",
        dmgInHealing = "on",
        dmgExperience = "on"
    },
    panelHoverState = { left = false, right = false, quest = false, emotes = false, raid = false },
    currentLeftWidgets = {}, currentRightWidgets = {},
    hoverSensorsReady = false,
    isFrameHandlerRegistered = false,
    emeraldSepBack = nil, emeraldSepCore = nil,
    myFpsTextWidget = nil,

    isMenuBuilt = false,
    isGenGroupExpanded = true,
    isPnlGroupExpanded = true,
    isGroupExpanded = true,
    isEvGroupExpanded = true,
    myWindow = nil,
    mainContainer = nil,
    listCanvas = nil,
    genHeaderRow = nil, genHeaderLbl = nil,
    autoHideRow = nil, autoHideChk = nil, autoHideLbl = nil,
    hideQuestRow = nil, hideQuestChk = nil, hideQuestLbl = nil,
    hideEmotesRow = nil, hideEmotesChk = nil, hideEmotesLbl = nil,
    hideRaidRow = nil, hideRaidChk = nil, hideRaidLbl = nil,
    pnlHeaderRow = nil, pnlHeaderLbl = nil,
    classModeRow = nil, classModeVal = nil, classModePrev = nil, classModeNext = nil,
    spellModeRow = nil, spellModeVal = nil, spellModePrev = nil, spellModeNext = nil,
    hideSoulExpRow = nil, hideSoulExpChk = nil, hideSoulExpLbl = nil,
    hideCharExpRow = nil, hideCharExpChk = nil, hideCharExpLbl = nil,
    showFpsRow = nil, showFpsChk = nil, showFpsLbl = nil,
    showSparkNameRow = nil, showSparkNameChk = nil, showSparkNameLbl = nil,
    markerModeRow = nil, markerModeVal = nil, markerModePrev = nil, markerModeNext = nil,
    bankViewRow = nil, bankViewVal = nil,
    dmgDisplayRow = nil, dmgDisplayChk = nil, dmgDisplayLbl = nil,
    dmgOutDamageRow = nil, dmgOutDamageVal = nil,
    dmgOutHealingRow = nil, dmgOutHealingVal = nil,
    dmgInDamageRow = nil, dmgInDamageVal = nil,
    dmgInHealingRow = nil, dmgInHealingVal = nil,
    dmgExperienceRow = nil, dmgExperienceVal = nil,
    dmgSwitchRows = nil,
    hideEnemyFxRow = nil, hideEnemyFxChk = nil, hideEnemyFxLbl = nil,
    groupHeaderRow = nil, groupHeaderLbl = nil, leftSubHeaderRow = nil,
    evGroupHeaderRow = nil, evGroupHeaderLbl = nil,
    gearBtnHook = nil,
    cachedGearWidget = nil,
    gearPassThroughUntilTick = 0,
    systemWidgetsCleaned = false,
    wasDraggingRow = false,
    draggedName = nil,
    draggedKind = nil,
    lastTargetSlot = nil,

    ROW_HEIGHT = 32, HEADER_HEIGHT = 34, SUBHEADER_HEIGHT = 30,
    TOP_PAD = 6, CHILD_INDENT = 12, EDGE_MARGIN = 6,
    TRIGGER_PAD = 15,
    RIGHT_HEADER_KEY = "__RIGHT_HEADER__",
    lastLeftEndX = 6, lastFullLeftX = 300, lastRightWidthX = 250,

    SIDE_SENSOR_PRIORITY = -1,
    SIDE_STRIP_GRACE_MS = 250,
    SIDE_TRANSITION_MS = 150,
    leftTrigSensorBtn = nil, rightTrigSensorBtn = nil,
    leftTrigHovered = false, rightTrigHovered = false,
    questTargetWidgets = {}, emotesTargetWidgets = {},
    questTrigSensorBtn = nil, emotesTrigSensorBtn = nil,
    questTrigHovered = false, emotesTrigHovered = false,

    RAID_MAGNET_ZONE_PX = 40,
    RAID_MAGNET_VZONE_PX = 24,
    RAID_MAGNET_GAP_PX = 4,
    RAID_MAGNET_TWEEN_MS = 150,
    RAID_MAGNET_IDLE_MS = 130,
    RAID_MAGNET_STEP_MS = 100,
    RAID_MAGNET_MIN_X = 0,

    cachedLiveWStrings = {},
    frameCount = 0,
    lastFpsCalcMs = 0,
    currentFps = 0,
    lastMeasuredPingMs = 0,
    lastPingSentMs = 0,
    lastTickAbsMs = 0,

    dmg = nil, dmgDesc = nil, dmgRootDesc = nil, dmgScreen = nil, dmgPosUp = nil,
    dmgAlgo = nil, dmgAlgoFast = nil, dmgProjectionReady = false,
    dmgHooksReady = false,
    tickCounter = 0,
    isAddonStarted = false,

})
local S = Interfacer_S

S.defaultButtons = {
    "AvatarSaleTutorial", "BulletinBoard", "Calendar", "FastLevelup", "Guild", "ItemMall", "LFG",
    "LoginLottery", "Order", "Settings", "SinkLottery", "Social", "Tutorial",
    "Bag", "Checkroom", "Equipment", "Map", "Medals", "Questlog", "Roll", "Runes", "SoulTalents", "Spellbook", "Stable", "Talents"
}
S.defaultOrder = {
    "AvatarSaleTutorial", "BulletinBoard", "Calendar", "FastLevelup", "Guild", "ItemMall", "LFG",
    "LoginLottery", "Order", "Settings", "SinkLottery", "Social", "Tutorial", S.RIGHT_HEADER_KEY,
    "Bag", "Checkroom", "Equipment", "Map", "Medals", "Questlog", "Roll", "Runes", "SoulTalents", "Spellbook", "Stable", "Talents"
}
S.defaultEvOrder = { "Event01", "Event02", "Event03", "Event04", "Event05", "WishLamp" }

for _, n in ipairs(S.defaultButtons) do S.cfg[n] = true end
for i, n in ipairs(S.defaultOrder) do S.order[i] = n end
for i, n in ipairs(S.defaultEvOrder) do S.evCfg[n] = true S.evOrder[i] = n end

S.ButtonNamesRU = {
    AvatarSaleTutorial = "Подсказки о Сарнауте",
    Bag = "Сумка",
    BulletinBoard = "Доска объявлений",
    Calendar = "Календарь",
    Checkroom = "Гардероб",
    Equipment = "Экипировка",
    Guild = "Гильдия",
    ItemMall = "Лавка Редкостей",
    LFG = "Сражения и поиск группы",
    LoginLottery = "Ежедневные задания",
    Map = "Карта мира",
    Medals = "Достижения",
    Order = "Орден",
    Questlog = "Журнал заданий",
    Roll = "Розыгрыш трофеев",
    Runes = "Покровительство и руны",
    Settings = "Настройки",
    SinkLottery = "Лотерея Свободных Торговцев",
    Social = "Общение",
    SoulTalents = "Таланты Искры",
    Spellbook = "Книга умений",
    Stable = "Стойло",
    Talents = "Карьера",
    Tutorial = "Подсказки",
    FastLevelup = "Зов Тайных Троп"
}

S.EventNamesRU = {
    Event01 = "Событие 1",
    Event02 = "Событие 2",
    Event03 = "Событие 3",
    Event04 = "Событие 4",
    Event05 = "Событие 5",

    WishLamp = "Волшебная лампа"
}

local PLACEMENT_KEYS = { "alignX", "alignY", "posX", "posY", "highPosX", "highPosY", "sizeX", "sizeY" }

function S.PlacementTableDiffers(cur, want)
    if type(cur) ~= "table" or type(want) ~= "table" then return true end
    for _, k in ipairs(PLACEMENT_KEYS) do
        local a, b = cur[k], want[k]
        if b ~= nil then
            if type(a) == "number" and type(b) == "number" then
                if math.abs(a - b) > 0.01 then return true end
            elseif a ~= b then
                return true
            end
        end
    end
    return false
end

function S.PlacementDiffers(w, want)
    if not w or not w.GetPlacementPlain then return true end
    local ok, cur = pcall(function() return w:GetPlacementPlain() end)
    if not ok or type(cur) ~= "table" then return true end
    return S.PlacementTableDiffers(cur, want)
end

local rusWStringCache = {}

function S.RusWString(str)
    if not str then return userMods.ToWString("") end
    local cached = rusWStringCache[str]
    if cached ~= nil then return cached end

    local out, i, len = {}, 1, string.len(str)
    while i <= len do
        local b1 = string.byte(str, i)
        if b1 == 208 and i < len then
            local b2 = string.byte(str, i + 1)
            if b2 == 129 then table.insert(out, string.char(168))
            elseif b2 >= 144 and b2 <= 191 then table.insert(out, string.char(b2 + 48)) end
            i = i + 2
        elseif b1 == 209 and i < len then
            local b2 = string.byte(str, i + 1)
            if b2 == 145 then table.insert(out, string.char(184))
            elseif b2 >= 128 and b2 <= 143 then table.insert(out, string.char(b2 + 112)) end
            i = i + 2
        else
            table.insert(out, string.char(b1))
            i = i + 1
        end
    end
    local res = userMods.ToWString(table.concat(out))
    rusWStringCache[str] = res
    return res
end

function S.GetAddonWidget(gName, wName)
    if not gName or not wName then return nil end
    if mainForm and mainForm.GetRelatedWidget then
        local ok, res = pcall(function() return mainForm:GetRelatedWidget(gName, wName) end)
        if ok and res then return res end
    end
    if common and common.GetAddonRelatedWidgetGroup then
        local okG, g = pcall(function() return common.GetAddonRelatedWidgetGroup(gName) end)
        if okG and g then
            if g.HasWidget then
                local okH, has = pcall(function() return g:HasWidget(wName) end)
                if not okH or not has then return nil end
            end
            if g.GetWidget then
                local okW, res = pcall(function() return g:GetWidget(wName) end)
                if okW and res then return res end
            end
        end
    end
    return nil
end
Global("GetAddonWidget", S.GetAddonWidget)

S.LoadCfg = function()
    if not (userMods and userMods.GetGlobalConfigSection) then return end
    local gs = userMods.GetGlobalConfigSection("Interfacer_GenCfg")
    if gs then
        for k in pairs(S.genCfg) do
            if gs[k] ~= nil then S.genCfg[k] = gs[k] end
        end
    end

    if S.genCfg.minimapMarkerMode == "avatar" then S.genCfg.minimapMarkerMode = "class_name" end
    local s = userMods.GetGlobalConfigSection("Interfacer_Cfg")
    if s then
        for k, v in pairs(s) do
            if S.cfg[k] ~= nil then S.cfg[k] = v end
        end
    end
    local o = userMods.GetGlobalConfigSection("Interfacer_Order")
    if o then
        local newOrder, used = {}, {}
        for i = 1, #S.defaultOrder + 2 do
            local n = o[i] or o[tostring(i)]
            if n and (S.cfg[n] ~= nil or n == S.RIGHT_HEADER_KEY) and not used[n] then
                table.insert(newOrder, n)
                used[n] = true
            end
        end
        if not used[S.RIGHT_HEADER_KEY] then
            table.insert(newOrder, math.min(14, #newOrder + 1), S.RIGHT_HEADER_KEY)
            used[S.RIGHT_HEADER_KEY] = true
        end
        for _, n in ipairs(S.defaultButtons) do
            if not used[n] then table.insert(newOrder, n) end
        end
        if #newOrder == #S.defaultOrder then S.order = newOrder end
    end
    local es = userMods.GetGlobalConfigSection("Interfacer_EvCfg5")
    if es then
        for k, v in pairs(es) do
            if S.evCfg[k] ~= nil then S.evCfg[k] = v end
        end
    end
    local eo = userMods.GetGlobalConfigSection("Interfacer_EvOrder5")
    if eo then
        local newEv, usedEv = {}, {}
        for i = 1, 10 do
            local n = eo[i] or eo[tostring(i)]
            if n and S.evCfg[n] ~= nil and not usedEv[n] then
                table.insert(newEv, n)
                usedEv[n] = true
            end
        end
        for _, n in ipairs(S.defaultEvOrder) do
            if not usedEv[n] then table.insert(newEv, n) end
        end
        if #newEv == #S.defaultEvOrder then S.evOrder = newEv end
    end
end

S.SaveCfg = function()
    if userMods and userMods.SetGlobalConfigSection then
        userMods.SetGlobalConfigSection("Interfacer_GenCfg", S.genCfg)
        userMods.SetGlobalConfigSection("Interfacer_Cfg", S.cfg)
        userMods.SetGlobalConfigSection("Interfacer_Order", S.order)
        userMods.SetGlobalConfigSection("Interfacer_EvCfg5", S.evCfg)
        userMods.SetGlobalConfigSection("Interfacer_EvOrder5", S.evOrder)
    end
end

function S.HARD_ResetAllCaches()
    local cleared = 0

    if S.ResetPinCache then pcall(S.ResetPinCache) cleared = cleared + 1 end

    S.stockSizes = {}
    S.evStockSizes = {}
    S.rowAvailable = {}
    S._rowWidgetState = setmetatable({}, { __mode = "k" })
    cleared = cleared + 1

    S.currentLeftWidgets = {}
    S.currentRightWidgets = {}
    S.lastLeftEndX = nil
    S.lastFullLeftX = nil
    cleared = cleared + 1

    S.leftTrigSensorBtn = nil
    S.rightTrigSensorBtn = nil
    S.questTrigSensorBtn = nil
    S.emotesTrigSensorBtn = nil
    S.panelHoverState = { left = false, right = false, quest = false, emotes = false, raid = false }
    S.raidTrigSensorBtn = nil
    S.raidTargetWidgets = {}
    S.raidPlateWidgets = {}
    S.raidPlateTweens = {}
    S.raidMagnet = {
        lastKey = nil, lastChangeMs = 0, attached = false,
        nextStepMs = 0
    }
    S.leftTrigHovered, S.rightTrigHovered, S.wishHovered = false, false, false

    if S.MM_ResetGeomKey then pcall(S.MM_ResetGeomKey) cleared = cleared + 1 end
    if S.mm then
        S.mm.header, S.mm.titleText = nil, nil
        S.mm.lastSquareKey = nil
    end

    if S.BAR_GUARD_ResetCache then pcall(S.BAR_GUARD_ResetCache) cleared = cleared + 1 end

    S._modalBarHidden = nil

    return cleared
end

function S.OnAddonStateChanged(params)
    local nm = params and params.name
    if type(nm) ~= "string" then return end
    local short = nm:gsub("^UserAddon/", "")
    if short ~= "Interfacer" then return end
    pcall(S.HARD_ResetAllCaches)
    if S.ResetButtonCaches then pcall(S.ResetButtonCaches, "addon_state") end
end

function S.OnUIReloaded()
    pcall(S.HARD_ResetAllCaches)
    if S.ResetButtonCaches then pcall(S.ResetButtonCaches, "ui_reload") end
end

function S.RegisterUIReloadHandler()
    if not (common and common.RegisterEventHandler) then return false end
    local ok1 = pcall(function()
        common.RegisterEventHandler(S.OnUIReloaded, "EVENT_UI_RELOADED")
    end)
    local ok2 = pcall(function()
        common.RegisterEventHandler(S.OnAddonStateChanged, "EVENT_ADDON_LOAD_STATE_CHANGED")
    end)
    return ok1 or ok2
end
