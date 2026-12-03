local S = Interfacer_S

local BANK_FORM = "ContextDepositeBox"
local APPLY_EVENT = "IF_BANK_LAYOUT"
local TITLE = "Хранилище"
local TITLE_OLD = "Депозит"
local MAX_PLATE_SLOTS = 12
local ROW_H = 44
local SLOT_STEP_X, SLOT_INSET_X, SLOT_INSET_Y = 43, 12, 2

local CONTAINER_W = 560
local ROW_W = 537

local BORDER = 7

local PLATE_Y = -17

local PLATE_H = 44
local PLATE_W = 260

local CAPTION_LIFT = -3
local SORT_TOP = 24
local SORT_H = 26
local GRID_TOP = 60

local PAD_BOTTOM = 10

local SEAM_H = 8
local SEAM_GROOVE_Y = 7

local MAIN_PRIORITY = 99
local FRAME_PRIORITY = 100
local CONTENT_PRIORITY = 101
local HEADER_PRIORITY = 110

local PLATE_PRIORITY = 200

local BUTTON_PRIORITY = 210

local DROPDOWN_PRIORITY = 320

local SEAM_PRIORITY = 102

local ARROW_NAMES = {
    ["__IncButton"] = true, ["__DecButton"] = true,
    ["IncButton"] = true, ["DecButton"] = true,
    ["Container_IncButton"] = true, ["Container_DecButton"] = true
}

local SCROLLBAR_NAMES = { "__ScrollBar", "ScrollBar", "__Slider", "Slider", "__Scroll" }

local FindTitle

local function TitleWString()
    if S.RusWString then
        local ok, value = pcall(S.RusWString, TITLE)
        if ok and value then return value end
    end
    if userMods and userMods.ToWString then
        local ok, value = pcall(function() return userMods.ToWString(TITLE) end)
        if ok and value then return value end
    end
end

local function Valid(w)
    if not w then return false end
    local ok, value = pcall(function() return w:IsValid() end)
    return ok and value == true
end

local function IsVisible(widget)
    if not Valid(widget) then return nil end
    local ok, visible = pcall(function() return widget:IsVisible() end)
    if ok then return visible end
end

local function SetTitle(view)
    if not Valid(view) then return false end
    local value = TitleWString()
    if not value then return false end
    pcall(function() view:SetVal("value", value) end)
    local okTag, tag = pcall(function() return view:GetDefaultTag() end)
    if okTag and tag then pcall(function() view:SetVal(tag, value) end) end

    local okText, current = pcall(function() return view:GetWString() end)
    local filled = okText and current ~= nil
    if not filled and S.RusWString then
        local document = '<header fontsize="16" alignx="center" aligny="middle" color="0xffe6d2a2"' ..
            ' shadow="1">' .. TITLE .. '</header>'
        local okFormat = pcall(function() view:SetFormat(S.RusWString(document)) end)
        filled = okFormat == true
    end

    return filled
end

local function BankOpen()
    if not (containerLib and containerLib.IsOpen and ITEM_CONT_DEPOSITE) then return false end
    local ok, value = pcall(function() return containerLib.IsOpen(ITEM_CONT_DEPOSITE) end)
    return ok and value == true
end


local function Child(widget, name)
    if not Valid(widget) then return nil end
    local ok, child = pcall(function() return widget:GetChildUnchecked(name, true) end)
    if ok and Valid(child) then return child end
end

local function BankDiag(label, value)
    if not (common and common.LogInfo) then return end
    pcall(function() common.LogInfo("IFBANK ", tostring(label), " ", tostring(value)) end)
end

