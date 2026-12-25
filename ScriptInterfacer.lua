local S = Interfacer_S

local function InitUnifiedFrameHandler()
    if S.isFrameHandlerRegistered then return end
    if not (common and common.RegisterFrameHandler) then return end
    local ok = pcall(function()
        local geometryElapsed = 0
        common.RegisterFrameHandler(function(elapsedMs)
            geometryElapsed = geometryElapsed + (elapsedMs or 0)
            if (S.zoneRealignLeft or 0) > 0 then
                local nowZ = (common and common.GetAbsTimeMs and common.GetAbsTimeMs()) or 0
                if nowZ >= (S.zoneRealignNextMs or 0) then
                    S.zoneRealignLeft = S.zoneRealignLeft - 1
                    S.zoneRealignNextMs = nowZ + 150
                    if S.AlignAllButtonsToCorners then
                        S.AlignAllButtonsToCorners()
                    end
                end
            end
            if geometryElapsed >= 100 then
                geometryElapsed = 0
                if S.questTrigSensorBtn and not S.questTrigSensorBtn:IsVisible()
                    and S.genCfg.hideQuestPanel then
                    S.questTrigSensorBtn:Show(true)
                end
                if S.emotesTrigSensorBtn and not S.emotesTrigSensorBtn:IsVisible()
                    and S.genCfg.hideEmotesPanel then
                    S.emotesTrigSensorBtn:Show(true)
                end
                if S.raidTrigSensorBtn and not S.raidTrigSensorBtn:IsVisible()
                    and S.genCfg.hideRaidPanel then
                    S.raidTrigSensorBtn:Show(true)
                end
            end
            S.frameCount = S.frameCount + 1
            local fc = S.frameCount

            if S.AB_FrameCheck then S.AB_FrameCheck() end
            if S.DRAGBACK_FrameStep then S.DRAGBACK_FrameStep() end
            if S.BAR_GUARD_FrameStep then S.BAR_GUARD_FrameStep() end
            if S.StepChatTweens then S.StepChatTweens() end
            if S.StepPartyMagnetTweens then S.StepPartyMagnetTweens() end

            if S.MMI_FrameStep then S.MMI_FrameStep() end
            if S.SPARK_FrameStep then S.SPARK_FrameStep() end

            if fc % 2 == 0 then
                if S.MM_FrameStep then S.MM_FrameStep() end
            else
                if S.DMG_Tick then S.DMG_Tick() end
            end

            if fc % 3 == 0 then
                if S.PANEL_FrameStep then S.PANEL_FrameStep() end
            elseif fc % 10 == 3 then
                if S.genCfg.autoHidePanels or S.genCfg.hideQuestPanel or S.genCfg.hideEmotesPanel or S.genCfg.hideRaidPanel then
                    S.PollZonesNow()
                end
            end
        end, false)
    end)
    if ok then S.isFrameHandlerRegistered = true end
end

local function OnTick()
        if not S.isMenuBuilt then
            S.BuildLibGUIWindow()
            S.AlignAllButtonsToCorners()
    end
    if not S.isFrameHandlerRegistered then
        InitUnifiedFrameHandler()
        if not S.isFrameHandlerRegistered then
            if S.StepChatTweens then S.StepChatTweens() end
            if S.genCfg.autoHidePanels or S.genCfg.hideQuestPanel or S.genCfg.hideEmotesPanel or S.genCfg.hideRaidPanel then
                S.PollZonesNow()
            end
        end
    end
    S.InitGearButtonHook()
    if S.MM_Tick then S.MM_Tick() end
    if S.WishCrystalTick then pcall(S.WishCrystalTick) end
    if S.AB_Tick then pcall(S.AB_Tick) end
    if S.gearBtnHook and S.gearPassThroughUntilTick and S.gearPassThroughUntilTick > 0 then
        S.gearPassThroughUntilTick = S.gearPassThroughUntilTick - 1
        if S.gearPassThroughUntilTick <= 0 then
            S.gearBtnHook:SetTransparentInput(false)
            S.gearBtnHook:Show(true)
        end
    end
    S.UpdateFpsDisplay()
    if S.SPARK_Tick then S.SPARK_Tick() end
    if S.FX_Tick then S.FX_Tick() end
    if S.BANK_Tick then S.BANK_Tick() end
    S.tickCounter = S.tickCounter + 1
    if S.tickCounter >= 10 then
            S.tickCounter = 0
            S.AlignAllButtonsToCorners()
    end

    if S.PlayerLevel and S.ResetButtonCaches then
        local lvl = S.PlayerLevel()
        if type(lvl) == "number" then
            if S.lastKnownLevel ~= lvl then
                local wasKnown = S.lastKnownLevel ~= nil
                S.lastKnownLevel = lvl
                    if wasKnown then
                        S.ResetButtonCaches("level-tick")
                        S.AlignAllButtonsToCorners()
                    if S.RefreshRowsLayout then S.RefreshRowsLayout(false) end
                end
            end
        end
    end

    if S.wasDraggingRow then
        if DnD and DnD.IsDragging and not DnD.IsDragging() then
            S.FinishDragAndSave()
        else
            S.UpdateLiveDragSpread()
        end
    elseif S.myWindow and S.myWindow:IsVisible() then
        S.RefreshRowsLayout(false)
    end
