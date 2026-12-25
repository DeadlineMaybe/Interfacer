local S = Interfacer_S

local BAR_FORMS = {
    "ContextActionbar", "Actionbar", "ContextActionbar2",
    "ContextActionBar", "ActionBar", "MainPanel"
}

local ADD_LEFT_NAMES = { "AddLeft", "wtAddLeft" }
local ADD_RIGHT_NAMES = { "AddRight", "wtAddRight" }
local BACK_NAMES = { "Back", "wtBack" }
local ACTION_BAR_NAMES = { "ActionBar", "wtActionBar" }

local SLOT_COUNT = 12
local MAX_TILES = 4

local BACK_PRIORITY = -1

local CACHE = {
    desc = nil,
    sizeX = nil,
    sizeY = nil,
    offX = nil,
    offY = nil,
    slots = nil,
    tiles = nil,
    shown = false,
    inited = false,
    lastEventMs = 0
}

local function Alive(w)
    if not w then return false end
    if not w.IsValid then return true end
    local ok, valid = pcall(function() return w:IsValid() end)
    if not ok then return false end
    return valid == true
end

local function FormOf(name)
    if not name then return nil end
    if common and common.GetAddonMainForm then
        local ok, form = pcall(function() return common.GetAddonMainForm(name) end)
        if ok and Alive(form) then return form end
    end
    if stateMainForm then
        local ok, form = pcall(function() return stateMainForm:GetChildUnchecked(name, false) end)
        if ok and Alive(form) then return form end
    end
    return nil
end

local function ChildOf(form, name)
    if not Alive(form) or not name then return nil end
    local ok, w = pcall(function() return form:GetChildUnchecked(name, false) end)
    if ok and Alive(w) then return w end
    return nil
end

local function FirstChild(form, names)
    for _, n in ipairs(names) do
        local w = ChildOf(form, n)
        if Alive(w) then return w end
    end
    return nil
end

local function ActionForm()
    for _, formName in ipairs(BAR_FORMS) do
        local form = FormOf(formName)
        if Alive(form) then return form end
    end
    return nil
end

local function SourceBack()
    local form = ActionForm()
    if not Alive(form) then return nil end
    for _, names in ipairs({ ADD_LEFT_NAMES, ADD_RIGHT_NAMES }) do
        local add = FirstChild(form, names)
        if Alive(add) then
            local back = FirstChild(add, BACK_NAMES)
            if Alive(back) then return back end
        end
    end
    return nil
end

local function BarWidget()
    local form = ActionForm()
    if not Alive(form) then return nil end
    return FirstChild(form, ACTION_BAR_NAMES)
end

