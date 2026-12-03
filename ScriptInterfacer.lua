local S = Interfacer_S

local function InitUnifiedFrameHandler()
    if S.isFrameHandlerRegistered then return end
    if not (common and common.RegisterFrameHandler) then return end
    local ok = pcall(function()
        local geometryElapsed = 0
        common.RegisterFrameHandler(function(elapsedMs)
            geometryElapsed = geometryElapsed + (elapsedMs or 0)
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
            end
            S.frameCount = S.frameCount + 1
            if S.BAR_GUARD_FrameStep then S.BAR_GUARD_FrameStep() end
            if S.SPARK_FrameStep then S.SPARK_FrameStep() end
            if S.StepChatTweens then S.StepChatTweens() end
            if S.frameCount % 4 == 0 then
                if S.genCfg.autoHidePanels or S.genCfg.hideQuestPanel or S.genCfg.hideEmotesPanel then
                    S.PollZonesNow()
                end
            end
            if S.MM_FrameStep then S.MM_FrameStep() end
            if S.MMI_FrameStep then S.MMI_FrameStep() end
            if S.DMG_Tick then S.DMG_Tick() end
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
            if S.genCfg.autoHidePanels or S.genCfg.hideQuestPanel or S.genCfg.hideEmotesPanel then
                S.PollZonesNow()
            end
        end
    end
    S.InitGearButtonHook()
    if S.MM_Tick then S.MM_Tick() end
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
    if S.tickCounter >= 3 then
        S.tickCounter = 0
        S.AlignAllButtonsToCorners()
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
    S.UpdateFpsDisplay()
    S.AlignAllButtonsToCorners()
    if S.MM_Init then S.MM_Init() end
    if S.MMI_Init then S.MMI_Init() end
    if S.BANK_Init then S.BANK_Init() end
    InitUnifiedFrameHandler()
    common.RegisterEventHandler(OnTick, "EVENT_SECOND_TIMER")
    common.RegisterEventHandler(function()
        if not S.wasDraggingRow then S.AlignAllButtonsToCorners() end
    end, "EVENT_DOCK_LIST_CHANGED")
    if S.MM_OnZoneChanged then
        common.RegisterEventHandler(S.MM_OnZoneChanged, "EVENT_AVATAR_ZONE_CHANGED")
        common.RegisterEventHandler(S.MM_OnZoneChanged, "EVENT_AVATAR_CLIENT_ZONE_CHANGED")
        common.RegisterEventHandler(S.MM_OnZoneChanged, "EVENT_AVATAR_MAP_CHANGED")
    end
end

if avatar and avatar.IsExist and avatar.IsExist() then
    StartInterfacer()
else
    common.RegisterEventHandler(StartInterfacer, "EVENT_AVATAR_CREATED")
end