local function DumpBankTree(root, depth, out)
    if not Valid(root) or depth > 7 or #out > 250 then return end
    local okN, name = pcall(function() return root:GetName() end)
    local okP, place = pcall(function() return root:GetPlacementPlain() end)
    local okR, rect = pcall(function() return root:GetRealRect() end)
    local okC, kids = pcall(function() return root:GetNamedChildren() end)
    local details = { tostring(okN and name or "?") }
    if okP and type(place) == "table" then
        details[#details + 1] = "px=" .. tostring(place.posX) .. "," .. tostring(place.posY)
        details[#details + 1] = "sx=" .. tostring(place.sizeX) .. "," .. tostring(place.sizeY)
    end
    if okR and type(rect) == "table" then
        details[#details + 1] = "rect=" .. tostring(rect.x1) .. "," .. tostring(rect.y1) .. "," .. tostring(rect.x2) .. "," .. tostring(rect.y2)
    end
    local okV, vis = pcall(function() return root:IsVisible() end)
    details[#details + 1] = "vis=" .. tostring(okV and vis or "?")
    local childList = (okC and type(kids) == "table") and kids or {}
    details[#details + 1] = "kids=" .. tostring(#childList)
    out[#out + 1] = string.rep(" ", depth * 2) .. table.concat(details, " ")
    for _, ch in pairs(childList) do DumpBankTree(ch, depth + 1, out) end
end

function S.BANK_Diagnose()
    local ok, form = pcall(function() return common.GetAddonMainForm(BANK_FORM) end)
    local root = (ok and Valid(form)) and form or stateMainForm
    BankDiag("form", "name=" .. tostring(BANK_FORM) .. " found=" .. tostring(ok and Valid(form)) .. " using=" .. tostring(Valid(root)))
    if Valid(root) then
        local tree = {}
        DumpBankTree(root, 0, tree)
        for i = 1, #tree, 8 do
            local chunk = {}
            for j = i, math.min(i + 7, #tree) do chunk[#chunk + 1] = tree[j] end
            BankDiag("tree" .. tostring(math.floor((i - 1) / 8) + 1), table.concat(chunk, " | "))
        end
    end
    local parts = {}
    for _, name in ipairs({ "MainPanel", "DepositeBoxContainer", "DepositeBoxContentInner", "wtMainPanel", "wtGuildStorage", "wtBank", "wtContainer", "wtTabs" }) do
        local child = root and Child(root, name)
        parts[#parts + 1] = name .. "=" .. tostring(Valid(child))
    end
    BankDiag("candidate-names", table.concat(parts, " "))
end
local function At(widget, index)
    if not Valid(widget) then return nil end
    local ok, child = pcall(function() return widget:At(index) end)
    if ok and Valid(child) then return child end
end

local function Children(widget)
    if not Valid(widget) then return {} end
    local ok, list = pcall(function() return widget:GetNamedChildren() end)
    if not (ok and type(list) == "table") then return {} end
    local result = {}
    for i = 1, #list do
        if Valid(list[i]) then result[#result + 1] = list[i] end
    end
    return result
end

local function NameOf(widget)
    if not Valid(widget) then return nil end
    local ok, name = pcall(function() return widget:GetName() end)
    if ok and type(name) == "string" then return name end
end

local function ParentOf(widget)
    if not Valid(widget) then return nil end
    local ok, parent = pcall(function() return widget:GetParent() end)
    if ok and Valid(parent) then return parent end
end

local function Same(a, b)
    if not (a and b) then return false end
    if a == b then return true end
    local na, nb = NameOf(a), NameOf(b)
    return na ~= nil and na == nb
end

local function RealRect(widget)
    if not Valid(widget) then return nil end
    local ok, rect = pcall(function() return widget:GetRealRect() end)
    if ok and type(rect) == "table" then return rect end
end

local function FirstChild(widget, names)
    for _, name in ipairs(names) do
        local child = Child(widget, name)
        if Valid(child) then return child end
    end
end

local function GetParts()
    if not (common and common.GetAddonMainForm) then return nil end
    local ok, form = pcall(function() return common.GetAddonMainForm(BANK_FORM) end)
    if not (ok and Valid(form)) then return nil end
    local main = Child(form, "MainPanel")
    if not main then return nil end
    local container = FirstChild(main, { "Container", "DepositeBoxContainer" })
    if not container then return nil end

    local inner = At(container, 0)
    if not inner then inner = Child(form, "DepositeBoxContentInner") end
    if not inner then inner = Child(container, "__Content") end
    if not inner then return nil end
    return form, main, container, inner
end

local function Plain(widget)
    if not Valid(widget) then return nil end
    local ok, placement = pcall(function() return widget:GetPlacementPlain() end)
    if ok and type(placement) == "table" then return placement end
end

local function Clone(t)
    local copy = {}
    if type(t) == "table" then
        for key, value in pairs(t) do copy[key] = value end
    end
    return copy
end

local PLACEMENT_WRITABLE = { "alignX", "alignY", "posX", "posY", "highPosX", "highPosY", "sizeX", "sizeY" }
local PLACEMENT_SET = {}
for _, key in ipairs(PLACEMENT_WRITABLE) do PLACEMENT_SET[key] = true end

local function AutoSizing(placement, axis)
    if not placement then return false end
    if axis == "X" then
        if placement.minSizeX ~= nil or placement.maxSizeX ~= nil then return true end
        return placement.alignX == WIDGET_ALIGN_BOTH
    end
    if placement.minSizeY ~= nil or placement.maxSizeY ~= nil then return true end
    return placement.alignY == WIDGET_ALIGN_BOTH
end

local PLACE_DENIED = {}

local function WriteSignature(write)
    local keys = {}
    for key in pairs(write) do keys[#keys + 1] = key end
    table.sort(keys)
    local parts = {}
    for _, key in ipairs(keys) do
        local value = write[key]
        if type(value) == "number" then value = string.format("%.3f", value) end
        parts[#parts + 1] = key .. "=" .. tostring(value)
    end
    return table.concat(parts, ",")
end

local function Place(widget, patch)
    if not Valid(widget) then return false end
    local current = Plain(widget)
    local write = {}
    for key, value in pairs(patch) do
        if PLACEMENT_SET[key] then write[key] = value end
    end

    local effective = {}
    if current then
        for key, value in pairs(current) do effective[key] = value end
    end
    for key, value in pairs(write) do effective[key] = value end

    local alignX, alignY = effective.alignX, effective.alignY
    if alignX == WIDGET_ALIGN_HIGH then
        write.posX = nil
    elseif alignX ~= WIDGET_ALIGN_BOTH then
        write.highPosX = nil
    end
    if alignY == WIDGET_ALIGN_HIGH then
        write.posY = nil
    elseif alignY ~= WIDGET_ALIGN_BOTH then
        write.highPosY = nil
    end
    if AutoSizing(effective, "X") then write.sizeX = nil end
    if AutoSizing(effective, "Y") then write.sizeY = nil end

    local empty = true
    for _ in pairs(write) do empty = false break end
    if empty then return true end

    local signature = WriteSignature(write)
    local denied = PLACE_DENIED[widget]
    if denied and denied[signature] then return false end

    local ok = pcall(function() widget:SetPlacementPlain(write) end)
    if ok then
        PLACE_DENIED[widget] = nil
        return true
    end
    denied = PLACE_DENIED[widget] or {}
    denied[signature] = true
    PLACE_DENIED[widget] = denied
    return false
end

local function Show(widget, visible)
    if Valid(widget) then pcall(function() widget:Show(visible) end) end
end

local function SetPriority(widget, value)
    if Valid(widget) then pcall(function() widget:SetPriority(value) end) end
end

local function SnapshotWidget(saved, widget)
    if not Valid(widget) then return end
    for _, entry in ipairs(saved.placements) do
        if entry.widget == widget then return end
    end
    local placement = Plain(widget)
    if placement then
        saved.placements[#saved.placements + 1] = { widget = widget, placement = Clone(placement) }
    end
end

local function SnapshotBackground(saved, widget)
    if not Valid(widget) then return end
    for _, entry in ipairs(saved.backgrounds) do
        if entry.widget == widget then return end
    end
    local okHas, has = pcall(function() return widget:HasBackground() end)
    if not (okHas and has) then return end
    local okTexture, texture = pcall(function() return widget:GetBackgroundTexture() end)
    saved.backgrounds[#saved.backgrounds + 1] = {
        widget = widget,
        textureRead = okTexture,
        texture = okTexture and texture or nil
    }
end

local function SaveVisibility(saved, widget)
    if not Valid(widget) then return end
    for _, entry in ipairs(saved.visibility) do
        if entry.widget == widget then return end
    end
    local visible = IsVisible(widget)
    if visible ~= nil then
        saved.visibility[#saved.visibility + 1] = { widget = widget, visible = visible }
    end
end

local function FindTitleWidget(form)
    if not (Valid(form) and userMods and userMods.FromWString) then return nil end
    local seen = {}
    local function walk(widget, depth)
        if not Valid(widget) or depth > 5 or seen[widget] then return nil end
        seen[widget] = true
        local okValue, value = pcall(function() return widget:GetWString() end)
        if okValue and value then
            local okText, text = pcall(function() return userMods.FromWString(value) end)
            if okText and (text == TITLE_OLD or text == TITLE) then return widget end
        end
        for _, child in ipairs(Children(widget)) do
            local found = walk(child, depth + 1)
            if found then return found end
        end
    end
    return walk(form, 0)
end
FindTitle = FindTitleWidget

local SORT_BUTTON_NAMES = { "wtSort", "Sort", "SortButton", "Sorting", "SortSettings" }

local function HeaderParts(form)
    local sort = nil
    for _, name in ipairs(SORT_BUTTON_NAMES) do
        local found = Child(form, name)
        if Valid(found) then sort = found break end
    end
    local strip = Valid(sort) and ParentOf(sort) or nil
    local title = Valid(strip) and Child(strip, "HeaderText") or nil
    if not Valid(title) then title = Child(form, "HeaderText") end
    if not Valid(title) then
        title = FindTitle(form)
        if Valid(title) then
            strip = strip or ParentOf(title)
        end
    end
    return strip, title, sort
end

local LIST_BUTTON_NAMES = { "wtDropDown", "DropDown", "ListButtonBank", "SortDropDown", "SortList", "ListButton" }

local function FindListButton(form, strip, title)
    for _, name in ipairs(LIST_BUTTON_NAMES) do
        local found = Valid(strip) and Child(strip, name) or nil
        if not Valid(found) then found = Child(form, name) end
        if Valid(found) then return found end
    end
    local panel = Child(form, "wtSortPanel") or Child(form, "SortPanel")
    for _, name in ipairs(LIST_BUTTON_NAMES) do
        local found = Valid(panel) and Child(panel, name) or nil
        if Valid(found) then return found end
    end
end

local function IsBelow(widget, ancestor)
    if not (Valid(widget) and Valid(ancestor)) then return false end
    local guard = 0
    local current = ParentOf(widget)
    while Valid(current) and guard < 12 do
        if Same(current, ancestor) then return true end
        current = ParentOf(current)
        guard = guard + 1
    end
    return false
end

local function Snapshot(form, main, container, inner, plates)
    local saved = S.bankOriginal
    if not saved or saved.form ~= form then
        saved = { form = form, plates = {}, placements = {}, backgrounds = {}, visibility = {} }
        S.bankOriginal = saved
        PLACE_DENIED = {}
    end
    for _, widget in ipairs({ form, main, container, inner }) do
        SnapshotWidget(saved, widget)
        SnapshotBackground(saved, widget)
    end
    for _, plate in ipairs(plates) do
        local known = false
        for _, oldPlate in ipairs(saved.plates) do
            if oldPlate == plate then known = true; break end
        end
        if not known then saved.plates[#saved.plates + 1] = plate end
        SnapshotWidget(saved, plate)
        SnapshotBackground(saved, plate)
        for _, slot in ipairs(Children(plate)) do SnapshotWidget(saved, slot) end
    end

    local strip, title, sort = HeaderParts(form)
    local sorting = Child(form, "Sorting") or Child(form, "SortSettings")
    local close = Child(form, "ButtonClose") or Child(main, "ButtonClose")
    local corner = Child(form, "GoldenCorner")
    saved.header = strip
    saved.sorting = sorting
    for _, widget in ipairs({ strip, sort, sorting, close, corner }) do
        SnapshotWidget(saved, widget)
        SaveVisibility(saved, widget)
    end
    if Valid(title) and not Valid(saved.title) then
        saved.title = title
        local ok, value = pcall(function() return title:GetWString() end)
        if ok then saved.text = value end
    end
end

local function GroupTexture(name, cacheField)
    if S[cacheField] ~= nil then return S[cacheField] or nil end
    S[cacheField] = false
    if common and common.GetAddonRelatedTextureGroup then
        local okGroup, group = pcall(function() return common.GetAddonRelatedTextureGroup("BankTextures", true) end)
        if okGroup and group then
            local okHas, has = pcall(function() return group:HasTexture(name) end)
            if okHas and has then
                local okTexture, texture = pcall(function() return group:GetTexture(name) end)
                if okTexture and texture then S[cacheField] = texture end
            end
        end
    end
    return S[cacheField] or nil
end

local function FrameDesc()
    if S.bankFrameDesc ~= nil then return S.bankFrameDesc or nil end
    S.bankFrameDesc = false
    if S.GetAddonWidget then
        local ok, desc = pcall(function() return S.GetAddonWidget("BankFrameWidgets", "BankFrame") end)
        if ok and desc then S.bankFrameDesc = desc end
    end
    return S.bankFrameDesc or nil
end

local function BuildFrame(host)
    local desc = FrameDesc()
    if not (desc and Valid(host) and mainForm) then return nil end
    local ok, made = pcall(function() return mainForm:CreateChildByDesc(desc) end)
    if not (ok and Valid(made)) then return nil end

    pcall(function() made:SetTransparentInput(true) end)
    pcall(function() made:SetPickChildrenOnly(true) end)
    pcall(function() made:SetClipContent(false) end)

    if not pcall(function() host:AddChild(made) end) then
        pcall(function() made:DestroyWidget() end)
        return nil
    end
    return made
end

local function DropFrame()
    local frame = S.bankFrame
    S.bankFrame = nil
    S.bankFrameHost = nil
    if Valid(frame) then pcall(function() frame:DestroyWidget() end) end
end

local function PlaceFrame(frame, host, main, frameTop, gridH, panelH)
    if not Valid(frame) then return end
    local w = ROW_W + 2 * BORDER
    local h = panelH
    local x = 0
    local y = frameTop

    if Same(host, main) then
        Place(frame, {
            alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
            posX = x, posY = y, highPosX = 0, highPosY = 0,
            sizeX = w, sizeY = h
        })
    else
        local panelW = ROW_W + 2 * BORDER
        Place(frame, {
            alignX = WIDGET_ALIGN_CENTER, alignY = WIDGET_ALIGN_CENTER,
            posX = x + w / 2 - panelW / 2, posY = y + h / 2 - panelH / 2,
            highPosX = 0, highPosY = 0,
            sizeX = w, sizeY = h
        })
    end
end

local function EnsureFrame(form, main, top, gridH, panelH)
    local frame = S.bankFrame
    if Valid(frame) then
        PlaceFrame(frame, S.bankFrameHost, main, top, gridH, panelH)
        return frame
    end
    if S.bankFrameFail then return nil end

    local host
    for _, candidate in ipairs({ main, form }) do
        local made = BuildFrame(candidate)
        if made then
            frame, host = made, candidate
            break
        end
    end
    if not frame then
        S.bankFrameFail = true
        return nil
    end

    S.bankFrame = frame
    S.bankFrameHost = host
    SetPriority(frame, FRAME_PRIORITY)
    Show(frame, true)
    PlaceFrame(frame, host, main, top, gridH, panelH)
    return frame
end

local function IsArrowName(name)
    if type(name) ~= "string" then return false end
    if ARROW_NAMES[name] then return true end
    return name:sub(-9) == "IncButton" or name:sub(-9) == "DecButton"
end

local function ArmNotify(widget)
    if not Valid(widget) then return end
    pcall(function() widget:SetOnShowNotification(true) end)
    local name = NameOf(widget)
    if name then
        if not S.bankShownWidgets then S.bankShownWidgets = {} end
        S.bankShownWidgets[name] = true
    end
end

local function HideScrollArrows(saved, container)
    local seen = {}
    local function hide(widget)
        if not Valid(widget) then return end
        SaveVisibility(saved, widget)
        ArmNotify(widget)
        Show(widget, false)
    end

    for _, name in ipairs({ "__IncButton", "__DecButton", "IncButton", "DecButton" }) do
        hide(Child(container, name))
    end

    local function walk(widget, depth)
        if not Valid(widget) or depth > 4 or seen[widget] then return end
        seen[widget] = true
        if IsArrowName(NameOf(widget)) then
            hide(widget)
            return
        end
        for _, child in ipairs(Children(widget)) do walk(child, depth + 1) end
    end
    walk(container, 0)
end

local function HideScrollbar(saved, container)
    local seen = {}
    local function hide(widget)
        if not Valid(widget) then return end
        SaveVisibility(saved, widget)
        ArmNotify(widget)
        Show(widget, false)
    end
    local function hideTree(widget, depth)
        if not Valid(widget) or depth > 4 or seen[widget] then return end
        seen[widget] = true
        hide(widget)
        for _, child in ipairs(Children(widget)) do hideTree(child, depth + 1) end
    end

    local found = false
    for _, name in ipairs(SCROLLBAR_NAMES) do
        local widget = Child(container, name)
        if Valid(widget) then
            hideTree(widget, 0)
            found = true
        end
    end
    if found then return end

    local function walk(widget, depth)
        if not Valid(widget) or depth > 4 or seen[widget] then return end
        seen[widget] = true
        local hasInc = Valid(Child(widget, "IncButton")) or Valid(Child(widget, "__IncButton"))
        local hasDec = Valid(Child(widget, "DecButton")) or Valid(Child(widget, "__DecButton"))
        if hasInc and hasDec then
            hideTree(widget, 0)
            return
        end
        for _, child in ipairs(Children(widget)) do walk(child, depth + 1) end
    end
    walk(container, 0)
end

local function ApplyModern(form, main, container, inner, plates)
    if #plates < 1 then return false end
    Snapshot(form, main, container, inner, plates)
    local saved = S.bankOriginal
    local rows = #plates
    local gridH = rows * ROW_H

    local gridTop = GRID_TOP
    local frameTop = 0
    local panelW = ROW_W + 2 * BORDER
    local height = gridTop + gridH + PAD_BOTTOM

    Place(form, {
        alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_BOTH,
        posX = 0, posY = 0, highPosX = 0, highPosY = 0
    })
    Place(main, {
        alignX = WIDGET_ALIGN_CENTER, alignY = WIDGET_ALIGN_CENTER,
        posX = 0, posY = 0, highPosX = 0, highPosY = 0,
        sizeX = panelW, sizeY = height
    })

    Place(container, {
        alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
        posX = BORDER, posY = gridTop, highPosX = 0, highPosY = 0,
        sizeX = CONTAINER_W, sizeY = gridH
    })
    Place(inner, { sizeX = ROW_W, sizeY = gridH })

    pcall(function() form:SetClipContent(false) end)
    pcall(function() main:SetClipContent(false) end)
    pcall(function() container:SetClipContent(false) end)
    pcall(function() inner:SetClipContent(false) end)

    local shelf = GroupTexture("ShelfFrame", "bankShelfTex")
    for row, plate in ipairs(plates) do
        Place(plate, { sizeX = ROW_W, sizeY = ROW_H, posY = (row - 1) * ROW_H })
        if shelf then pcall(function() plate:SetBackgroundTexture(shelf) end) end
        local slots = Children(plate)
        for col = 1, math.min(#slots, MAX_PLATE_SLOTS) do
            Place(slots[col], {
                alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
                posX = (col - 1) * SLOT_STEP_X + SLOT_INSET_X,
                posY = SLOT_INSET_Y
            })
        end
    end

    local empty = GroupTexture("Empty", "bankEmptyTex")
    if empty then pcall(function() main:SetBackgroundTexture(empty) end) end

    local frame = EnsureFrame(form, main, frameTop, gridH, height)

    local strip, title, sort = HeaderParts(form)
    local listBtn = FindListButton(form, strip, title)

    local function PlacementOf(widget)
        return Valid(widget) and Plain(widget) or nil
    end
    local function WidthOf(place)
        local w = place and tonumber(place.sizeX) or nil
        if w and w > 0 then return w end
        return 0
    end

    local sortPlace = PlacementOf(sort)
    local listPlace = PlacementOf(listBtn)
    local sortW, listW = WidthOf(sortPlace), WidthOf(listPlace)
    if sortW <= 0 then sortW = 144 end
    if listW <= 0 and Valid(listBtn) then listW = 24 end

    if Valid(strip) then
        Show(strip, true)
        SetPriority(strip, HEADER_PRIORITY)
        pcall(function() strip:SetClipContent(false) end)

        Place(strip, {
            alignX = WIDGET_ALIGN_CENTER, alignY = WIDGET_ALIGN_LOW,
            posX = 0, posY = PLATE_Y, highPosX = 0, highPosY = 0,
            sizeX = ROW_W, sizeY = SORT_TOP + SORT_H - PLATE_Y
        })

        local empty = GroupTexture("Empty", "bankEmptyTex")
        if empty then pcall(function() strip:SetBackgroundTexture(empty) end) end
    end

    local listUnderTitle = Valid(listBtn) and Valid(title) and IsBelow(listBtn, title)

    SaveVisibility(saved, title)
    SaveVisibility(saved, listBtn)
    SnapshotWidget(saved, title)
    SnapshotWidget(saved, listBtn)
    if Valid(title) then
        if listUnderTitle then
            pcall(function() title:ClearValues() end)
            Show(title, true)
        else
            Show(title, false)
        end
    end

    local gap = 5
    local total = sortW + (gap + listW)
    local left = -total / 2
    local btnY = SORT_TOP - PLATE_Y

    if Valid(sort) then
        Show(sort, true)
        SetPriority(sort, BUTTON_PRIORITY)
        Place(sort, {
            alignX = WIDGET_ALIGN_CENTER, alignY = WIDGET_ALIGN_LOW,
            posX = left + sortW / 2, posY = btnY, highPosX = 0, highPosY = 0
        })
    end

    if Valid(listBtn) then
        Show(listBtn, true)
        SetPriority(listBtn, BUTTON_PRIORITY)
        local targetX = left + sortW + gap + listW / 2
        if listUnderTitle then
            Place(title, {
                alignX = WIDGET_ALIGN_CENTER, alignY = WIDGET_ALIGN_LOW,
                posX = targetX, posY = btnY, highPosX = 0, highPosY = 0
            })
            Place(listBtn, {
                alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_LOW,
                posX = 0, posY = 0, highPosX = 0, highPosY = 0
            })
        else
            Place(listBtn, {
                alignX = WIDGET_ALIGN_CENTER, alignY = WIDGET_ALIGN_LOW,
                posX = targetX, posY = btnY, highPosX = 0, highPosY = 0
            })
        end
    end

    if Valid(strip) then
        for _, child in ipairs(Children(strip)) do
            if not Same(child, sort) and not Same(child, listBtn)
                and not IsBelow(listBtn, child) then
                SaveVisibility(saved, child)
                ArmNotify(child)
                Show(child, false)
            end
        end
    end

    if Valid(frame) then
        local plate = Child(frame, "BankHeaderPlate")
        if Valid(plate) then
            Place(plate, {
                alignX = WIDGET_ALIGN_CENTER, alignY = WIDGET_ALIGN_LOW,
                posX = 0, posY = PLATE_Y, highPosX = 0, highPosY = 0,
                sizeX = PLATE_W, sizeY = PLATE_H
            })
            Show(plate, true)
            SetPriority(plate, PLATE_PRIORITY)
            local caption = Child(plate, "BankCaption")
            if Valid(caption) then
                Place(caption, {
                    alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW,
                    posX = 0, posY = CAPTION_LIFT, highPosX = 0, highPosY = 0,
                    sizeY = PLATE_H
                })
                Show(caption, true)
                SetPriority(caption, PLATE_PRIORITY + 10)
                SetTitle(caption)
            end
        end
    end

    if Valid(frame) then
        local seam = Child(frame, "BankSeam")
        if Valid(seam) then
            Place(seam, {
                alignX = WIDGET_ALIGN_CENTER, alignY = WIDGET_ALIGN_LOW,
                posX = 0, posY = gridTop - SEAM_GROOVE_Y, highPosX = 0, highPosY = 0,
                sizeX = ROW_W, sizeY = SEAM_H
            })
            Show(seam, true)
            SetPriority(seam, SEAM_PRIORITY)
        end
    end

    local sorting = Child(form, "Sorting") or Child(form, "SortSettings")
    if Valid(sorting) then
        SetPriority(sorting, DROPDOWN_PRIORITY)
        pcall(function() sorting:SetClipContent(false) end)
    end

    local close = Child(form, "ButtonClose") or Child(main, "ButtonClose")
    if Valid(close) then Show(close, false) end
    for _, child in ipairs(Children(main)) do
        local name = NameOf(child)
        if name and (name == "ButtonClose" or name == "Close" or name == "BtnClose"
            or name == "CloseButton" or name == "Button_Close") then
            SaveVisibility(saved, child)
            Show(child, false)
        end
    end
    local corner = Child(form, "GoldenCorner")
    if Valid(corner) then
        Show(corner, true)
        SetPriority(corner, PLATE_PRIORITY)
        Place(corner, {
            alignX = WIDGET_ALIGN_HIGH, alignY = WIDGET_ALIGN_LOW,
            highPosX = 0, highPosY = 0, posX = 0, posY = 0,
            sizeX = 52, sizeY = 52
        })
    end

    HideScrollArrows(saved, container)
    HideScrollbar(saved, container)

    SetPriority(main, MAIN_PRIORITY)
    SetPriority(container, CONTENT_PRIORITY)
    SetPriority(inner, CONTENT_PRIORITY)
    for _, plate in ipairs(plates) do SetPriority(plate, CONTENT_PRIORITY) end
    pcall(function() container:ForceReposition() end)
    return true
end

local function RestoreClassic()
    local saved = S.bankOriginal
    DropFrame()

    S.bankFrameDesc = nil
    if not saved then return end
    for _, entry in ipairs(saved.placements) do
        if Valid(entry.widget) then Place(entry.widget, entry.placement) end
    end
    for _, entry in ipairs(saved.backgrounds) do
        if Valid(entry.widget) and entry.textureRead then
            if entry.texture then
                pcall(function() entry.widget:SetBackgroundTexture(entry.texture) end)
            else
                pcall(function() entry.widget:SetBackgroundTexture(nil) end)
            end
        end
    end
    for _, entry in ipairs(saved.visibility) do
        Show(entry.widget, entry.visible)
    end
    local sorting = saved.sorting or Child(saved.form, "SortSettings") or Child(saved.form, "Sorting")
    if Valid(sorting) then
        Show(sorting, false)
        pcall(function() sorting:SetPriority(0) end)
    end
    if Valid(saved.title) and saved.text then
        pcall(function() saved.title:SetVal("value", saved.text) end)
        local ok, tag = pcall(function() return saved.title:GetDefaultTag() end)
        if ok and tag then pcall(function() saved.title:SetVal(tag, saved.text) end) end
    end
    S.bankOriginal = nil

    S.bankKey = nil
    S.bankOpen = false
    local _, _, container = GetParts()
    if Valid(container) then pcall(function() container:ForceReposition() end) end
end

local function RowsKey(plates)
    return #plates .. "|" .. tostring(plates[1]) .. "|" .. tostring(plates[#plates])
end

local function ArmShowNotification()
    if Valid(S.bankForm) then return true end
    if not (common and common.GetAddonMainForm) then return false end
    local ok, form = pcall(function() return common.GetAddonMainForm(BANK_FORM) end)
    if not (ok and Valid(form)) then return false end
    pcall(function() form:SetOnShowNotification(true) end)
    if not S.bankShownWidgets then S.bankShownWidgets = {} end
    local name = NameOf(form)
    if name then S.bankShownWidgets[name] = true end
    S.bankForm = form
    return true
end

function S.BANK_IsModern()
    return S.genCfg ~= nil and S.genCfg.bankView == "modern"
end

function S.BANK_Apply()
    if not S.BANK_IsModern() then
        if S.bankOriginal or S.bankFrame then
            if S.bankApplying then return true end
            S.bankApplying = true
            pcall(RestoreClassic)
            S.bankApplying = false
        end
        return true
    end
    if not BankOpen() then return true end
    local form, main, container, inner = GetParts()
    if not Valid(form) then return true end
    return ApplyModern(form, main, container, inner, Children(inner))
end

function S.BANK_Refresh()
    ArmShowNotification()
    if not S.BANK_IsModern() then
        if S.bankOriginal or S.bankFrame then
            if S.bankApplying then return end
            S.bankApplying = true
            pcall(RestoreClassic)
            S.bankApplying = false
        end
        return
    end
    if not BankOpen() then
        if S.bankOpen then
            S.bankOpen = false
            S.bankKey = nil
            S.bankFrameFail = nil

            if not S.bankApplying then
                S.bankApplying = true
                pcall(RestoreClassic)
                S.bankApplying = false
            end
            S.bankOriginal = nil
            DropFrame()
        end
        return
    end
    if S.bankApplying then return end
    S.bankApplying = true
    local ok, err = pcall(function()
        S.bankOpen = true
        local form, main, container, inner = GetParts()
        if not Valid(form) then return end
        local plates = Children(inner)
        if #plates < 1 then return end
        ApplyModern(form, main, container, inner, plates)
        S.bankKey = RowsKey(plates)
    end)
    S.bankApplying = false
    if not ok and S.bankErrorLogged ~= tostring(err) then
        S.bankErrorLogged = tostring(err)
        if common and common.LogError then
            pcall(function() common.LogError("Interfacer", "bank layout: ", tostring(err)) end)
        end
    end
end

function S.BANK_Tick()
    S.BANK_Refresh()
    if BankOpen() and not S.bankDiagDone then
        S.bankDiagDone = true
        pcall(S.BANK_Diagnose)
    end
end

function S.BANK_Init()
    if S.bankInited then return end
    S.bankInited = true
    pcall(function()
        common.RegisterEventHandler(function() S.BANK_Apply() end, APPLY_EVENT)
    end)

    pcall(function()
        common.RegisterEventHandler(function(params)
            if not (params and params.slotType == ITEM_CONT_DEPOSITE) then return end
            S.BANK_Refresh()
        end, "EVENT_CONTAINER_CHANGED")
    end)
    pcall(ArmShowNotification)

    pcall(function()
        common.RegisterEventHandler(function(params)
            local widget = params and params.widget
            if not Valid(widget) then return end
            if not S.BANK_IsModern() then
                if S.bankOriginal or S.bankFrame then S.BANK_Refresh() end
                return
            end
            if not BankOpen() then return end

            if not Valid(S.bankForm) then ArmShowNotification() end
            local form = S.bankForm
            if not Valid(form) then return end
            if Same(widget, form) or IsBelow(widget, form) then
                S.BANK_Refresh()
            end
        end, "EVENT_WIDGET_SHOW_CHANGED")
    end)
end