local function CollectSlots()
    local bar = BarWidget()
    if not Alive(bar) then return nil end

    local ok, kids = pcall(function() return bar:GetNamedChildren() end)
    if not ok or type(kids) ~= "table" then return nil end

    local cand, counts = {}, {}
    for name, ch in pairs(kids) do
        if Alive(ch) then
            local okR, r = pcall(function() return ch:GetRealRect() end)
            if okR and type(r) == "table"
                and type(r.x1) == "number" and type(r.x2) == "number"
                and type(r.y1) == "number" and type(r.y2) == "number" then
                local wReal = math.floor((r.x2 - r.x1) + 0.5)
                local hReal = math.floor((r.y2 - r.y1) + 0.5)
                if wReal >= 25 and hReal >= 25
                    and math.abs(wReal - hReal) <= (wReal * 0.35) then
                    local key = wReal .. "x" .. hReal
                    counts[key] = (counts[key] or 0) + 1
                    cand[#cand + 1] = { w = ch, name = tostring(name), x1 = r.x1, y1 = r.y1, key = key }
                end
            end
        end
    end
    if #cand < 2 then return nil end

    local modalKey, modalCount = nil, 0
    for key, n in pairs(counts) do
        if n > modalCount then modalKey, modalCount = key, n end
    end
    if not modalKey or modalCount < 2 then return nil end

    local slots, seen = {}, {}
    for _, item in ipairs(cand) do
        if item.key == modalKey then
            local sig = math.floor(item.x1) .. ":" .. math.floor(item.y1)
            if not seen[sig] then
                seen[sig] = true
                slots[#slots + 1] = item
            end
        end
    end
    if #slots < 2 then return nil end

    table.sort(slots, function(a, b)
        if math.abs(a.y1 - b.y1) > 2 then return a.y1 < b.y1 end
        return a.x1 < b.x1
    end)

    if #slots > SLOT_COUNT then
        local trimmed = {}
        for i = 1, SLOT_COUNT do trimmed[i] = slots[i] end
        slots = trimmed
    end
    return slots
end

local function CaptureSource()
    if CACHE.desc then return true end
    local src = SourceBack()
    if not Alive(src) or not src.GetWidgetDesc then return false end

    local okD, d = pcall(function() return src:GetWidgetDesc() end)
    if not okD or not d then return false end
    CACHE.desc = d

    local okC, conv = pcall(function() return common.GetPosConverterParams() end)
    local okR, r = pcall(function() return src:GetRealRect() end)
    if okC and okR and type(conv) == "table" and type(r) == "table"
        and type(r.x1) == "number" and type(r.y1) == "number"
        and type(conv.realSizeX) == "number" and conv.realSizeX > 0
        and type(conv.realSizeY) == "number" and conv.realSizeY > 0 then
        local sx = conv.fullVirtualSizeX / conv.realSizeX
        local sy = conv.fullVirtualSizeY / conv.realSizeY
        local wReal, hReal = r.x2 - r.x1, r.y2 - r.y1
        if wReal > 0 and hReal > 0 then
            CACHE.sizeX = wReal * sx
            CACHE.sizeY = hReal * sy
        end
    end

    if not CACHE.sizeX then
        local okP, pl = pcall(function() return src:GetPlacementPlain() end)
        if okP and type(pl) == "table" then
            if type(pl.sizeX) == "number" and pl.sizeX > 0 then CACHE.sizeX = pl.sizeX end
            if type(pl.sizeY) == "number" and pl.sizeY > 0 then CACHE.sizeY = pl.sizeY end
        end
    end
    return true
end

local function CreateTile(idx)
    if not mainForm then return nil end
    if not CaptureSource() then return nil end

    local ok, w = pcall(function() return mainForm:CreateWidgetByDesc(CACHE.desc) end)
    if not ok or not Alive(w) then return nil end
    pcall(function() w:SetName("InterfacerDragBack_" .. tostring(idx)) end)
    pcall(function() w:SetTransparentInput(true) end)
    pcall(function() w:SetClipContent(false) end)
    pcall(function() w:SetPriority(BACK_PRIORITY) end)
    return w
end

local function CaptureSourceOffset()
    if CACHE.offX ~= nil and CACHE.offY ~= nil then return true end

    local src = SourceBack()
    if not Alive(src) then return false end
    local okR, rs = pcall(function() return src:GetRealRect() end)
    if not okR or type(rs) ~= "table" or type(rs.x1) ~= "number" then return false end

    local okP, parent = pcall(function() return src:GetParent() end)
    if not okP or not Alive(parent) then return false end

    local ok, kids = pcall(function() return parent:GetNamedChildren() end)
    if not ok or type(kids) ~= "table" then return false end

    local minX, minY = nil, nil
    for _, ch in pairs(kids) do
        if Alive(ch) then
            local okK, rk = pcall(function() return ch:GetRealRect() end)
            if okK and type(rk) == "table" and type(rk.x1) == "number" then
                local wReal = rk.x2 - rk.x1
                local hReal = rk.y2 - rk.y1
                if wReal >= 25 and hReal >= 25
                    and math.abs(wReal - hReal) <= (wReal * 0.35) then
                    if minX == nil or rk.x1 < minX then minX = rk.x1 end
                    if minY == nil or rk.y1 < minY then minY = rk.y1 end
                end
            end
        end
    end
    if minX == nil or minY == nil then return false end

    CACHE.offX = rs.x1 - minX
    CACHE.offY = rs.y1 - minY
    return true
end

local function LayoutTiles(bar, slots, tiles)
    if not Alive(bar) or not slots or not tiles then return end
    if #slots < 2 then return end

    local okC, conv = pcall(function() return common.GetPosConverterParams() end)
    if not okC or type(conv) ~= "table" then return end
    if type(conv.realSizeX) ~= "number" or conv.realSizeX <= 0 then return end
    if type(conv.realSizeY) ~= "number" or conv.realSizeY <= 0 then return end
    local scaleX = conv.fullVirtualSizeX / conv.realSizeX
    local scaleY = conv.fullVirtualSizeY / conv.realSizeY

    local okB, rb = pcall(function() return bar:GetRealRect() end)
    if not okB or type(rb) ~= "table" or type(rb.x1) ~= "number" then return end

    local sizeX = CACHE.sizeX
    local sizeY = CACHE.sizeY
    if type(sizeX) ~= "number" or sizeX <= 0 then return end
    if type(sizeY) ~= "number" or sizeY <= 0 then return end

    local okR0, r0 = pcall(function() return slots[1].w:GetRealRect() end)
    local okR1, r1 = pcall(function() return slots[2].w:GetRealRect() end)
    if not okR0 or type(r0) ~= "table" or type(r0.x1) ~= "number" then return end
    if not okR1 or type(r1) ~= "table" or type(r1.x1) ~= "number" then return end

    local stepReal = r1.x1 - r0.x1
    if stepReal <= 0 then return end

    local perTile = math.floor((sizeX / (stepReal * scaleX)) + 0.5)
    if perTile < 1 then perTile = 1 end

    local offX, offY
    if CaptureSourceOffset() then
        offX, offY = CACHE.offX, CACHE.offY
    else
        offX = 0
        offY = -((sizeY * (1 / scaleY)) - (r0.y2 - r0.y1)) / 2 * scaleY
    end

    for i = 1, #tiles do
        local w = tiles[i]
        if Alive(w) then
            local posX = ((r0.x1 + offX + (i - 1) * perTile * stepReal) - rb.x1) * scaleX
            local posY = ((r0.y1 + offY) - rb.y1) * scaleY
            pcall(function()
                w:SetPlacementPlain({
                    alignX = WIDGET_ALIGN_LOW,
                    posX = posX,
                    sizeX = sizeX,
                    alignY = WIDGET_ALIGN_LOW,
                    posY = posY,
                    sizeY = sizeY
                })
            end)
        end
    end
end

local function Rebuild()
    CACHE.slots = CollectSlots()
    CACHE.tiles = nil
    return CACHE.slots
end

local function EnsureTiles()
    local bar = BarWidget()
    if not Alive(bar) then return nil end

    if not CACHE.slots then CACHE.slots = CollectSlots() end
    local slots = CACHE.slots
    if not slots then return nil end

    for i = 1, #slots do
        if not Alive(slots[i].w) then
            slots = Rebuild()
            if not slots then return nil end
            break
        end
    end

    if not CACHE.tiles then
        if not CaptureSource() then return nil end
        local sizeX = CACHE.sizeX
        if type(sizeX) ~= "number" or sizeX <= 0 then return nil end

        local okF, rf = pcall(function() return slots[1].w:GetRealRect() end)
        local okL, rl = pcall(function() return slots[#slots].w:GetRealRect() end)
        if not okF or type(rf) ~= "table" or not okL or type(rl) ~= "table" then return nil end
        local okC, conv = pcall(function() return common.GetPosConverterParams() end)
        if not okC or type(conv) ~= "table" or conv.realSizeX <= 0 then return nil end
        local scaleX = conv.fullVirtualSizeX / conv.realSizeX
        local rowVirt = (rl.x2 - rf.x1) * scaleX
        local count = math.ceil(rowVirt / sizeX - 0.01)
        if count < 1 then count = 1 end
        if count > MAX_TILES then count = MAX_TILES end

        local tiles = {}
        for i = 1, count do
            tiles[i] = CreateTile(i)
            if Alive(tiles[i]) then
                pcall(function() bar:AddChild(tiles[i]) end)
            end
        end
        CACHE.tiles = tiles
    end

    LayoutTiles(bar, slots, CACHE.tiles)
    return CACHE.tiles
end

local function Show()
    local tiles = EnsureTiles()
    if not tiles then return end
    if CACHE.shown then return end
    for i = 1, #tiles do
        local w = tiles[i]
        if Alive(w) then pcall(function() w:Show(true) end) end
    end
    CACHE.shown = true
end

local function Hide()
    CACHE.shown = false
    if not CACHE.tiles then return end
    for i = 1, #CACHE.tiles do
        local w = CACHE.tiles[i]
        if Alive(w) then pcall(function() w:Show(false) end) end
    end
end

local function NowMs()
    return (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
end

local function ModeAllowed()
    local mode = S.genCfg and S.genCfg.spellPanelMode
    return mode == "modern"
end

local function OnPickAttempt()
    if not ModeAllowed() then return end
    CACHE.lastEventMs = NowMs()
    Show()
end

local function OnDragTo()
    if not ModeAllowed() then
        Hide()
        return
    end
    CACHE.lastEventMs = NowMs()
    Show()
end

local function OnDragEnd()
    CACHE.lastEventMs = 0
    Hide()
end

function S.DRAGBACK_Init()
    if CACHE.inited then return end
    CACHE.inited = true
    if not (common and common.RegisterEventHandler) then return end
    pcall(function()
        common.RegisterEventHandler(OnPickAttempt, "EVENT_DND_PICK_ATTEMPT")
        common.RegisterEventHandler(OnDragTo, "EVENT_DND_DRAG_TO")
        common.RegisterEventHandler(OnDragEnd, "EVENT_DND_DROP_ATTEMPT")
        common.RegisterEventHandler(OnDragEnd, "EVENT_DND_DRAG_CANCELLED")
    end)
end

local SAFETY_MS = 2500

function S.DRAGBACK_FrameStep()
    if CACHE.shown and not ModeAllowed() then
        CACHE.lastEventMs = 0
        Hide()
        return
    end
    if not CACHE.shown then return end

    if DnD and DnD.IsDragging then
        local ok, res = pcall(function() return DnD.IsDragging() end)
        if ok and res == true then return end
    end

    local last = CACHE.lastEventMs or 0
    if last <= 0 then
        Hide()
        return
    end
    if (NowMs() - last) < SAFETY_MS then return end
    CACHE.lastEventMs = 0
    Hide()
end

function S.DRAGBACK_Reset()
    CACHE.desc = nil
    CACHE.sizeX = nil
    CACHE.sizeY = nil
    CACHE.offX = nil
    CACHE.offY = nil
    CACHE.slots = nil
    CACHE.tiles = nil
    CACHE.shown = false
    CACHE.lastEventMs = 0
end