end

local function StartInterfacer()
    if S.isAddonStarted then return end
    S.isAddonStarted = true
    S.LoadCfg()
    S.InitPingTracker()
    S.DMG_Init()
    S.DisableSystemWidgetsOnce()
    S.BuildLibGUIWindow()
    S.InitGearButtonHook()
    if S.DRAGBACK_Init then S.DRAGBACK_Init() end
    S.UpdateFpsDisplay()
    S.AlignAllButtonsToCorners()
    if S.MM_Init then S.MM_Init() end
    if S.AB_Init then pcall(S.AB_Init) end
    if S.MMI_Init then S.MMI_Init() end
    if S.BANK_Init then S.BANK_Init() end
    if S.PANEL_ApplyVisibility then S.PANEL_ApplyVisibility() end
    InitUnifiedFrameHandler()
    common.RegisterEventHandler(OnTick, "EVENT_SECOND_TIMER")
    common.RegisterEventHandler(function()
        if not S.wasDraggingRow then
            S.AlignAllButtonsToCorners()
        end
    end, "EVENT_DOCK_LIST_CHANGED")
    if S.MM_OnZoneChanged then
        local function OnZoneWithCacheReset()
            if S.BAR_GUARD_ResetCache then S.BAR_GUARD_ResetCache() end
            S.MM_OnZoneChanged()
            S.zoneRealignLeft = 3
            S.zoneRealignNextMs = 0
        end
        common.RegisterEventHandler(OnZoneWithCacheReset, "EVENT_AVATAR_ZONE_CHANGED")
        common.RegisterEventHandler(OnZoneWithCacheReset, "EVENT_AVATAR_CLIENT_ZONE_CHANGED")
        common.RegisterEventHandler(OnZoneWithCacheReset, "EVENT_AVATAR_MAP_CHANGED")
    end

    common.RegisterEventHandler(function()
        S.zoneRealignLeft = 3
        S.zoneRealignNextMs = 0
    end, "EVENT_MISSION_RULES_CHANGED")
    common.RegisterEventHandler(function()
        S.zoneRealignLeft = 3
        S.zoneRealignNextMs = 0
    end, "EVENT_MISSION_RULE_CHANGED")
    if S.PANEL_OnPosConverterChanged then
        common.RegisterEventHandler(S.PANEL_OnPosConverterChanged, "EVENT_POS_CONVERTER_CHANGED")
    end
    if S.PANEL_OnAvatarChanged then
        common.RegisterEventHandler(S.PANEL_OnAvatarChanged, "EVENT_AVATAR_CREATED")
        common.RegisterEventHandler(S.PANEL_OnAvatarChanged, "EVENT_AVATAR_DISPOSED")
    end

    if S.RegisterUIReloadHandler then S.RegisterUIReloadHandler() end

    common.RegisterEventHandler(function(params)
        local unitId = params and params.unitId
        if unitId ~= nil and avatar and avatar.GetId then
            local ok, myId = pcall(avatar.GetId)
            if ok and myId ~= nil and unitId ~= myId then return end
        end
        if S.ResetButtonCaches then S.ResetButtonCaches("level") end
        if S.AlignAllButtonsToCorners then S.AlignAllButtonsToCorners() end
        if S.RefreshRowsLayout then S.RefreshRowsLayout(false) end
    end, "EVENT_UNIT_LEVEL_CHANGED")
end

if avatar and avatar.IsExist and avatar.IsExist() then
    StartInterfacer()
else
    common.RegisterEventHandler(StartInterfacer, "EVENT_AVATAR_CREATED")
end
