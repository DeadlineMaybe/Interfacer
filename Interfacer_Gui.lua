local S = Interfacer_S

function S.ToggleMainSettingsWindow()
    if not (S.myWindow and not (DnD and DnD.IsDragging and DnD.IsDragging())) then return end

    local nowMs = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
    if S.lastWindowToggleMs and (nowMs - S.lastWindowToggleMs) < 250 then return end
    S.lastWindowToggleMs = nowMs
    S.myWindow:Show(not S.myWindow:IsVisible())
    if S.gearBtnHook then
        S.gearBtnHook:SetTransparentInput(true)
        S.gearBtnHook:Show(false)
        S.gearPassThroughUntilTick = 1
    end
    S.ApplyPanelsHoverFade()
end

S.CycleMode = function(key, order, forward)
    local cfg = S.genCfg
    if not cfg or type(key) ~= "string" or type(order) ~= "table" then return end
    local cur = cfg[key]
    local idx = 1
    for i, v in ipairs(order) do
        if v == cur then idx = i break end
    end
    idx = idx + (forward and 1 or -1)
    if idx > #order then idx = 1 elseif idx < 1 then idx = #order end
    cfg[key] = order[idx]
    S.SaveCfg()
    S.RefreshRowsLayout(false)
    if S.PANEL_ApplyVisibility then S.PANEL_ApplyVisibility() end
end

S.BuildLibGUIWindow = function()
    if S.isMenuBuilt or not mainForm then return end
    local lSide, rSide = S.GetPinSides()
    if not lSide or not rSide then return end
    local winDesc = GetAddonWidget("LibGUI_Window", "Window")
    if not winDesc then return end
    mainForm:Show(true)
    local mainBtn = mainForm:GetChildUnchecked("MainButton", false)
    if mainBtn then mainBtn:Show(false) end
    S.myWindow = mainForm:CreateChildByDesc(winDesc)
    if not S.myWindow then return end
    S.isMenuBuilt = true
    local wp = S.myWindow:GetPlacementPlain()
    wp.alignX = WIDGET_ALIGN_CENTER
    wp.alignY = WIDGET_ALIGN_LOW
    wp.posX = 0
    wp.posY = 48
    S.myWindow:SetPlacementPlain(wp)
    S.myWindow:Show(false)
    local hdr = S.myWindow:GetChildChecked("WindowHeader", false)
    if hdr then
        local hdrTxt = hdr:GetChildChecked("HeaderText", false)
        if hdrTxt then hdrTxt:SetVal("value", S.RusWString("Настройка интерфейса")) end
        if DnD and DnD.Init then DnD.Init(S.myWindow, hdr, true) end
    end
    S.mainContainer = S.myWindow:GetChildChecked("Container", false)
    local chkDesc = GetAddonWidget("LibGUI_Main", "ControlCheckBox")
    local grpDesc = GetAddonWidget("LibGUI_Main", "ContainerGroup") or chkDesc
    local baseDesc = GetAddonWidget("LibGUI_Main", "ContainerBase") or chkDesc
    if S.mainContainer and chkDesc then
        S.listCanvas = mainForm:CreateWidgetByDesc(baseDesc)
        S.listCanvas:SetName("DragCanvas")
        local cLbl = S.listCanvas:GetChildUnchecked("Label", false)
        local cBtn = S.listCanvas:GetChildUnchecked("Button", false)
        if cLbl then cLbl:Show(false) end
        if cBtn then cBtn:Show(false) end
        S.listCanvas:Show(true)
        local sharedBtnDesc = S.guiSharedBtnDesc
        if not sharedBtnDesc then
            local sampleRow = mainForm:CreateWidgetByDesc(chkDesc)
            local sampleBtn = sampleRow and sampleRow:GetChildUnchecked("Button", false)
            sharedBtnDesc = sampleBtn and sampleBtn:GetWidgetDesc()
            if sampleRow and sampleRow.DestroyWidget then sampleRow:DestroyWidget() end
            S.guiSharedBtnDesc = sharedBtnDesc
        end

        local lineDesc = S.guiWingLineDesc
        local diamondDesc = S.guiWingDiamondDesc
        if not lineDesc or not diamondDesc then
            local miniHdrDesc = S.GetAddonWidget("MinimapWidgets", "MinimapHeader")
            if miniHdrDesc then
                local okM, tmpM = pcall(mainForm.CreateWidgetByDesc, mainForm, miniHdrDesc)
                if okM and tmpM then
                    local lRef = tmpM:GetChildUnchecked("MinimapHeaderLine", true)
                    local dRef = tmpM:GetChildUnchecked("MinimapHeaderDiamond", true)
                    if lRef and lRef.GetWidgetDesc then lineDesc = lRef:GetWidgetDesc() end
                    if dRef and dRef.GetWidgetDesc then diamondDesc = dRef:GetWidgetDesc() end
                    if tmpM.DestroyWidget then tmpM:DestroyWidget() else tmpM:Show(false) end
                end
            end
            S.guiWingLineDesc = lineDesc
            S.guiWingDiamondDesc = diamondDesc
        end
        local miniHdrDesc = nil

        local function MakeSectionCard(name, btnName, yPos, hSize)
            local card = mainForm:CreateWidgetByDesc(grpDesc)
            S.listCanvas:AddChild(card)
            card:SetName(name)
            card:SetPriority(1)
            card:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = yPos, sizeY = hSize })
            local hLbl = card:GetChildUnchecked("HeaderText", true) or card:GetChildUnchecked("Label", true)
            local gChk = card:GetChildUnchecked("Button", false)
            if gChk then gChk:Show(false) end
            if btnName and sharedBtnDesc then
                local hBtn = mainForm:CreateWidgetByDesc(sharedBtnDesc)
                card:AddChild(hBtn)
                hBtn:SetName(btnName)
                hBtn:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = 0, highPosX = 0, posY = 0, sizeY = S.HEADER_HEIGHT })
                hBtn:SetPriority(30)
                hBtn:SetFade(0.01)
                hBtn:Show(true)
            end
            card:Show(true)
            return card, hLbl
        end

        local function MakeSubHeader(name, btnName, titleText)
            local sub = mainForm:CreateWidgetByDesc(baseDesc)
            S.listCanvas:AddChild(sub)
            sub:SetName(name)
            sub:SetPriority(10)
            sub:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_LOW, posX = S.CHILD_INDENT, highPosX = S.CHILD_INDENT, posY = 0, sizeY = S.SUBHEADER_HEIGHT })
            pcall(function() sub:SetBackgroundColor({ r = 0, g = 0, b = 0, a = 0 }) end)
            local cBtn = sub:GetChildUnchecked("Button", false)
            if cBtn then cBtn:Show(false) end
            local subLbl = sub:GetChildUnchecked("Label", false)
            if not subLbl and chkDesc then
                local lblDesc = S.guiSubHeaderLabelDesc
                if not lblDesc then
                    local tmpC = mainForm:CreateWidgetByDesc(chkDesc)
                    local refL = tmpC and tmpC:GetChildUnchecked("Label", false)
                    if refL and refL.GetWidgetDesc then
                        lblDesc = refL:GetWidgetDesc()
                        S.guiSubHeaderLabelDesc = lblDesc
                    end
                    if tmpC and tmpC.DestroyWidget then tmpC:DestroyWidget() end
                end
                if lblDesc then
                    subLbl = mainForm:CreateWidgetByDesc(lblDesc)
                    if subLbl then sub:AddChild(subLbl) end
                end
            end
            if subLbl then
                subLbl:SetName("SubHeaderLabel")
                subLbl:SetPlacementPlain({ alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_BOTH, posX = 56, sizeX = 140, posY = 0, highPosY = 0 })
                subLbl:SetTransparentInput(true)
                subLbl:SetVal("value", S.RusWString(titleText))
                subLbl:Show(true)
            end
            local function AddWingLine(wName, pl)
                local w = lineDesc and mainForm:CreateWidgetByDesc(lineDesc) or mainForm:CreateWidgetByDesc(baseDesc)
                if not w then return end
                sub:AddChild(w)
                w:SetName(wName)
                w:SetPlacementPlain(pl)
                w:SetTransparentInput(true)
                pcall(function() w:SetBackgroundColor({ r = 0.78, g = 0.64, b = 0.28, a = 0.70 }) end)
                w:Show(true)
            end
            local function AddWingDiamond(wName, pl)
                if not diamondDesc then return end
                local d = mainForm:CreateWidgetByDesc(diamondDesc)
                if not d then return end
                sub:AddChild(d)
                d:SetName(wName)
                d:SetPlacementPlain(pl)
                d:SetTransparentInput(true)
                d:Show(true)
            end
            AddWingLine("LeftWingLine", { alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_CENTER, posX = 6, sizeX = 36, posY = 0, sizeY = 1 })
            AddWingDiamond("LeftWingDiamond", { alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_CENTER, posX = 40, sizeX = 8, posY = 0, sizeY = 8 })
            AddWingDiamond("RightWingDiamond", { alignX = WIDGET_ALIGN_LOW, alignY = WIDGET_ALIGN_CENTER, posX = 186, sizeX = 8, posY = 0, sizeY = 8 })
            AddWingLine("RightWingLine", { alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_CENTER, posX = 192, highPosX = 8, posY = 0, sizeY = 1 })
            if btnName and sharedBtnDesc then
                local dBtn = mainForm:CreateWidgetByDesc(sharedBtnDesc)
                sub:AddChild(dBtn)
                dBtn:SetName(btnName)
                dBtn:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_BOTH, posX = 0, highPosX = 0, posY = 0, highPosY = 0 })
                dBtn:SetPriority(30)
                dBtn:SetFade(0.01)
                dBtn:Show(true)
            end
            sub:Show(true)
            return sub, subLbl
        end

        S.genHeaderRow, S.genHeaderLbl = MakeSectionCard("GroupHeader_Gen", "Btn_GenHeader", S.TOP_PAD, S.HEADER_HEIGHT)

        local function CreateGenCheckRow(rowName, chkName, labelText)
            local r = mainForm:CreateWidgetByDesc(chkDesc)
            if not r then return nil, nil, nil end
            S.listCanvas:AddChild(r)
            r:SetName(rowName)
            r:SetPriority(10)

            pcall(function() r:SetBackgroundColor({ r = 1, g = 1, b = 1, a = 1 }) end)
            local l = r:GetChildUnchecked("Label", false)
            local c = r:GetChildUnchecked("Button", false)
            if l then
                local lp = l:GetPlacementPlain()
                lp.posX = 14
                lp.highPosX = 48
                l:SetPlacementPlain(lp)
                l:SetVal("value", S.RusWString(labelText))
            end
            if c then
                c:SetName(chkName)
                c:SetTransparentInput(false)
            end
            r:Show(true)
            return r, c, l
        end

        S.MarkerModeOrder = { "class", "class_name", "name" }
        S.MarkerModeTitle = {
            ["class"] = "Иконка класса",
            ["class_name"] = "Иконка класса + Никнейм",
            ["name"] = "Никнейм"
        }

        S.BankViewOrder = { "classic", "modern" }
        S.BankViewTitle = {
            ["classic"] = "Классическое",
            ["modern"] = "Современное"
        }

        S.ClassPanelModeOrder = { "off", "classic", "backdrop" }
        S.ClassPanelTitle = {
            ["off"] = "Выключить",
            ["classic"] = "Классическая",
            ["backdrop"] = "С подложкой"
        }

        S.SpellPanelModeOrder = { "classic", "compact", "modern" }
        S.SpellPanelTitle = {
            ["classic"] = "Классическая",
            ["compact"] = "Компактная",
            ["modern"] = "Современная"
        }

        S.DmgModeOrder = { "off", "on", "crit" }
        S.DmgModeTitle = {
            ["off"] = "Выключить",
            ["on"] = "Включить",
            ["crit"] = "Включить только критический"
        }
        S.DmgExpOrder = { "off", "on" }
        S.DmgExpTitle = {
            ["off"] = "Выключить",
            ["on"] = "Включить"
        }

        S.MarkerModeFieldW = 300
        S.MarkerModeGap = 4
        S.MarkerModeBtnW = 26
        S.MarkerModeBtnH = 26
        S.MarkerModeArrowDX = 4
        S.MarkerModeFieldRight = S.MarkerModeBtnW + S.MarkerModeGap

        local function CreateSwitchRow(rowName, labelText, prevName, nextName)
            local r = mainForm:CreateWidgetByDesc(chkDesc)
            if not r then return nil end
            S.listCanvas:AddChild(r)
            r:SetName(rowName)
            r:SetPriority(10)
            pcall(function() r:SetBackgroundColor({ r = 1, g = 1, b = 1, a = 1 }) end)
            local l = r:GetChildUnchecked("Label", false)
            if l then
                local lp = l:GetPlacementPlain()
                lp.posX = 14
                lp.highPosX = 48
                l:SetPlacementPlain(lp)
                l:SetVal("value", S.RusWString(labelText))
            end

            local stone = r:GetChildUnchecked("Button", false)
            if stone then
                stone:SetName(rowName .. "_Stone")
                stone:SetTransparentInput(true)
                stone:Show(false)
            end
            local fieldDesc = S.GetAddonWidget("MenuWidgets", "ModeField")
            local valueW = nil
            if fieldDesc then
                local okF, field = pcall(function() return mainForm:CreateWidgetByDesc(fieldDesc) end)
                if okF and field then
                    r:AddChild(field)
                    field:SetName(rowName .. "_Field")
                    field:SetPlacementPlain({
                        alignX = WIDGET_ALIGN_HIGH, alignY = WIDGET_ALIGN_CENTER,
                        highPosX = S.MarkerModeFieldRight,
                        posY = 0, sizeX = S.MarkerModeFieldW, sizeY = 24
                    })
                    field:SetTransparentInput(true)
                    field:Show(true)
                    valueW = field:GetChildUnchecked("Value", false)
                    if valueW then
                        valueW:SetName(rowName .. "_Value")
                        valueW:SetPlacementPlain({ alignX = WIDGET_ALIGN_BOTH, alignY = WIDGET_ALIGN_BOTH, posX = 6, highPosX = 6, posY = 0, highPosY = 0 })
                        valueW:SetTransparentInput(true)
                        pcall(function()
                            valueW:SetFormat("<body fontsize=\"14\" color=\"0xFFFFFFFF\" outline=\"1\""
                                .. " outlinecolor=\"0xFF000000\" alignx=\"center\" aligny=\"middle\">"
                                .. "<r name=\"value\"/></body>")
                        end)
                        valueW:Show(true)
                    end
                end
            end

            local function AddArrow(desc, name, highPosX)
                if not desc then return nil end
                local okB, b = pcall(function() return mainForm:CreateWidgetByDesc(desc) end)
                if not okB or not b then return nil end
                r:AddChild(b)
                b:SetName(name)
                b:SetPlacementPlain({ alignX = WIDGET_ALIGN_HIGH, alignY = WIDGET_ALIGN_CENTER, highPosX = highPosX, posY = 0, sizeX = S.MarkerModeBtnW, sizeY = S.MarkerModeBtnH })
                b:SetTransparentInput(false)
                b:Show(true)
                return b
            end
            local prevBtn = AddArrow(S.GetAddonWidget("MenuWidgets", "ArrowLeft"), prevName,
                S.MarkerModeBtnW + S.MarkerModeGap + S.MarkerModeFieldW + S.MarkerModeGap - S.MarkerModeArrowDX)
            local nextBtn = AddArrow(S.GetAddonWidget("MenuWidgets", "ArrowRight"), nextName, 0)
            r:Show(true)
            return r, valueW, prevBtn, nextBtn
        end

        S.autoHideRow, S.autoHideChk, S.autoHideLbl = CreateGenCheckRow("Row_AutoHide", "Chk_AutoHidePanels", "Скрывать панели быстрого доступа")
        S.hideQuestRow, S.hideQuestChk, S.hideQuestLbl = CreateGenCheckRow("Row_HideQuestPanel", "Chk_HideQuestPanel", "Скрывать панель заданий")
        S.hideEmotesRow, S.hideEmotesChk, S.hideEmotesLbl = CreateGenCheckRow("Row_HideEmotesPanel", "Chk_HideEmotesPanel", "Скрывать панель эмоций")
        S.hideRaidRow, S.hideRaidChk, S.hideRaidLbl = CreateGenCheckRow("Row_HideRaidPanel", "Chk_HideRaidPanel", "Скрывать панель рейда")
        S.showFpsRow, S.showFpsChk, S.showFpsLbl = CreateGenCheckRow("Row_ShowFpsPing", "Chk_ShowFpsPing", "Отображать счетчик кадров и пинга")
        S.showSparkNameRow, S.showSparkNameChk, S.showSparkNameLbl = CreateGenCheckRow("Row_ShowSparkName", "Chk_ShowSparkName", "Отображать имя персонажа над искрой")
        S.hideEnemyFxRow, S.hideEnemyFxChk, S.hideEnemyFxLbl = CreateGenCheckRow("Row_HideEnemyFx", "Chk_HideEnemyFx", "Отключить ауры и нимбы других игроков")

        S.pnlHeaderRow, S.pnlHeaderLbl = MakeSectionCard("GroupHeader_Pnl", "Btn_PnlHeader", S.GetPnlHeaderY(), S.HEADER_HEIGHT)
        S.classModeRow, S.classModeVal = CreateSwitchRow(
            "Row_ClassPanelMode", "Классовая панель", "Chk_ClassPanelModePrev", "Chk_ClassPanelModeNext")
        S.spellModeRow, S.spellModeVal = CreateSwitchRow(
            "Row_SpellPanelMode", "Панель умений", "Chk_SpellPanelModePrev", "Chk_SpellPanelModeNext")
        S.hideSoulExpRow, S.hideSoulExpChk, S.hideSoulExpLbl = CreateGenCheckRow("Row_HideSoulExpPanel", "Chk_HideSoulExpPanel", "Отключить панель опыта искр")
        S.hideCharExpRow, S.hideCharExpChk, S.hideCharExpLbl = CreateGenCheckRow("Row_HideCharExpPanel", "Chk_HideCharExpPanel", "Отключить панель опыта персонажа")
        S.markerModeRow, S.markerModeVal, S.markerModePrev, S.markerModeNext = CreateSwitchRow(
            "Row_MarkerMode", "Персонажи на мини-карте", "Chk_MarkerModePrev", "Chk_MarkerModeNext")
        S.bankViewRow, S.bankViewVal = CreateSwitchRow(
            "Row_BankView", "Хранилище в банке", "Chk_BankViewPrev", "Chk_BankViewNext")

        S.dmgDisplayRow, S.dmgDisplayChk, S.dmgDisplayLbl = CreateGenCheckRow("Row_DmgDisplay", "Chk_DmgDisplay", "Включить новое отображение урона")
        S.dmgOutDamageRow, S.dmgOutDamageVal = CreateSwitchRow(
            "Row_DmgOutDamage", "Исходящий урон", "Chk_DmgOutDamagePrev", "Chk_DmgOutDamageNext")
        S.dmgOutHealingRow, S.dmgOutHealingVal = CreateSwitchRow(
            "Row_DmgOutHealing", "Исходящее исцеление", "Chk_DmgOutHealingPrev", "Chk_DmgOutHealingNext")
        S.dmgInDamageRow, S.dmgInDamageVal = CreateSwitchRow(
            "Row_DmgInDamage", "Входящий урон", "Chk_DmgInDamagePrev", "Chk_DmgInDamageNext")
        S.dmgInHealingRow, S.dmgInHealingVal = CreateSwitchRow(
            "Row_DmgInHealing", "Входящее исцеление", "Chk_DmgInHealingPrev", "Chk_DmgInHealingNext")
        S.dmgExperienceRow, S.dmgExperienceVal = CreateSwitchRow(
            "Row_DmgExperience", "Опыт персонажа", "Chk_DmgExperiencePrev", "Chk_DmgExperienceNext")

        S.dmgSwitchRows = {
            { row = S.dmgOutDamageRow, val = S.dmgOutDamageVal, key = "dmgOutDamage",
              prev = "Chk_DmgOutDamagePrev", next = "Chk_DmgOutDamageNext",
              order = S.DmgModeOrder, titles = S.DmgModeTitle },
            { row = S.dmgOutHealingRow, val = S.dmgOutHealingVal, key = "dmgOutHealing",
              prev = "Chk_DmgOutHealingPrev", next = "Chk_DmgOutHealingNext",
              order = S.DmgModeOrder, titles = S.DmgModeTitle },
            { row = S.dmgInDamageRow, val = S.dmgInDamageVal, key = "dmgInDamage",
              prev = "Chk_DmgInDamagePrev", next = "Chk_DmgInDamageNext",
              order = S.DmgModeOrder, titles = S.DmgModeTitle },
            { row = S.dmgInHealingRow, val = S.dmgInHealingVal, key = "dmgInHealing",
              prev = "Chk_DmgInHealingPrev", next = "Chk_DmgInHealingNext",
              order = S.DmgModeOrder, titles = S.DmgModeTitle },
            { row = S.dmgExperienceRow, val = S.dmgExperienceVal, key = "dmgExperience",
              prev = "Chk_DmgExperiencePrev", next = "Chk_DmgExperienceNext",
              order = S.DmgExpOrder, titles = S.DmgExpTitle }
        }

        S.groupHeaderRow, S.groupHeaderLbl = MakeSectionCard("GroupHeader_PinMenu", "Btn_GroupHeader", S.GetPinHeaderY(), S.HEADER_HEIGHT)
        S.leftSubHeaderRow = MakeSubHeader("SubHeader_LeftPanel", nil, "Левая панель")

        for _, n in ipairs(S.order) do
            if n == S.RIGHT_HEADER_KEY then
                local rHdr, rLbl = MakeSubHeader("Row_" .. n, "Drag_" .. n, "Правая панель")
                local dBtn = rHdr:GetChildUnchecked("Drag_" .. n, false)
                if dBtn and DnD and DnD.Init then DnD.Init(rHdr, dBtn, false, true) end
                S.rowsByName[n] = { panel = rHdr, lbl = rLbl }
            else
                S.CreateRowWidget(n, chkDesc, S.FindPinBtn(lSide, rSide, n), "", S.rowsByName)
            end
        end

        S.evGroupHeaderRow, S.evGroupHeaderLbl = MakeSectionCard("GroupHeader_Ev", "Btn_EvGroupHeader", S.GetEvHeaderY(), S.HEADER_HEIGHT)
        local evCont = S.GetEventButtonsParent()
        for _, n in ipairs(S.evOrder) do
            local origEv = S.FindEventBtn(lSide, evCont, n)
            S.CreateRowWidget(n, chkDesc, origEv, "Ev", S.evRowsByName)
        end

        S.RefreshRowsLayout(false)
        if S.mainContainer.PushBack then S.mainContainer:PushBack(S.listCanvas) else S.mainContainer:AddChild(S.listCanvas) end
    end

    common.RegisterEventHandler(function()
        if S.myWindow and S.myWindow:IsVisible() then
            S.wasDraggingRow, S.draggedName, S.draggedKind, S.lastTargetSlot = true, nil, nil, nil
        end
    end, "EVENT_DND_PICK_ATTEMPT")
    common.RegisterEventHandler(function()
        if S.wasDraggingRow then S.UpdateLiveDragSpread() end
    end, "EVENT_DND_DRAG_TO")
    common.RegisterEventHandler(function()
        if S.wasDraggingRow then S.FinishDragAndSave() end
    end, "EVENT_DND_DROP_ATTEMPT")

    local closeButton = S.myWindow:GetChildUnchecked("CornerCross", true)
    if closeButton then
        pcall(function() closeButton:SetPriority(500) end)
        pcall(function() closeButton:Show(true) end)
        pcall(function() closeButton:SetTransparentInput(false) end)
    end
    common.RegisterReactionHandler(function(params)

        local w = params and (params.widget or params.sender)

        local wName = ""
        if type(w) == "string" then
            wName = w
        elseif w then
            local okN, nm = pcall(function() return w:GetName() end)
            if okN and type(nm) == "string" then wName = nm end
        end
        if wName == "CornerCross" then
            if S.myWindow then S.myWindow:Show(false) end

            if S.gearBtnHook then
                pcall(function() S.gearBtnHook:SetTransparentInput(false) end)
                pcall(function() S.gearBtnHook:Show(true) end)
                S.gearPassThroughUntilTick = 0
            end
            S.ApplyPanelsHoverFade()
        end
    end, "window_close")

    common.RegisterReactionHandler(function(params)
        if DnD and DnD.IsDragging and DnD.IsDragging() then return end
        local w = params and (params.widget or params.sender)

        local wName = ""
        if type(w) == "string" then
            wName = w
        elseif w then
            local okN, nm = pcall(function() return w:GetName() end)
            if okN and type(nm) == "string" then wName = nm end
        end
        if wName == "" and type(params and params.sender) == "string" then wName = params.sender end
        if wName == "TrigZone_Left" or wName == "TrigZone_Right" or wName == "TrigZone_Quest" or wName == "TrigZone_Emotes" then return end
        if wName == "Btn_GearSettings" then
            S.ToggleMainSettingsWindow()
            return
        elseif wName == "Btn_GenHeader" then S.isGenGroupExpanded = not S.isGenGroupExpanded S.RefreshRowsLayout(false)
        elseif wName == "Btn_PnlHeader" then S.isPnlGroupExpanded = not S.isPnlGroupExpanded S.RefreshRowsLayout(false)
        elseif wName == "Btn_GroupHeader" then S.isGroupExpanded = not S.isGroupExpanded S.RefreshRowsLayout(false)
        elseif wName == "Btn_EvGroupHeader" then S.isEvGroupExpanded = not S.isEvGroupExpanded S.RefreshRowsLayout(false)
        elseif wName == "Chk_AutoHidePanels" then
            S.genCfg.autoHidePanels = not S.genCfg.autoHidePanels
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            S.PollZonesNow()
            S.ApplyPanelsHoverFade()
        elseif wName == "Chk_HideQuestPanel" then
            S.genCfg.hideQuestPanel = not S.genCfg.hideQuestPanel
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            S.UpdateVisualTriggerBoxes(S.lastFullLeftX, S.lastRightWidthX)
            S.PollZonesNow()
            S.ApplyPanelsHoverFade()
        elseif wName == "Chk_HideEmotesPanel" then
            S.genCfg.hideEmotesPanel = not S.genCfg.hideEmotesPanel
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            S.UpdateVisualTriggerBoxes(S.lastFullLeftX, S.lastRightWidthX)
            S.PollZonesNow()
            S.ApplyPanelsHoverFade()
        elseif wName == "Chk_HideRaidPanel" then
            S.genCfg.hideRaidPanel = not S.genCfg.hideRaidPanel
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            S.UpdateVisualTriggerBoxes(S.lastFullLeftX, S.lastRightWidthX)
            S.PollZonesNow()
            S.ApplyPanelsHoverFade()
        elseif wName == "Chk_ClassPanelModePrev" or wName == "Chk_ClassPanelModeNext" then
            local order = S.ClassPanelModeOrder or { "off", "classic", "backdrop" }
            S.CycleMode("classPanelMode", order, wName == "Chk_ClassPanelModeNext")
        elseif wName == "Chk_SpellPanelModePrev" or wName == "Chk_SpellPanelModeNext" then
            local order = S.SpellPanelModeOrder or { "classic", "compact", "modern" }
            S.CycleMode("spellPanelMode", order, wName == "Chk_SpellPanelModeNext")
        elseif wName == "Chk_HideSoulExpPanel" then
            S.genCfg.hideSoulExpPanel = not S.genCfg.hideSoulExpPanel
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            if S.PANEL_ApplyVisibility then S.PANEL_ApplyVisibility() end
        elseif wName == "Chk_HideCharExpPanel" then
            S.genCfg.hideCharExpPanel = not S.genCfg.hideCharExpPanel
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            if S.PANEL_ApplyVisibility then S.PANEL_ApplyVisibility() end
        elseif wName == "Chk_ShowFpsPing" then
            S.genCfg.showFpsPing = not S.genCfg.showFpsPing
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            S.UpdateFpsDisplay()
        elseif wName == "Chk_ShowSparkName" then
            S.genCfg.showSparkName = not S.genCfg.showSparkName
            S.SaveCfg()
            S.RefreshRowsLayout(false)

            if S.SPARK_Apply then S.SPARK_Apply() end
        elseif wName == "Chk_HideEnemyFx" then
            S.genCfg.hideEnemyFx = not S.genCfg.hideEnemyFx
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            if S.FX_Set then S.FX_Set(S.genCfg.hideEnemyFx) end
        elseif wName == "Chk_DmgDisplay" then
            S.genCfg.dmgDisplayOn = not S.genCfg.dmgDisplayOn
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            if S.DMG_Apply then S.DMG_Apply() end
        elseif wName == "Chk_MarkerModePrev" or wName == "Chk_MarkerModeNext" then
            local order = S.MarkerModeOrder or { "class", "class_name", "name" }
            local cur = S.genCfg.minimapMarkerMode or "class"
            if cur == "avatar" then cur = "class_name" end
            local idx = 1
            for i, key in ipairs(order) do
                if key == cur then idx = i break end
            end
            local step = (wName == "Chk_MarkerModeNext") and 1 or -1
            idx = idx + step
            if idx > #order then idx = 1 elseif idx < 1 then idx = #order end
            S.genCfg.minimapMarkerMode = order[idx]
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            if S.MMI_Apply then S.MMI_Apply() end
        elseif wName == "Chk_BankViewPrev" or wName == "Chk_BankViewNext" then
            local order = S.BankViewOrder or { "classic", "modern" }
            local cur = S.genCfg.bankView or "classic"
            local idx = 1
            for i, key in ipairs(order) do
                if key == cur then idx = i break end
            end
            local step = (wName == "Chk_BankViewNext") and 1 or -1
            idx = idx + step
            if idx > #order then idx = 1 elseif idx < 1 then idx = #order end
            S.genCfg.bankView = order[idx]
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            if S.BANK_Apply then S.BANK_Apply() end
        elseif wName == "Chk_MarkerClass" or wName == "Chk_MarkerAvatar" or wName == "Chk_MarkerName" then
            local mode = "class"
            if wName == "Chk_MarkerAvatar" then mode = "class_name" elseif wName == "Chk_MarkerName" then mode = "name" end
            S.genCfg.minimapMarkerMode = mode
            S.SaveCfg()
            S.RefreshRowsLayout(false)
            if S.MMI_Apply then S.MMI_Apply() end
        elseif string.match(wName, "^Chk_Dmg%a+Prev$") or string.match(wName, "^Chk_Dmg%a+Next$") then
            for _, sw in ipairs(S.dmgSwitchRows or {}) do
                if sw.prev == wName or sw.next == wName then
                    local order = sw.order
                    local cur = S.genCfg[sw.key] or order[2] or order[1]
                    local idx = 1
                    for i, key in ipairs(order) do
                        if key == cur then idx = i break end
                    end
                    local step = (wName == sw.next) and 1 or -1
                    idx = idx + step
                    if idx > #order then idx = 1 elseif idx < 1 then idx = #order end
                    S.genCfg[sw.key] = order[idx]
                    S.SaveCfg()
                    S.RefreshRowsLayout(false)
                    if S.DMG_Apply then S.DMG_Apply() end
                    break
                end
            end
        else
            local bName = string.match(wName, "^Chk_(.+)$")
            if bName and S.cfg[bName] ~= nil then
                if S.RowIsUsable and not S.RowIsUsable(bName) then return end
                S.cfg[bName] = not S.cfg[bName]
                S.SaveCfg()
                S.RefreshRowsLayout(false)
                S.AlignAllButtonsToCorners()
                return
            end
            local eName = string.match(wName, "^EvChk_(.+)$")
            if eName and S.evCfg[eName] ~= nil then
                if S.RowIsUsable and not S.RowIsUsable(eName) then return end
                S.evCfg[eName] = not S.evCfg[eName]
                S.SaveCfg()
                S.RefreshRowsLayout(false)
                S.lastFullLeftX = S.AlignEventNotifications(nil, S.lastLeftEndX) or S.lastLeftEndX
                S.UpdateVisualTriggerBoxes(S.lastFullLeftX, S.lastRightWidthX)
                S.ApplyPanelsHoverFade()
            end
        end
    end, "checkbox_click")
end

S.InitGearButtonHook = function()

    if S.gearBtnHook then
        pcall(function() S.gearBtnHook:Show(false) end)
        pcall(function() S.gearBtnHook:SetTransparentInput(true) end)
    end
end
