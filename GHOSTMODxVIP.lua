-- ==========================================================
--   Decompiled & Cleaned by FreeTop1
--   Telegram : @FreeTitan11
--   Bot      : @Faa2unigabot
--
--                 كسم اي حد هيفك وينسب الفضل لنفسو
-- ==========================================================

local tbl = {}
local G, SL, I, value, value2, value3 = nil
pcall(function()
    G = Game
end)
pcall(function()
    SL = slua
end)
pcall(function()
    I = import
end)
pcall(function()
    value = pcall
end)
pcall(function()
    value2 = require
end)
pcall(function()
    value3 = print
end)
tbl.G = G
tbl.SL = SL
tbl.I = I
tbl["PC"] = value or pcall
tbl["R"] = value2 or require
local str = "PR"
local value4 = value3
    or function()

end
tbl[str] = value4
tbl.ok = true
tbl.full_ok = G ~= nil and SL ~= nil and I ~= nil

local function slog(a)
    tbl.PC(tbl.PR, "[BR] " .. tostring(a))
end

tbl.slog = slog
slog("protection v5 ready. full_ok=" .. tostring(tbl.full_ok))
slog("  Game=" .. tostring(G))
slog("  slua=" .. tostring(SL))
slog("  import=" .. tostring(I))
slog("  pcall=" .. tostring(value))
slog("  require=" .. tostring(value2))
slog("  Client="
        .. tostring((function()
        local value = nil
        pcall(function()
            value = Client
        end)
        return value
        end)()))
_G["[BR] ProtectionLoaded"] = true
if tbl.full_ok then
    if debug then
        if debug.getinfo then
            local ok, result = pcall(debug.getinfo, I, "S")
            if ok then
                if result then
                    slog("  import.what=" .. tostring(result.what))
                end
            end
        end
    end
end
local result = (function()
    local tbl = { ServerRPC = {}, ClientRPC = {}, MulticastRPC = {}, LuaEventContainer = {} }
    tbl.ServerRPC.ServerRPC_NearDeathGiveupRescue = { Reliable = true, Params = {} }
    tbl.ServerRPC.ServerRPC_CarryDeadBox = { Reliable = true, Params = { UEnums.EPropertyClass.Object } }
    tbl.ServerRPC.RPC_Server_GmPlayAction = { Reliable = true, Params = { UEnums.EPropertyClass.Int } }
    tbl.MulticastRPC.MulticastRPC_GmPlayAction = { Reliable = true, Params = { UEnums.EPropertyClass.Int } }
    tbl.ClientRPC.RPC_Client_SetShouldCheckPassWall = {
        Reliable = true, Params = { UEnums.EPropertyClass.Bool }
    }
    local result = import("ENetRole")
    local result2 = import("EPawnState")
    local result3 = import("ECharacterHideMovementAcive")
    local result4 = import("ESpecialMovementType")
    local result5 = import("ESpiderSwingMoveState")
    local result6 = import("ESurviveWeaponPropSlot")
    local result7 = import("EParachuteState")
    local result8 = import("EMovementMode")
    local result9 = import("EStateType")
    local result10 = import("ESTEPoseState")
    local result11 = import("EGameModeType")
    local result12 = import("STExtraGameStateBase")
    local result13 = import("KismetSystemLibrary")
    local result14 = import("STExtraBlueprintFunctionLibrary")
    local result15 = require("GameLua.GameCore.Data.GameplayData")
    local result16 = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
    local result17 = require("GameLua.Mod.BaseMod.GamePlay.Config.MatchModeIdsConfig")

    function tbl.ctor(_)

    end

    function tbl:_PostConstruct()
        tbl.__super._PostConstruct(self)
        self:InitAddSpecialMoveInfo()
        self.bCanNearDeathGiveup = true
        print(bWriteLog and "BRPlayerCharacterBase:_PostConstruct bCanNearDeathGiveup true")
    end

    function tbl:ReceiveBeginPlay()
        tbl.__super.ReceiveBeginPlay(self)
        self:AddControlEvent(self, "MovementModeChangedDelegate", self.HandleOnMovementModeChangedNew, self)
        if self:HasAuthority() and self:CheckAddCheckFallingDistanceComponent() then
            local result2 = import("CheckFallingDistanceComponent")
            if slua.isValid(result2) and not slua.isValid(self:GetComponentByClass(result2)) then
                print(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay Add CheckFallingDistanceComponent")
                Game:AddComponent(result2, self, "CheckFallingDistanceComponent")
            end
        end
        if slua.isValid(self.STCharacterMovement) then
            self.STCharacterMovement.bPositiveBlowUp = true
        end
        if self.Role == result.ROLE_AutonomousProxy then
            self:AddControlEvent(self, "OnPawnStateDisabled", self.OnPawnStateChange, self)
            self:AddControlEvent(self, "OnPawnStateEnabled", self.OnPawnStateChange, self)
            self:AddControlEventConditionOnly(self, "OnAttrChangeEventDelegate", { AttrName = { "bCanSelfRescue" } },
                self.CharacterAttrChangeEvent, self)
        end
        if Client then
            printf(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay, PlayerKey:%u ", self.PlayerKey)
            result15.AddCharacter(self.Object)
        else
            self:AddCommonEventWithConditions(EVENTTYPE_INGAME_NORMAL, EVENTID_GAME_MODE_STATE_CHANGE,
                { [1] = "FinishedState" }, self.HandleFinishedState, self)
            self:AddControlEvent(self, "OnPawnRespawnDelegate", self.OnRespawnRehideCheck, self)
        end
    end

    function tbl:CharacterAttrChangeEvent(b, c, d)
        tbl.__super.CharacterAttrChangeEvent(self, b, c, d)
        if self.Object ~= b then
            return
        end
        if self.Role ~= result.ROLE_AutonomousProxy or c ~= "bCanSelfRescue" then
            return
        end
        local playerControllerSafety = self:GetPlayerControllerSafety()
        if slua.isValid(playerControllerSafety) then
            playerControllerSafety:BroadcastUIMessage("UIMsg_CanSelfRescue", 0, "", "")
        end
    end

    function tbl:OnPawnStateChange(b)
        print("BRPlayerCharacterBase:OnPawnStateChange:", b)
        if b ~= result2.SwitchPP then
            return
        end
        local playerControllerSafety = self:GetPlayerControllerSafety()
        if slua.isValid(playerControllerSafety) then
            playerControllerSafety:BroadcastUIMessage("UIMsg_FPPModeChange", 0, "", "")
        end
    end

    function tbl:HandleFinishedState()
        print(bWriteLog and "BRPlayerCharacterBase:HandleFinishedState", self.STCharacterMovement)
        if slua.isValid(self.STCharacterMovement)
                and self.STCharacterMovement.SetDynamicSimpleQueryConfigDisable then
            local result = import("EDynamicSimpleQueryConfigDisableMask")
            self.STCharacterMovement:SetDynamicSimpleQueryConfigDisable(result.Bit0, true)
        end
    end

    function tbl:OnRespawnRehideCheck()
        if self:GetEnsure() then
            self:AddGameTimer(0.5, false,
                function()
                    if not slua.isValid(self.Object) then
                        return
                    end
                    if not self:HasState(result2.InPlane) then
                        return
                    end
                    self:SetCharacterHideInGame(true, true, true, 1, result3.Normal)
                    print(bWriteLog and "BRPlayerCharacterBase:OnRespawnRehideCheck re-hide AI on plane, PlayerKey:", self.PlayerKey)
            end)
            return
        else
            return
        end
    end

    function tbl.CheckAddCheckFallingDistanceComponent(_)
        if not CGameMode or not CGameMode.GameModeType or not CGameState or not CGameState.GameModeID then
            return false
        end
        local GameModeType = CGameMode.GameModeType
        local result = tonumber(CGameState.GameModeID)
        local ok = GameModeType == result11.ETypicalGameMode
            or GameModeType == result11.EFourInOneGameMode
            or GameModeType == result11.EHeavyWeaponGameMode
        local ok2 = not result17[result]
        print(bWriteLog and bWriteLog and "BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent:", GameModeType, result, ok, ok2)
        return ok and ok2
    end

    function tbl:LuaHandleParachuteStateChanged(b, c)
        tbl.__super.LuaHandleParachuteStateChanged(self, b, c)
        if Client then
            return
        end
        local playerControllerSafety = self:GetPlayerControllerSafety()
        if not slua.isValid(playerControllerSafety) or not playerControllerSafety.CheckParachuteOpenFeature then
            return
        end
        if c == result7.PS_Opening then
            if playerControllerSafety.CheckParachuteOpenFeature.SatrtCheckShowParachuteCloseUI then
                playerControllerSafety.CheckParachuteOpenFeature:SatrtCheckShowParachuteCloseUI()
            end
        elseif c == result7.PS_None then
            if playerControllerSafety.CheckParachuteOpenFeature.RecoverParachuteOpenParam then
                playerControllerSafety.CheckParachuteOpenFeature:RecoverParachuteOpenParam()
            end
            if playerControllerSafety.CheckParachuteOpenFeature.ClearTimerAndState then
                playerControllerSafety.CheckParachuteOpenFeature:ClearTimerAndState()
            end
        end
    end

    function tbl:OnLanded()
        printf("BRPlayerCharacterBase:OnLanded PlayerKey:%d", self.PlayerKey)
        if self.HandleOnLanded then
            self:HandleOnLanded(-1)
        end
        if Client then
            return
        end
        local playerControllerSafety = self:GetPlayerControllerSafety()
        if not slua.isValid(playerControllerSafety) or not playerControllerSafety.CheckParachuteOpenFeature then
            return
        end
        if playerControllerSafety.CheckParachuteOpenFeature.ClearTimerAndState then
            playerControllerSafety.CheckParachuteOpenFeature:ClearTimerAndState()
        end
        if playerControllerSafety.CheckParachuteOpenFeature.ResetCheckShowUI then
            playerControllerSafety.CheckParachuteOpenFeature:ResetCheckShowUI()
        end
    end

    function tbl:ReceiveEndPlay(b)
        tbl.__super.ReceiveEndPlay(self, b)
        if Client then
            result15.RemoveCharacter(self.Object)
        end
    end

    function tbl.IsWarGameMode(_)
        local gameState = result15:GetGameState()
        if not slua.isValid(gameState) or not Game:IsClassOf(gameState, result12) then
            return false
        end
        return gameState.GameModeType == result11.EWarGameMode
    end

    function tbl:BPOnRecycled()
        print(bWriteLog and string.format("%s BPOnRecycled()", Game:GetPlainName(self.Object)))
        if Client then
            self:ResetMeshRelativeLocationAndRotation()
        end
    end

    function tbl:BPOnRespawned()
        print(bWriteLog and string.format("%s BPOnRespawned()", Game:GetPlainName(self.Object)))
        if Client then
            self:ResetMeshRelativeLocationAndRotation()
        end
    end

    function tbl:ReceiveOnRecycle()
        print(bWriteLog and string.format("%s IReusable:ReceiveOnRecycle()", Game:GetPlainName(self.Object)))
        if Client then
            self:ResetMeshRelativeLocationAndRotation()
            result15.RemoveCharacter(self.Object)
        end
    end

    function tbl:ReceiveOnSpawn()
        print(bWriteLog and string.format("%s IReusable:ReceiveOnSpawn()", Game:GetPlainName(self.Object)))
        if Client then
            self:ResetMeshRelativeLocationAndRotation()
            result15.AddCharacter(self.Object)
        end
    end

    function tbl:ResetMeshRelativeLocationAndRotation()
        if not Game:IsValid(self.Object) or not Game:IsValid(self.Mesh) then
            return
        end
        local result = FRotator(0, -90, 0)
        local result2 = FVector(0, 0, 0)
        if self.Mesh.K2_SetRelativeRotation then
            self.Mesh:K2_SetRelativeRotation(result, false, nil, false)
        end
        self:CacheInitialMeshOffset(result2, result)
        local RelativeRotation = self.Mesh.RelativeRotation
        local BaseRotationOffset = self.BaseRotationOffset
        local result3 = Game:QuatToRotator(BaseRotationOffset)
        local print2 = print
        local bWriteLog2 = bWriteLog
        if not bWriteLog2 then
            print2(bWriteLog2)
            return
        end
        print2(bWriteLog
                and string.format("%s ResetMeshRelativeLocationAndRotation() Mesh.RelativeRotation: %s %s %s   Pawn.BaseRotationOffset:%s %s %s ", Game:GetPlainName(self.Object), tostring(RelativeRotation.Pitch),
                tostring(RelativeRotation.Yaw), tostring(RelativeRotation.Roll), tostring(result3.Pitch),
                tostring(result3.Yaw), tostring(result3.Roll)))
    end

    function tbl:HandleOnMovementModeChangedNew()
        print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged11")
        if Game:IsValid(self.STCharacterMovement)
                and self.STCharacterMovement.MovementMode == result8.MOVE_Swimming
                and self:CheckBaseIsMoveable() then
            print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged22")
            self.CharacterMovement:SetBase(nil, "", true)
        end
        if self.Role ~= result.ROLE_AutonomousProxy
                or not Game:IsValid(self.STCharacterMovement)
                or self.STCharacterMovement.MovementMode ~= result8.MOVE_Walking
                or not UIManager.UI_Config_InGame.ParachuteOpenUI then
            return
        end
        print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChangedNew CloseUI")
        UIManager.CloseUI(UIManager.UI_Config_InGame.ParachuteOpenUI)
    end

    function tbl.BPOnMissPlayerDamageRecord(_)

    end

    function tbl:PreAttachedToVehicle()
        if not result13.IsDedicatedServer(self) then
            return
        end
        local playerControllerSafety = self:GetPlayerControllerSafety()
        if not slua.isValid(playerControllerSafety) then
            return
        end
        local CharacterAvatarComp2_BP = self.CharacterAvatarComp2_BP
        if not slua.isValid(CharacterAvatarComp2_BP) then
            return
        end
        local result = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil"):ChangeVehicleSkinByClothes(playerControllerSafety,
            CharacterAvatarComp2_BP)
        local result2 = import("ESTExtraVehicleShapeType")
        if not result or import("AvatarUtils").GetVehicleShapeBySkinID(result) ~= result2.VST_Horse then
            return
        end
        local playerStateSafety = self:GetPlayerStateSafety()
        if not slua.isValid(playerStateSafety) then
            return
        end
        print(bWriteLog and "  BRPlayerCharacterBase:PreAttachedToVehicle. changedVehicleId: " .. tostring(result))
        playerStateSafety:AddGeneralCount(468, 1, false)
    end

    function tbl:ParachuteJump()
        local controllerSafety = self:GetControllerSafety()
        if not slua.isValid(controllerSafety) then
            return
        end
        if self:GetEnsure() then
            EventSystem:postEvent(EVENTTYPE_INGAME_NORMAL, EVENTID_AI_CALL_PARACHUTE_JUMP, self.Object)
            print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump AI JUMP over, Loc=", tostring(((self:K2_GetActorLocation())):ToString()))
        else
            if controllerSafety:GetCurrentStateType() ~= result9.State_ParachuteJump
                    and controllerSafety:GetCurrentStateType() ~= result9.State_ParachuteOpen then
                self:SwitchPoseState(result10.Stand, true, true, true, false)
                controllerSafety:ReInitParachuteItem()
                controllerSafety:ServerChangeStatePC(result9.State_ParachuteJump)
            end
            print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump over")
        end
    end

    function tbl:OnMovementBaseChangedEvent(b, c, d)
        if b ~= self.Object then
            return
        end
        print(bWriteLog and string.format("BRPlayerCharacterBase:OnMovementBaseChangedEvent %s, Base: %s -> %s", b, d, c))
        local medievalCraneFromBase = self:GetMedievalCraneFromBase(c)
        if not medievalCraneFromBase or not medievalCraneFromBase.AddCharacter then
            local medievalCraneFromBase2 = self:GetMedievalCraneFromBase(d)
            if medievalCraneFromBase2 and medievalCraneFromBase2.RemoveCharacter then
                medievalCraneFromBase2:RemoveCharacter(self.Object)
            end
        else
            medievalCraneFromBase:AddCharacter(self.Object)
        end
    end

    function tbl.GetMedievalCraneFromBase(_, b)
        if not slua.isValid(b) or not b.GetOwner then
            return
        end
        local owner = b:GetOwner()
        if not slua.isValid(owner) then
            return
        end
        if owner.AddCharacter then
            return owner
        else
            return
        end
    end

    function tbl:CheckForbidFlaregun()
        local playerStateSafety = self:GetPlayerStateSafety()
        if not slua.isValid(playerStateSafety) then
            return false
        end
        if playerStateSafety.CanUseFlaregun ~= false or not self:IsLocallyControlled() then
            return not playerStateSafety.CanUseFlaregun
        end
        local playerControllerSafety = self:GetPlayerControllerSafety()
        if slua.isValid(playerControllerSafety) then
            playerControllerSafety:DisplayGameTipWithMsgID(48532)
        end
        return not playerStateSafety.CanUseFlaregun
    end

    function tbl:ServerRPC_NearDeathGiveupRescue()
        self:HandleNearDeathGiveupRescue()
    end

    function tbl:HandleNearDeathGiveupRescue()
        local NearDeatchComponent = self.NearDeatchComponent
        if not self:IsNearDeath() or not slua.isValid(NearDeatchComponent) or self.bCanNearDeathGiveup ~= true then
            return
        end
        local playerStateSafety = self:GetPlayerStateSafety()
        if slua.isValid(playerStateSafety) then
            playerStateSafety:AddGeneralCount(1613, 1, false)
        end
        NearDeatchComponent:TriggerGotoDieExplictly(self.Object)
    end

    function tbl:RPC_Server_GmPlayAction(b)
        log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction.  actionId: " .. tostring(b))
        if not result14.IsDevelopment() then
            return
        end
        log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction. IsDevelopment actionId: " .. tostring(b))
        self:MulticastRPC_GmPlayAction(b)
    end

    function tbl:MulticastRPC_GmPlayAction(b)
        if not Client then
            return
        end
        log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction.  actionId: " .. tostring(b))
        local playEmoteComponent = self:GetPlayEmoteComponent()
        if not slua.isValid(playEmoteComponent) then
            return
        end
        require("common.log_filter").SetLogTreeEnable(true)
        local tableData = CDataTable.GetTableData("EmoteBPTable", b)
        if not tableData then
            return
        end
        local Path = tableData.Path
        local object = slua.loadObject(Path)
        local Array = slua.Array(UEnums.EPropertyClass.Struct, import("/Script/CoreUObject.SoftObjectPath"))
        local result = object()
        playEmoteComponent:OnLoadEmoteAssetBegin(result, b, Array, "")
        log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction. assetsArray:Num(): " .. tostring(Array:Num()))
        local LuaArrayToTable = FuncUtil.LuaArrayToTable(Array)
        local result2 = require("common.asset_util")

        local function fn28()
            playEmoteComponent:OnLoadEmoteAssetEnd(result, b, 0)
        end

        result2.GetAssetsArrayAsyncParallel(LuaArrayToTable, fn28)
    end

    function tbl:RPC_Client_SetShouldCheckPassWall(bServerSyncShouldCheckPassWall)
        print(bWriteLog and "BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall " .. tostring(bServerSyncShouldCheckPassWall))
        if slua.isValid(self.ParachuteComponent) then
            self.ParachuteComponent.bServerSyncShouldCheckPassWall = bServerSyncShouldCheckPassWall
        end
    end

    function tbl:OnPlayerEnterCarryBoxState()
        self.Super:OnPlayerEnterCarryBoxState()
        local playerNameSafety = self:GetPlayerNameSafety()
        print(bWriteLog
                and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerEnterCarryBoxState Role:%s PlayerKey:%s Name:%s", tostring(self.Role), tostring(self.PlayerKey),
                tostring(playerNameSafety)))
        if self.CarryDeadBoxFeature then
            self.CarryDeadBoxFeature:OnPlayerEnterCarryBoxState()
        end
    end

    function tbl:OnPlayerLeaveCarryBoxState(b)
        self.Super:OnPlayerLeaveCarryBoxState(b)
        local playerNameSafety = self:GetPlayerNameSafety()
        print(bWriteLog
                and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState Role:%s PlayerKey:%s Name:%s bInIsInterrupt:%s", tostring(self.Role), tostring(self.PlayerKey),
                tostring(playerNameSafety), tostring(b)))
        if self.CarryDeadBoxFeature then
            self.CarryDeadBoxFeature:OnPlayerLeaveCarryBoxState(b)
        end
    end

    function tbl:ServerRPC_CarryDeadBox(b)
        if slua.isValid(b) and Game:IsClassOf(b, import("/Script/ShadowTrackerExtra.PlayerTombBox")) and self.CarryDeadBoxFeature then
            self.CarryDeadBoxFeature:CarryDeadBox(b)
        end
    end

    function tbl:SetAreaID(b)
        self:SetAttrValue("AreaID", b, -1)
    end

    function tbl:GetAreaID()
        return math.floor(self:GetAttrValue("AreaID") + 0.5)
    end

    function tbl:CannotChangeIntoPetSpectator()
        print(bWriteLog and "BRPlayerCharacterBase:CannotChangeIntoPetSpectator")
        return self.bCannotChangeIntoPetSpectator
    end

    function tbl:DoModChangeToBT()
        print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s", tostring(self.PlayerKey)))
        if not self:HasState(result2.SpecialSuit) then
            return
        end
        self:TriggerEntrySkillWithID(4301101, true)
        print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s, HasState(EPawnState.SpecialSuit)", tostring(self.PlayerKey)))
    end

    function tbl:SwitchCameraToParachuteOpening()
        print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening")
        self.Super:SwitchCameraToParachuteOpening()
        if not self.ParachuteFormation
                or not self.ParachuteFormation.ShouldApplyFormationCamera
                or not self.ParachuteFormation:ShouldApplyFormationCamera() then
            return
        end
        self.ParachuteFormation:OverlayFormationCameraParams()
        print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening - Formation camera overlaid")
    end

    function tbl:SwitchCameraToParachuteFalling()
        print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling")
        self.Super:SwitchCameraToParachuteFalling()
        if not self.ParachuteFormation
                or not self.ParachuteFormation.ShouldApplyFormationCamera
                or not self.ParachuteFormation:ShouldApplyFormationCamera() then
            return
        end
        self.ParachuteFormation:OverlayFormationCameraParams()
        print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling - Formation camera overlaid")
    end

    function tbl:SwitchCameraToNormal()
        print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToNormal")
        self.Super:SwitchCameraToNormal()
        if self.ParachuteFormation and self.ParachuteFormation.OnLandingClearFormationCamera then
            self.ParachuteFormation:OnLandingClearFormationCamera()
        end
    end

    function tbl:SwitchWeaponCheck(b, c)
        if self:HasState(result2.AttachToOther) then
            local weaponBySlot = self:GetWeaponBySlot(b)
            if slua.isValid(weaponBySlot) then
                local weaponID = weaponBySlot:GetWeaponID()
                local currentConfig = result16.GetCurrentConfig("AttachToOtherConfig")
                if currentConfig
                        and currentConfig.CheckIsWeaponInBlackList
                        and currentConfig.CheckIsWeaponInBlackList(weaponID) then
                    print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck not allow switch weapon in AttachToOther, WeaponID: " .. tostring(weaponID))
                    local playerControllerSafety = self:GetPlayerControllerSafety()
                    if Client
                            and slua.isValid(playerControllerSafety)
                            and playerControllerSafety.Role == result.ROLE_AutonomousProxy then
                        playerControllerSafety:DisplayGameTipWithMsgID(47306)
                    end
                    return false
                end
            end
        end
        if not self:HasState(result2.WebSwing)
                or b == result6.SWPS_None
                or not slua.isValid(self.STCharacterMovement) then
            return self.Super:SwitchWeaponCheck(b, c)
        end
        local specialMoveObjBySpecialMoveType = self.STCharacterMovement:GetSpecialMoveObjBySpecialMoveType(result4.SPECIAL_MOVE_SpiderSwing)
        if not slua.isValid(specialMoveObjBySpecialMoveType) then
            return self.Super:SwitchWeaponCheck(b, c)
        end
        local curMoveState = specialMoveObjBySpecialMoveType:GetCurMoveState()
        if curMoveState ~= result5.Launching and curMoveState ~= result5.Swinging then
            return self.Super:SwitchWeaponCheck(b, c)
        end
        print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck blocked by SpiderSwing state: " .. tostring(curMoveState))
        return false
    end

    local tbl2 = { [12219601] = 22010089 }
    local IsFITVersion = require("client.slua.config.ClientMacros.PublishRegionMacros").IsFITVersion()

    local function fn27(a)
        local item = tbl2[a]
        if not item or item == a then
            return a
        end
        local result = require("client.common.model_util")
        local bpid = result.GetBPID(item)
        local value = a
        if bpid and 0 < bpid and result.IsBattleItemHandleExist("Emote", bpid, false, false) then
            value = item
        end
        print(bWriteLog
                and string.format("BRPlayerCharacterBase 11 ResolveEmoteResID ItemID:%s, FxID:%s, FxBPID:%s, ResID:%s", tostring(a), tostring(item), tostring(bpid), tostring(value)))
        if not IsFITVersion or value ~= 12219601 then
            return value
        end
        print(bWriteLog and "BRPlayerCharacterBase ResolveEmoteResID 12219601 to 12222069")
        return 12222069
    end

    function tbl:GetEmoteHandlePath(b)
        local result = fn27(b)
        if self.Super then
            return self.Super:GetEmoteHandlePath(result)
        end
        local result2 = require("client.common.model_util")
        local bpid = result2.GetBPID(result)
        if not bpid or bpid <= 0 then
            return ""
        end
        return result2.GetPath("Emote", bpid, false, false) or ""
    end

    function tbl:GetEmoteHandle(b)
        local result = fn27(b)
        if self.Super then
            return self.Super:GetEmoteHandle(result)
        end
        local result2 = require("client.common.model_util")
        local bpid = result2.GetBPID(result)
        if not bpid or bpid <= 0 then
            return nil
        end
        local class = result2.GetClass("Emote", bpid, false, false)
        if not class then
            return nil
        end
        local result3 = class()
        if slua.isValid(result3) then
            return result3
        else
            return nil
        end
    end

    local result18 = require("class")
    local result19 = result18(require("GameLua.GameCore.Framework.CharacterBase"), nil, tbl)
    return require("combine_class").DeclareFeature(result19,
        {
            { SkyTransition = "GameLua.Mod.BaseMod.Gameplay.Feature.SkyControl.PlayerCharacterSkyTransitionFeature" },
            { CarryDeadBoxFeature = "GameLua.Mod.Library.GamePlay.Feature.CarryDeadBoxFeature" },
            { SpecialSuitFeature = "GameLua.Mod.Library.GamePlay.Feature.SpecialSuitFeature" },
            { TeleportPawnFeature = "GameLua.Mod.Library.GamePlay.Feature.TeleportPawnFeature" },
            { LifterControl = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.CharacterLifterControlFeature" },
            { FinalKillEffect = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.PlayerCharacterFinalKillEffectFeature" },
            { CampFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.Camp.PlayerCharacterCampFeature" },
            { BuildAircraftVehicleFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.PlayerCharacterBuildVehicleFeature" },
            { UnifiedBuildVehicleFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.UnifiedBuildVehicleFeature" },
            { CommonBornlandTransformFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.HeroPropFeature.CommonBornlandTransformFeature" },
            { ParachuteFormation = "GameLua.Mod.BaseMod.GamePlay.Feature.ParachuteFormationFeature" },
            { ParachuteSprint = "GameLua.Mod.BaseMod.GamePlay.Feature.Parachute.ParachuteSprintFeature" },
            { GeneralShowSpotFeature = "GameLua.Mod.BRMod.Gameplay.Feature.PlayerCharacterGeneralShowSpotFeature" },
            { FPPAnimMonitor = "GameLua.Mod.BaseMod.GamePlay.Feature.Player.FPPAnimMonitorFeature" },
        },
    "BRPlayerCharacterBase")
end)()
do
    local LunarAllBoneRuntime = {
        Version = "Lunar.AllBoneDataMap.Research.4",
        Enabled = true,
        Stopped = false,
        Pending = false,
        Interval = 1.0,
        Budget = 4,
        MaxBones = 256,
        Records = {},
        Retired = {},
        Queue = {},
        Cursor = 1,
        RetireCursor = 1,
        BoneCache = setmetatable({}, { __mode = "k" }),
        Unsupported = {},
        Stats = {
            Pumps = 0,
            Scans = 0,
            Discovered = 0,
            Changed = 0,
            Rebuilds = 0,
            Restored = 0,
            Conflicts = 0,
            Errors = 0,
            Complete = 0,
            BoneReads = 0,
            DestroyedRecords = 0,
        },
    }

    local function fn5(a, b)
        if a == nil then
            return nil
        end
        local ok, result = pcall(function()
            return a[b]
        end)
        if ok then
            return result
        else
            return
        end
    end

    local function fn6(a, b, ...)
        local result = fn5(a, b)
        if type(result) ~= "function" then
            return false, nil
        end
        local ok, result2, result3 = pcall(result, a, ...)
        if not ok or result2 ~= false then
            return ok, result2, result3
        else
            return false, "native method returned false"
        end
    end

    local function fn7(a)
        local value = slua and slua.isValid
        if a == nil or type(value) ~= "function" then
            return false
        end
        local ok, result = pcall(value, a)
        return ok and result == true
    end

    local function fn8(LastUnsupported)
        LunarAllBoneRuntime.Unsupported[LastUnsupported] = (LunarAllBoneRuntime.Unsupported[LastUnsupported]
                or 0)
            + 1
        LunarAllBoneRuntime.LastUnsupported = LastUnsupported
    end

    local function fn9(a, b)
        LunarAllBoneRuntime.Stats.Errors = LunarAllBoneRuntime.Stats.Errors + 1
        LunarAllBoneRuntime.LastError = a .. ": " .. tostring(b)
    end

    local result2 = rawget(_G, "LunarAllBoneRuntime")
    if result2 then
        local result3 = fn5(result2, "Cleanup")
        if type(result3) == "function" then
            local ok, result4 = pcall(result3)
            if not ok or result4 == false then
                LunarAllBoneRuntime.Enabled = false
                fn9("prior map cleanup", result4)
            end
        else
            LunarAllBoneRuntime.Enabled = false
            fn8("prior map cleanup missing")
        end
    end
    local result3 = rawget(_G, "LunarHeadshotRuntime")
    if result3 then
        local result4 = fn5(result3, "Cleanup")
        if type(result4) == "function" then
            local ok, result5 = pcall(result4)
            if not ok or result5 == false then
                LunarAllBoneRuntime.Enabled = false
                fn9("prior geometry cleanup", result5)
            end
        else
            LunarAllBoneRuntime.Enabled = false
            fn8("prior geometry cleanup missing")
        end
    end
    local ok, result4 = pcall(require, "GameLua.GameCore.Data.GameplayData")
    if not ok then
        LunarAllBoneRuntime.Enabled = false
        fn9("GameplayData", result4)
    end
    local value5, value6 = nil

    local function fn10()
        if value5 ~= nil then
            return true
        end
        if value6 == nil then
            local ok, result = pcall(import, "EAvatarDamagePosition")
            if ok then
                value6 = result
            end
        end
        local result = fn5(value6, "BigHead")
        if type(result) ~= "number" or result ~= result then
            fn8("BigHead enum unavailable")
            return false
        end
        value5 = result
        LunarAllBoneRuntime.Head = value5
        return true
    end

    fn10()
    local ok2, result5 = pcall(require, "common.time_ticker")
    if not ok2 then
        result5 = nil
    end

    local function fn11()
        local value = slua and slua.getWorld
        if type(value) ~= "function" then
            return
        end
        local ok, result = pcall(value)
        if ok then
            return result
        else
            return
        end
    end

    local function fn12()
        local result = fn5(result4, "GetPlayerCharacter")
        if type(result) == "function" then
            local ok, result2 = pcall(result)
            if ok and fn7(result2) then
                return result2
            end
        end
        local result2 = fn5(result4, "GetLocalCharacter")
        if type(result2) ~= "function" then
            return
        end
        local ok, result3 = pcall(result2)
        if not ok or not fn7(result3) then
            return
        else
            return result3
        end
    end

    local function fn13(a, b)
        if not fn7(a) or a == b then
            return false
        end
        local result = fn5(a, "TeamID")
        local result2 = fn5(b, "TeamID")
        return result ~= nil and result2 ~= nil and result ~= result2
    end

    local function fn14(a)
        local result, result2 = fn6(a, "GetKeys")
        if not result or result2 == nil then
            local tbl = {}
            local num = 0
            local ok, result3 = pcall(function()
                for k, v in pairs(a) do
                    num = num + 1
                    if 4096 < num or type(k) ~= "string" or k == "" or type(v) ~= "number" or v ~= v then
                        error("native map iteration unavailable")
                    end
                    tbl[k] = { Value = v }
                end
            end)
            if ok then
                return tbl
            else
                return nil, result3
            end
        end
        local result3, result4 = fn6(result2, "Num")
        if not result3 or type(result4) ~= "number" or result4 < 0 or 4096 < result4 or result4 % 1 ~= 0 then
            return nil, "map key count unavailable"
        end
        local tbl = {}
        for i = 0, result4 - 1 do
            local result5, result6 = fn6(result2, "Get", i)
            if not result5 or type(result6) ~= "string" or result6 == "" then
                return nil, "map key unreadable"
            end
            local result7, Value = fn6(a, "Get", result6)
            if not result7 then
                return nil, "map value unreadable"
            end
            tbl[result6] = { Value = Value }
        end
        return tbl
    end

    local function fn15(a, Asset)
        local BoneCache = LunarAllBoneRuntime.BoneCache[a]
        if BoneCache and BoneCache.Asset == Asset then
            return BoneCache.Names
        end
        local result, result2 = fn6(a, "GetNumBones")
        if not result or type(result2) ~= "number" or result2 % 1 ~= 0 or result2 < 1 then
            return nil, "skeleton bone count unavailable"
        end
        if LunarAllBoneRuntime.MaxBones < result2 then
            return nil, "skeleton exceeds bone cap"
        end
        local Names = {}
        local tbl = {}
        for i = 0, result2 - 1 do
            local result3, result4 = fn6(a, "GetBoneName", i)
            LunarAllBoneRuntime.Stats.BoneReads = LunarAllBoneRuntime.Stats.BoneReads + 1
            if not result3
                    or type(result4) ~= "string"
                    or result4 == ""
                    or result4 == "None"
                    or tbl[result4] then
                return nil, "complete skeleton names unavailable"
            end
            Names[#Names + 1] = result4
            tbl[result4] = true
        end
        LunarAllBoneRuntime.BoneCache[a] = { Asset = Asset, Names = Names }
        LunarAllBoneRuntime.Stats.Discovered = LunarAllBoneRuntime.Stats.Discovered + #Names
        return Names
    end

    local function fn16(a)
        local result, result2 = fn6(a, "GetCharacterPoseType")
        if not result or result2 == nil then
            return
        else
            return result2
        end
    end

    local function fn17(a)
        if not fn7(a.Actor)
                or not fn7(a.Component)
                or fn5(a.Actor, "NewHitBodyPosMap") ~= a.Map
                or fn5(a.Actor, "PartHitComponent") ~= a.Component then
            return true
        end
        local Pose = fn16(a.Actor)
        if Pose == nil then
            return false, "pose unavailable"
        end
        local result, result2 = fn6(a.Component, "InitBodyBoneMap", Pose)
        if result then
            a.Pose = Pose
            LunarAllBoneRuntime.Stats.Rebuilds = LunarAllBoneRuntime.Stats.Rebuilds + 1
            return true
        end
        return false, result2 or "InitBodyBoneMap unavailable"
    end

    local function fn18(a)
        if fn7(a.Actor) then
            local result, result2 = fn14(a.Map)
            if not result then
                return false, result2
            end
            local ok = true
            for k, v in pairs(a.Entries) do
                if v.Owned then
                    local item = result[k]
                    if not item or item.Value ~= value5 then
                        v.Owned = false
                        LunarAllBoneRuntime.Stats.Conflicts = LunarAllBoneRuntime.Stats.Conflicts + 1
                    else
                        local result3, result4
                        if v.Present then
                            result4, result3 = fn6(a.Map, "Add", k, v.Value)
                        else
                            result4, result3 = fn6(a.Map, "Remove", k)
                        end
                        if result4 then
                            v.Owned = false
                            LunarAllBoneRuntime.Stats.Restored = LunarAllBoneRuntime.Stats.Restored + 1
                        else
                            ok = false
                            result2 = result3 or "restore unavailable"
                        end
                    end
                end
            end
            if not ok then
                return false, result2
            end
            local result3, result4 = fn17(a)
            if result3 then
                return true
            else
                return false, result4
            end
        end
        for k, v in pairs(a.Entries) do
            v.Owned = false
        end
        LunarAllBoneRuntime.Stats.DestroyedRecords = LunarAllBoneRuntime.Stats.DestroyedRecords + 1
        return true
    end

    local function fn19(a)
        local Record = LunarAllBoneRuntime.Records[a]
        if Record then
            LunarAllBoneRuntime.Records[a] = nil
            Record.Retired = true
            LunarAllBoneRuntime.Retired[#LunarAllBoneRuntime.Retired + 1] = Record
        end
    end

    local function fn20()
        for item in pairs(LunarAllBoneRuntime.Records) do
            fn19(item)
        end
        LunarAllBoneRuntime.Queue = {}
        LunarAllBoneRuntime.Cursor = 1
        LunarAllBoneRuntime.BoneCache = setmetatable({}, { __mode = "k" })
    end

    local function fn21(a)
        for k, v in ipairs(LunarAllBoneRuntime.Retired) do
            if v.Actor == a then
                return true
            end
        end
        return false
    end

    local function fn22(a, b)
        if not fn13(a, b) then
            return false
        end
        local result = fn5(a, "Mesh")
        local result2 = fn5(a, "PartHitComponent")
        local result3 = fn5(a, "NewHitBodyPosMap")
        if not fn7(result) or not fn7(result2) or result3 == nil then
            return false, "mesh, skeleton or hit component unavailable"
        end
        local result4 = fn5(result, "SkeletalMesh")
        if not fn7(result4) then
            return false, "mesh, skeleton or hit component unavailable"
        end
        if type(fn5(result3, "Add")) ~= "function"
                or type(fn5(result3, "Remove")) ~= "function"
                or type(fn5(result2, "InitBodyBoneMap")) ~= "function" then
            return false, "native mapping API unavailable"
        else
            return true, result, result4, result2, result3
        end
    end

    local function fn23(Actor, b)
        local result, Mesh, Asset, Component, Map = fn22(Actor, b)
        if result then
            local Record = LunarAllBoneRuntime.Records[Actor]
            local Pose = fn16(Actor)
            if Pose == nil then
                fn8("pose unavailable")
                return
            end
            if not Record or not Record.Complete then
                if not Record then
                    local Names, result2 = fn15(Mesh, Asset)
                    if not Names then
                        fn8(result2)
                        return
                    end
                    local result3, result4 = fn14(Map)
                    if not result3 then
                        fn8(result4)
                        return
                    end
                    Record = {
                        Actor = Actor,
                        Mesh = Mesh,
                        Asset = Asset,
                        Component = Component,
                        Map = Map,
                        Pose = Pose,
                        Entries = {},
                        Names = Names,
                        Complete = false,
                    }
                    for k, v in ipairs(Names) do
                        local item = result3[v]
                        local Entries = Record.Entries
                        local tbl = { Present = item ~= nil }
                        tbl.Value = item and item.Value
                        tbl.Attempted = false
                        tbl.Owned = false
                        tbl.External = false
                        Entries[v] = tbl
                    end
                    LunarAllBoneRuntime.Records[Actor] = Record
                end
                local result2, result3 = fn14(Map)
                if not result2 then
                    fn9("mapping snapshot", result3)
                    return
                end
                for k, v in ipairs(Record.Names) do
                    local Entry = Record.Entries[v]
                    if not Entry.External then
                        if not Entry.Present or Entry.Value ~= value5 then
                            local item = result2[v]
                            if Entry.Attempted then
                                local ok
                                if (item ~= nil) == Entry.Present then
                                    ok = not item or item.Value == Entry.Value
                                else
                                    ok = false
                                end
                                if not Entry.Failed or not ok then
                                    if not item or item.Value ~= value5 then
                                        Entry.External = true
                                        Entry.Owned = false
                                        LunarAllBoneRuntime.Stats.Conflicts = LunarAllBoneRuntime.Stats.Conflicts
                                            + 1
                                    end
                                else
                                    Entry.Attempted = false
                                    Entry.Owned = false
                                end
                            end
                            local result4, result5
                            if Entry.Attempted or Entry.External then
                                if not Entry.Attempted and not Entry.External then
                                    Entry.Attempted = true
                                    Entry.Owned = true
                                    result4, result5 = fn6(Map, "Add", v, value5)
                                    if not result4 then
                                        Entry.Failed = true
                                        fn9("map Add", result5)
                                        return
                                    end
                                    Entry.Failed = false
                                    LunarAllBoneRuntime.Stats.Changed = LunarAllBoneRuntime.Stats.Changed + 1
                                end
                            elseif (item ~= nil) == Entry.Present then
                                if not item or item.Value == Entry.Value then
                                    if not Entry.Attempted and not Entry.External then
                                        Entry.Attempted = true
                                        Entry.Owned = true
                                        result4, result5 = fn6(Map, "Add", v, value5)
                                        if not result4 then
                                            Entry.Failed = true
                                            fn9("map Add", result5)
                                            return
                                        end
                                        Entry.Failed = false
                                        LunarAllBoneRuntime.Stats.Changed = LunarAllBoneRuntime.Stats.Changed
                                            + 1
                                    end
                                else
                                    Entry.External = true
                                    LunarAllBoneRuntime.Stats.Conflicts = LunarAllBoneRuntime.Stats.Conflicts
                                        + 1
                                end
                            else
                                Entry.External = true
                                LunarAllBoneRuntime.Stats.Conflicts = LunarAllBoneRuntime.Stats.Conflicts + 1
                            end
                        end
                    end
                end
                local result4, result5 = fn17(Record)
                if result4 then
                    Record.Complete = true
                    LunarAllBoneRuntime.Stats.Complete = LunarAllBoneRuntime.Stats.Complete + 1
                    return
                end
                fn9("mapping rebuild", result5)
                return
            end
            if Record.Pose == Pose then
                return
            end
            local result2, result3 = fn17(Record)
            if not result2 then
                fn9("pose rebuild", result3)
            end
            return
        end
        if Mesh then
            fn8(Mesh)
        end
    end

    local function fn24()
        LunarAllBoneRuntime.Stats.Scans = LunarAllBoneRuntime.Stats.Scans + 1
        local result = fn5(result4, "GetAllPlayerCharacters")
        if type(result) == "function" then
            local ok, result2 = pcall(result)
            if ok and result2 ~= nil then
                return result2
            end
        end
        local result2, result3 = fn6(Game, "GetAllPlayerPawns")
        if result2 then
            return result3
        else
            return
        end
    end

    local function fn25(a)
        local result = fn24()
        if result == nil then
            fn8("pawn registry unavailable")
            return
        end
        local tbl = {}
        local list = {}
        local ok, result2 = pcall(function()
            for k, v in pairs(result) do
                if fn13(v, a) and not tbl[v] then
                    tbl[v] = true
                    list[#list + 1] = v
                end
            end
        end)
        if not ok then
            fn9("pawn registry iteration", result2)
            return
        end
        local Queue = {}
        local length = #LunarAllBoneRuntime.Queue
        for i = 0, length - 1 do
            local Queue2 = LunarAllBoneRuntime.Queue[(LunarAllBoneRuntime.Cursor + i - 1) % length + 1]
            if tbl[Queue2] then
                Queue[#Queue + 1] = Queue2
                tbl[Queue2] = nil
            end
        end
        for k, v in ipairs(list) do
            if tbl[v] then
                Queue[#Queue + 1] = v
                tbl[v] = nil
            end
        end
        LunarAllBoneRuntime.Queue = Queue
        LunarAllBoneRuntime.Cursor = 1
    end

    local function fn26(a)
        local num = 0
        local min = math.min(a, #LunarAllBoneRuntime.Retired)
        while not (not (num < min) or not (0 < #LunarAllBoneRuntime.Retired)) do
            if LunarAllBoneRuntime.RetireCursor > #LunarAllBoneRuntime.Retired then
                LunarAllBoneRuntime.RetireCursor = 1
            end
            local Retired = LunarAllBoneRuntime.Retired[LunarAllBoneRuntime.RetireCursor]
            local result, result2 = fn18(Retired)
            num = num + 1
            if result then
                table.remove(LunarAllBoneRuntime.Retired, LunarAllBoneRuntime.RetireCursor)
            else
                fn9("restore", result2)
                LunarAllBoneRuntime.RetireCursor = LunarAllBoneRuntime.RetireCursor + 1
            end
        end
        return num
    end

    function LunarAllBoneRuntime.Pump()
        if LunarAllBoneRuntime.Stopped or not LunarAllBoneRuntime.Enabled then
            return
        end
        LunarAllBoneRuntime.Stats.Pumps = LunarAllBoneRuntime.Stats.Pumps + 1
        if not fn10() then
            LunarAllBoneRuntime.Active = false
            return
        end
        local Player = fn12()
        local World = fn11()
        if Player ~= LunarAllBoneRuntime.Player or World ~= LunarAllBoneRuntime.World then
            fn20()
            LunarAllBoneRuntime.Player = Player
            LunarAllBoneRuntime.World = World
        end
        if not Player then
            fn20()
            fn26(LunarAllBoneRuntime.Budget)
            LunarAllBoneRuntime.Active = false
            return
        end
        LunarAllBoneRuntime.Active = true
        for k, v in pairs(LunarAllBoneRuntime.Records) do
            if not fn13(k, Player)
                    or not fn7(v.Mesh)
                    or not fn7(v.Asset)
                    or not fn7(v.Component)
                    or fn5(k, "Mesh") ~= v.Mesh
                    or fn5(v.Mesh, "SkeletalMesh") ~= v.Asset
                    or fn5(k, "PartHitComponent") ~= v.Component
                    or fn5(k, "NewHitBodyPosMap") ~= v.Map then
                fn19(k)
            end
        end
        fn25(Player)
        local num = fn26(math.min(2, LunarAllBoneRuntime.Budget))
        local length = #LunarAllBoneRuntime.Queue
        local num2 = 0
        while not (not (0 < length) or not (num2 < length) or not (num < LunarAllBoneRuntime.Budget)) do
            if length < LunarAllBoneRuntime.Cursor then
                LunarAllBoneRuntime.Cursor = 1
            end
            local Queue = LunarAllBoneRuntime.Queue[LunarAllBoneRuntime.Cursor]
            LunarAllBoneRuntime.Cursor = LunarAllBoneRuntime.Cursor + 1
            num2 = num2 + 1
            local Record = LunarAllBoneRuntime.Records[Queue]
            local value = Record and fn16(Queue)
            if not fn21(Queue) then
                if not Record or not Record.Complete or Record.Pose ~= value then
                    num = num + 1
                    fn23(Queue, Player)
                end
            end
        end
        if num < LunarAllBoneRuntime.Budget then
            fn26(LunarAllBoneRuntime.Budget - num)
        end
    end

    function LunarAllBoneRuntime.Schedule(a)
        if LunarAllBoneRuntime.Stopped or not LunarAllBoneRuntime.Enabled or LunarAllBoneRuntime.Pending then
            return
        end
        local result = fn5(result5, "AddTimerOnce")
        if type(result) ~= "function" then
            fn8("scheduler unavailable")
            return
        end
        LunarAllBoneRuntime.Pending = true
        local ok, result2 = pcall(result, a or LunarAllBoneRuntime.Interval,
            function()
                if LunarAllBoneRuntime.Stopped or rawget(_G, "LunarAllBoneRuntime") ~= LunarAllBoneRuntime then
                    return
                end
                LunarAllBoneRuntime.Pending = false
                local ok, result = pcall(LunarAllBoneRuntime.Pump)
                if not ok then
                    fn9("pump", result)
                end
                LunarAllBoneRuntime.Schedule(LunarAllBoneRuntime.Interval)
        end)
        if not ok then
            LunarAllBoneRuntime.Pending = false
            fn9("scheduler", result2)
        end
    end

    function LunarAllBoneRuntime.Cleanup()
        LunarAllBoneRuntime.Stopped = true
        LunarAllBoneRuntime.Active = false
        fn20()
        fn26(#LunarAllBoneRuntime.Retired)
        return #LunarAllBoneRuntime.Retired == 0
    end

    _G.LunarAllBoneRuntime = LunarAllBoneRuntime

    function _G.MasterAllBoneHeadshotStatus()
        local tbl = {
            version = LunarAllBoneRuntime.Version,
            experimental = true,
            enabled = LunarAllBoneRuntime.Enabled,
            active = LunarAllBoneRuntime.Active == true,
            stopped = LunarAllBoneRuntime.Stopped,
            pending = LunarAllBoneRuntime.Pending,
            enum_ready = LunarAllBoneRuntime.Head ~= nil,
            server_damage_verified = false,
            pending_restore = #LunarAllBoneRuntime.Retired,
            last_error = LunarAllBoneRuntime.LastError,
            last_unsupported = LunarAllBoneRuntime.LastUnsupported,
            actors = 0,
            unsupported = {},
        }
        for item in pairs(LunarAllBoneRuntime.Records) do
            tbl.actors = tbl.actors + 1
        end
        for k, v in pairs(LunarAllBoneRuntime.Stats) do
            tbl[k] = v
        end
        for k, v in pairs(LunarAllBoneRuntime.Unsupported) do
            tbl.unsupported[k] = v
        end
        return tbl
    end

    if Client ~= false then
        LunarAllBoneRuntime.Schedule(LunarAllBoneRuntime.Interval)
    end
    pcall(print, "[BR] bone-map runtime loaded")
end
local ok, result2 = pcall(function()
    local sqrt = math.sqrt
    local value = math.atan2
    if not value then
        value = math.atan
    end
    local cos = math.cos
    local sin = math.sin
    local abs = math.abs
    local rad = math.rad
    local pi = math.pi
    local num = pi * 2
    local num2 = 180 / pi
    local result = require("GameLua.GameCore.Data.GameplayData")
    local slua2 = slua
    local value2 = slua2 and slua2.isValid

    local function fn29(a)
        local ok
        if a == nil or value2 == nil then
            ok = false
        else
            ok = value2(a)
        end
        return ok
    end

    local function fn30(a)
        if not a or not fn29(a) then
            return false
        end
        local ok = true
        pcall(function()
            if a.HealthStatus == nil then
                if type(a.IsAlive) == "function" then
                    ok = a:IsAlive()
                elseif a.Health == nil then
                    if a.HP ~= nil then
                        ok = 0 < a.HP
                    end
                else
                    ok = 0 < a.Health
                end
            else
                ok = a.HealthStatus < 3
            end
        end)
        return ok
    end

    local function fn31(a)
        if fn29(a) then
            local value = nil
            pcall(function()
                if a.GetTeamID then
                    value = a:GetTeamID()
                end
                if not value then
                    local PlayerState = a.PlayerState
                    if not PlayerState and type(a.GetPlayerStateSafety) == "function" then
                        PlayerState = a:GetPlayerStateSafety()
                    end
                    if fn29(PlayerState) then
                        value = PlayerState.GetTeamID and PlayerState:GetTeamID() or PlayerState.TeamID
                    end
                end
                if not value then
                    value = a.TeamID
                end
            end)
            return value
        else
            return nil
        end
    end

    local function fn32()
        local value = nil
        pcall(function()
            value = result.GetPlayerController and result.GetPlayerController()
        end)
        if fn29(value) then
            local value2 = nil
            pcall(function()
                if value.GetPlayerKey then
                    value2 = value:GetPlayerKey()
                elseif value.PlayerState and value.PlayerState.PlayerKey then
                    value2 = value.PlayerState.PlayerKey
                end
            end)
            return value2
        else
            return nil
        end
    end

    local function fn33(a, b, c)
        local ok = false
        pcall(function()
            local value = result.GetLocalCharacter and result.GetLocalCharacter()
            if value and a == value then
                ok = true
                return
            end
            local value2 = result.GetPlayerController and result.GetPlayerController()
            if not fn29(value2) or not value2.GetPawn then
                return
            end
            local pawn = value2:GetPawn()
            if pawn and a == pawn then
                ok = true
            end
        end)
        if ok or c == nil or b == nil then
            return ok
        end
        ok = tostring(b) == tostring(c)
        return ok
    end

    local function fn34()
        local tbl = {}
        local num = 0
        pcall(function()
            local tbl2 = Game:GetAllPlayerPawns()
            if not tbl2 then
                return
            end
            local value = tbl2.Num and tbl2:Num() or nil

            local function fn55(pawn)
                if not pawn or not fn29(pawn) then
                    return
                end
                local key = nil
                if pawn.GetPlayerKey then
                    key = pawn:GetPlayerKey()
                elseif pawn.PlayerKey then
                    key = pawn.PlayerKey
                elseif pawn.PlayerState and pawn.PlayerState.PlayerKey then
                    key = pawn.PlayerState.PlayerKey
                end
                if key then
                    num = num + 1
                    tbl[num] = { key = key, pawn = pawn }
                end
            end

            if value then
                for i = 1, value do
                    local value2 = nil
                    pcall(function()
                        value2 = tbl2:Get(i - 1)
                    end)
                    fn55(value2)
                end
            else
                for k, v in pairs(tbl2) do
                    fn55(v)
                end
            end
        end)
        return tbl, num
    end

    local function fn35(a)
        if fn29(a) then
            local value = nil
            pcall(function()
                if a.K2_GetActorLocation then
                    value = a:K2_GetActorLocation()
                end
            end)
            return value
        else
            return nil
        end
    end

    local function fn36(a)
        if a.IsProne and a:IsProne() then
            return 30
        end
        return a.bIsCrouched and 60 or 85
    end

    local function fn37(a)
        local result = fn35(a)
        if result then
            local num = 85
            pcall(function()
                num = fn36(a)
            end)
            return { X = result.X, Y = result.Y, Z = result.Z + num }
        else
            return nil
        end
    end

    local function fn38(a, b)
        if not a or not b then
            return 1e18
        end
        local num = a.X - b.X
        local num2 = a.Y - b.Y
        local num3 = a.Z - b.Z
        return num * num + num2 * num2 + num3 * num3
    end

    local function fn39()
        local value = nil
        pcall(function()
            value = result.GetLocalCharacter and result.GetLocalCharacter()
        end)
        if not fn29(value) then
            pcall(function()
                local value2 = result.GetPlayerController and result.GetPlayerController()
                if fn29(value2) and value2.GetPawn then
                    value = value2:GetPawn()
                end
            end)
        end
        return value
    end

    local function fn40()
        local value = nil
        pcall(function()
            value = result.GetPlayerController and result.GetPlayerController()
            if not fn29(value) and slua_GameFrontendHUD then
                value = slua_GameFrontendHUD:GetPlayerController()
            end
        end)
        return value
    end

    local num3 = 200
    local arr = { "head", "skull", "neck_01", "b_head", "c_head", "head_01" }

    local function fn41()
        pcall(function()
            local result = fn39()
            if not fn29(result) then
                return
            end
            local currentWeapon = result:GetCurrentWeapon()
            if not fn29(currentWeapon) then
                return
            end
            local value = currentWeapon.ShootWeaponEntity
            if not value then
                value = currentWeapon.ShootWeaponEntity_GEN_VARIABLE
            end
            if fn29(value) then
                value.GameDeviationFactor = 0
                value.ExtraHitPerformScale = num3
                pcall(function()
                    if value.ExtraHitBoneList ~= nil then
                        value.ExtraHitBoneList = arr
                    end
                end)
            end
            pcall(function()
                local AutoAimingConfig = currentWeapon.AutoAimingConfig
                if AutoAimingConfig ~= nil then
                    if AutoAimingConfig.bEnabled ~= nil then
                        AutoAimingConfig.bEnabled = true
                    end
                    if AutoAimingConfig.AimStrength ~= nil then
                        AutoAimingConfig.AimStrength = 1.0
                    end
                    if AutoAimingConfig.TargetBone ~= nil then
                        AutoAimingConfig.TargetBone = "head"
                    end
                    if AutoAimingConfig.AimBone ~= nil then
                        AutoAimingConfig.AimBone = "head"
                    end
                end
                local AutoAimingRangeConfig = currentWeapon.AutoAimingRangeConfig
                if AutoAimingRangeConfig == nil then
                    return
                end
                if AutoAimingRangeConfig.MaxRange ~= nil then
                    AutoAimingRangeConfig.MaxRange = 999999
                end
                if AutoAimingRangeConfig.MinRange ~= nil then
                    AutoAimingRangeConfig.MinRange = 0
                end
            end)
        end)
    end

    local num4 = 12.0
    local num5 = 0.95
    local tbl2 = {}

    local function fn42(a)
        local result = tostring(a)
        if tbl2[result] then
            return
        end
        pcall(function()
            local value = num4

            local function fn56(b)
                if not b then
                    return
                end
                local tbl = {}
                tbl.X = (b.X or 8) * value
                tbl.Y = (b.Y or 8) * value
                tbl.Z = (b.Z or 8) * value
                return tbl
            end

            if a.HeadBoundBoxExtent ~= nil then
                a.HeadBoundBoxExtent = fn56(a.HeadBoundBoxExtent)
            end
            if a.CrouchStillHeadBoundBoxExtent ~= nil then
                a.CrouchStillHeadBoundBoxExtent = fn56(a.CrouchStillHeadBoundBoxExtent)
            end
            if a.StandStillHeadBoundBoxExtent ~= nil then
                a.StandStillHeadBoundBoxExtent = fn56(a.StandStillHeadBoundBoxExtent)
            end
            if a.HeadRatio ~= nil then
                a.HeadRatio = num5
            end
            if a.ModesIgnoreHitHead ~= nil then
                a.ModesIgnoreHitHead = false
            end
            local CharacterFakeHeadMesh_Lod = a.CharacterFakeHeadMesh_Lod
            if fn29(CharacterFakeHeadMesh_Lod) then
                pcall(function()
                    CharacterFakeHeadMesh_Lod:SetWorldScale3D({ X = value, Y = value, Z = value })
                end)
            end
        end)
        tbl2[result] = true
    end

    local value3 = nil
    pcall(function()
        value3 = _G.FRotator or import("Rotator")
    end)

    local function fn43(Pitch, Yaw)
        if not value3 then
            return { Pitch = Pitch, Yaw = Yaw, Roll = 0 }
        end
        local ok, result = pcall(function()
            return value3(Pitch, Yaw, 0)
        end)
        return ok and result or { Pitch = Pitch, Yaw = Yaw, Roll = 0 }
    end

    local function fn44(a, b)
        local num = b.X - a.X
        local num3 = b.Y - a.Y
        local num4 = b.Z - a.Z
        local result = sqrt(num * num + num3 * num3)
        return fn43(-value(num4, result) * num2, value(num3, num) * num2)
    end

    local function fn45(a)
        local value = nil
        pcall(function()
            local Mesh = a.Mesh
            if not fn29(Mesh) or not Mesh.GetSocketLocation then
                return
            end
            pcall(function()
                value = Mesh:GetSocketLocation("head")
                if value and value.X == 0 and value.Y == 0 then
                    value = nil
                end
            end)
            if not value then
                pcall(function()
                    value = Mesh:GetSocketLocation("neck_01")
                end)
            end
        end)
        return value and (value.X ~= 0 or value.Y ~= 0 or value.Z ~= 0) and value or fn37(a)
    end

    local function fn46(a)
        local ok = false
        pcall(function()
            local value = nil
            pcall(function()
                value = a:GetCurrentWeapon()
            end)
            if not fn29(value) then
                pcall(function()
                    value = a:GetCurrentShootWeapon()
                end)
            end
            if fn29(value) then
                local value2 = value.ShootWeaponEntity
                if not value2 then
                    value2 = value.ShootWeaponEntity_GEN_VARIABLE
                end
                if fn29(value2) then
                    if value2.bFiring == true then
                        ok = true
                        return
                    end
                    pcall(function()
                        if value2:IsFiring() == true then
                            ok = true
                        end
                    end)
                end
            end
            if ok then
                return
            end
            ok = a.bFiring == true
        end)
        return ok
    end

    local value4 = nil
    local arr2 = { "NormalProjectile", "BP_PlayerRifleBullet_C", "BP_PlayerBullet_C" }

    local function fn47(a, b)
        pcall(function()
            if not fn29(value4) then
                value4 = a.BP_AutoAimingComponent_GEN_VARIABLE or a.AutoAimingComponent or a.AutoAimComp
            end
            if fn29(value4) then
                local Mesh = b.Mesh
                pcall(function()
                    if value4.SetTarget then
                        value4:SetTarget(b)
                    end
                end)
                pcall(function()
                    if value4.SetTargetComponent then
                        value4:SetTargetComponent(Mesh)
                    end
                end)
                pcall(function()
                    if value4.SetTargetBone then
                        value4:SetTargetBone("head")
                    end
                end)
                pcall(function()
                    if value4.TargetActor ~= nil then
                        value4.TargetActor = b
                    end
                end)
                pcall(function()
                    if value4.TargetComponent ~= nil then
                        value4.TargetComponent = Mesh
                    end
                end)
                pcall(function()
                    if value4.TargetBone ~= nil then
                        value4.TargetBone = "head"
                    end
                end)
                pcall(function()
                    if value4.AimTargetActor ~= nil then
                        value4.AimTargetActor = b
                    end
                end)
                pcall(function()
                    if value4.bActive ~= nil then
                        value4.bActive = true
                    end
                end)
                pcall(function()
                    if value4.bEnabled ~= nil then
                        value4.bEnabled = true
                    end
                end)
                pcall(function()
                    if value4.AimStrength ~= nil then
                        value4.AimStrength = 1.0
                    end
                end)
                return
            else
                return
            end
        end)
    end

    local function fn48(a)
        if not a then
            return
        end
        for k, v in ipairs(arr2) do
            pcall(function()
                local value = nil
                pcall(function()
                    value = import(v)
                end)
                if not fn29(value) then
                    return
                end
                local allActorsOfClass = Game:GetAllActorsOfClass(value)
                if not allActorsOfClass then
                    return
                end
                for i = 0, allActorsOfClass:Num() - 1 do
                    local result = allActorsOfClass:Get(i)
                    if fn29(result) then
                        local value2 = nil
                        pcall(function()
                            value2 = result:K2_GetActorLocation()
                        end)
                        if value2 then
                            local num = a.X - value2.X
                            local num2 = a.Y - value2.Y
                            local num3 = a.Z - value2.Z
                            local result2 = sqrt(num * num + num2 * num2 + num3 * num3)
                            if 1 < result2 then
                                local value3 = result.BulletMovementComponent
                                if not value3 then
                                    value3 = result.DelayFlyProjMovementComponent
                                end
                                if fn29(value3) then
                                    local MaxSpeed = value3.MaxSpeed
                                    if not MaxSpeed then
                                        MaxSpeed = value3.InitialSpeed or 40000
                                    end
                                    local num4 = num / result2
                                    local num5 = num2 / result2
                                    local num6 = num3 / result2
                                    pcall(function()
                                        value3.Velocity = {
                                            X = num4 * MaxSpeed, Y = num5 * MaxSpeed, Z = num6 * MaxSpeed
                                        }
                                    end)
                                    pcall(function()
                                        if value3.LaunchVelocity ~= nil then
                                            value3.LaunchVelocity = {
                                                X = num4 * MaxSpeed, Y = num5 * MaxSpeed, Z = num6 * MaxSpeed
                                            }
                                        end
                                    end)
                                end
                            end
                        end
                    end
                end
            end)
        end
    end

    local ok = false
    local num6 = 0
    local ok2 = false

    local function fn49()
        if ok then
            return
        end
        ok = true
        local ok3, result = pcall(function()
            num6 = num6 + 1
            if num6 == 1 then
                pcall(print, "[BR] MainTick #1")
                _G["[BR] CheatTickAlive"] = true
            end
            local result = fn40()
            if not fn29(result) then
                return
            end
            local result2 = fn39()
            if not fn29(result2) then
                return
            end
            local result3 = fn32()
            local result4 = fn31(result2)
            fn41()
            local value = nil
            pcall(function()
                local playerCameraManager = result:GetPlayerCameraManager()
                if fn29(playerCameraManager) then
                    value = playerCameraManager:GetCameraLocation()
                end
            end)
            if not value then
                pcall(function()
                    value = result2:K2_GetActorLocation()
                end)
            end
            if not value then
                return
            end
            local value2, value3 = nil
            local huge = math.huge
            pcall(function()
                local result, result5 = fn34()
                for i = 1, result5 do
                    local item = result[i]
                    if not item then
                        break
                    end
                    local pawn = item.pawn
                    if fn29(pawn) and pawn ~= result2 and not fn33(pawn, item.key, result3) and fn30(pawn) then
                        if result4 == nil or fn31(pawn) ~= result4 then
                            fn42(pawn)
                            local result6 = fn45(pawn)
                            if result6 then
                                local result7 = fn38(value, result6)
                                if result7 < huge then
                                    huge = result7
                                    value2 = result6
                                    value3 = pawn
                                end
                            end
                        end
                    end
                end
            end)
            if not value3 then
                return
            end
            fn47(result2, value3)
            fn48(value2)
            if not fn46(result2) then
                return
            end
            if not ok2 then
                ok2 = true
                pcall(print, "[BR] aim-lock engaged")
            end
            do
                local result5 = fn44(value, value2)
                pcall(function()
                    result:SetControlRotation(result5)
                end)
                pcall(function()
                    result:ClientSetRotation(result5, true)
                end)
                pcall(function()
                    local controller = result2:GetController()
                    if fn29(controller) then
                        controller:SetControlRotation(result5)
                    end
                end)
            end
        end)
        ok = false
        if not ok3 then
            pcall(print, "[BR] tick error:", tostring(result))
        end
    end

    local ok3 = false
    local value5 = nil

    local function fn50()
        if value5 then
            return value5
        end
        local ok, result = pcall(require, "timer")
        if not ok or not result or not result.SetGameTimer then
            return nil
        end
        value5 = result
        return result
    end

    local value6 = nil

    local function fn51()
        if value6 then
            return value6
        end
        local ok, result = pcall(require, "common.time_ticker")
        if not ok or not result or not result.AddTimerOnce then
            return nil
        end
        value6 = result
        return result
    end

    local function fn52()
        if ok3 then
            return
        end
        local result = fn40()
        local result2 = fn39()
        local result3 = fn50()
        if result3
                and pcall(function()
                result3.SetGameTimer(0.016666666666666666, true,
                    function()
                        pcall(fn49)
                end)
            end) then
            ok3 = true
            return true
        end
        if fn29(result)
                and pcall(function()
                result:AddGameTimer(0.016666666666666666, true,
                    function()
                        pcall(fn49)
                end)
            end) then
            ok3 = true
            return true
        end
        if fn29(result2)
                and pcall(function()
                result2:AddGameTimer(0.016666666666666666, true,
                    function()
                        pcall(fn49)
                end)
            end) then
            ok3 = true
            return true
        end
        local result4 = fn51()
        if not result4 then
            return false
        end

        local function fn57()
            pcall(fn49)
            pcall(function()
                result4.AddTimerOnce(0.016666666666666666, fn57)
            end)
        end

        if pcall(function()
            result4.AddTimerOnce(0.016666666666666666, fn57)
            end) then
            ok3 = true
            return true
        else
            return false
        end
    end

    local function fn53()
        local function fn58()
            if ok3 then
                return
            end
            if fn52() then
                pcall(print, "[BR] cheat timer started (after retry)")
            else
                fn53()
            end
        end

        local result = fn50()
        if result then
            pcall(function()
                result.SetGameTimer(1, false, fn58)
            end)
            return
        end
        local result2 = fn51()
        if result2 then
            pcall(function()
                result2.AddTimerOnce(1, fn58)
            end)
            return
        end
        local result3 = fn40()
        if fn29(result3) then
            pcall(function()
                result3:AddGameTimer(1, false, fn58)
            end)
            return
        end
        pcall(print, "[BR] WARN: no timer available for retry")
    end

    local function fn54()
        if ok3 then
            return
        end
        if fn52() then
            pcall(print, "[BR] cheat timer started")
        else
            pcall(print, "[BR] no timer method worked, will retry in 1s")
            fn53()
        end
    end

    pcall(print, "[BR] cheat block initializing...")
    pcall(fn54)
    if not ok3 then
        fn53()
    end
    _G["[BR] CheatsLoaded"] = true

    function _G.BR_Status()
        local tbl2 = {
            protection_full_ok = tbl.full_ok,
            cheats_loaded = _G["[BR] CheatsLoaded"] == true,
            timer_attached = ok3,
            tick_count = num6,
            first_fire_logged = ok2,
        }
        return tbl2
    end

    pcall(print, "[BR] cheat block loaded — use _G.BR_Status() to inspect")
end)
if not ok then
    tbl.PC(tbl.PR, "[BR] FATAL: cheat block failed: " .. tostring(result2))
end

-- ===== Integrated IDMAP cosmetics block =====
do
-- ========== IDMAP (SELECTED ONLY) — LOBBY + MATCH =========
-- ==========================================================
_G.IdMap = {
  [401997] = 402372,
  [401998] = 402000,
  [401999] = 1400563,
  [1400553] = 1404367,
  [40601001] = 40601012,
  [40601002] = 40601011,
  [40601003] = 40601017,
  [40601004] = 40601016,
  [40601005] = 40601010,
  [40601006] = 40601014,
  [40601007] = 1410085,
  [40601008] = 1410480,
  [40601009] = 406316,
  [40602001] = 40602012,
  [40602002] = 40602011,
  [40602003] = 40602017,
  [40602004] = 40602016,
  [40602005] = 40602010,
  [40602006] = 40602014,
  [40602007] = 1410567,
  [40602008] = 1410490,
  [40602009] = 1402801,
  [40603001] = 40603012,
  [40603002] = 40603011,
  [40603003] = 40603017,
  [40603004] = 40603016,
  [40603005] = 40603010,
  [40603006] = 40603014,
  [40603007] = 1410583,
  [40603008] = 1410467,
  [40603009] = 1410830,
  [40604001] = 40604012,
  [40604002] = 40604011,
  [40604003] = 40604017,
  [40604004] = 40604016,
  [40604005] = 40604010,
  [40604006] = 40604014,
  [40604007] = 1404367,
  [40604008] = 1402920,
  [40604009] = 1410154,
  [40605001] = 40605012,
  [40605002] = 40605011,
  [40605003] = 40605017,
  [40605004] = 40605016,
  [40605005] = 40605010,
  [40605006] = 40605014,
  [40605007] = 1404394,
  [40605008] = 1410005,
  [40605009] = 1410265,
  [40606001] = 40606012,
  [40606002] = 40606011,
  [40606003] = 40606017,
  [40606004] = 40606016,
  [40606005] = 40606010,
  [40606006] = 40606014,
  [40606007] = 1405623,
  [40606008] = 1407618,
  [40606009] = 1400687,
}
local IdMap = _G.IdMap

-- حقن في نظام السكن الموجود عشان اللوبي/الجيم يقراها
_G.AddOutfitSkinIdMappings = _G.AddOutfitSkinIdMappings or {}
for src, dst in pairs(IdMap) do
  _G.AddOutfitSkinIdMappings[src] = dst
  _G.AddOutfitSkinIdMappings[tostring(src)] = dst
end

local SupportedTables = {
  Item = true,
  BPMappingTable = true,
  HallThemeItem = true,
  NicknameColorCfg = true,
  AliasCfg = true,
  WeaponSkinMapping = true,
  WeaponConfig = true,
  BackpackMapping = true,
  WeaponAttrBPTable = true,
  EmoteBPTable = true,
  TeamKillBroadcast = true,
}

local function StartsWith110(id)
  return id ~= nil and tostring(id):sub(1, 3) == "110"
end

local function CloneRow(src)
  if type(src) ~= "table" then return src end
  local dst = {}
  for k, v in pairs(src) do
    dst[k] = v
  end
  return dst
end

local function ResolveMappedId(rowId)
  if rowId == nil then return nil end
  local n = tonumber(rowId)
  if n and IdMap[n] then return IdMap[n] end
  if IdMap[rowId] then return IdMap[rowId] end
  local s = tostring(rowId)
  if IdMap[s] then return IdMap[s] end
  return nil
end

local function MergeMappedRow(row, mappedRow, tableName, rowId, mappedId)
  -- نسخة جديدة: من غير تعديل كاش اللعبة
  local out = CloneRow(row)
  if not mappedRow then return out end
  if StartsWith110(mappedId) and not StartsWith110(rowId) then
    for k, v in pairs(mappedRow) do
      if k == "ItemName" or k == "ItemDesc" or k == "PickupDesc" then
        if not out[k] or out[k] == "" then
          out[k] = v
        end
      else
        out[k] = v
      end
    end
    if tableName == "Item" then
      out.ItemWhiteIcon = out.ItemBigIcon or out.ItemWhiteIcon
    end
  else
    for k, v in pairs(mappedRow) do
      out[k] = v
    end
  end
  return out
end

local function InstallCDataTableHook()
  if _G._IdMapTableHooked then return true end
  local CT = rawget(_G, "CDataTable") or (_ENV and _ENV.CDataTable)
  if not CT or type(CT.GetTableData) ~= "function" then return false end

  -- لو اتحط هوك قبل كده من غير الفلاج
  local current = CT.GetTableData
  local OriginalGetTableData = CT._IdMapOriginalGetTableData or current
  CT._IdMapOriginalGetTableData = OriginalGetTableData

  CT.GetTableData = function(tableName, rowId)
    local row = OriginalGetTableData(tableName, rowId)
    if not row or rowId == nil then
      return row
    end
    if not SupportedTables[tableName] then
      return row
    end
    local mappedId = ResolveMappedId(rowId)
    if not mappedId or mappedId == rowId or mappedId == tonumber(rowId) then
      return row
    end
    local mappedRow = OriginalGetTableData(tableName, mappedId)
    if not mappedRow then
      return row
    end
    return MergeMappedRow(row, mappedRow, tableName, rowId, mappedId)
  end

  _G._IdMapTableHooked = true
  return true
end

-- تثبيت فوري + إعادة محاولة لحد ما CDataTable يجهز
pcall(InstallCDataTableHook)
pcall(function()
  local ticker = require("common.time_ticker")
  if not (ticker and ticker.AddTimerLoop) then return end
  if _G._IdMapHookRetry then return end
  _G._IdMapHookRetry = true
  local tries = 0
  local function tick()
    tries = tries + 1
    if InstallCDataTableHook() or tries >= 40 then
      return
    end
  end
  ticker.AddTimerLoop(0.5, tick, 40, 0.5)
end)

_G.AppliedOutfitSlots = _G.AppliedOutfitSlots or {}

local function EnsureOdPakDownloaded(itemId)
  pcall(function()
    local pufferManager = require("client.slua.logic.download.puffer.puffer_manager")
    local pufferConst = require("client.slua.logic.download.puffer_const")
    if pufferManager.GetState(pufferConst.ENUM_DownloadType.ODPAK, { itemId }) ~= pufferConst.ENUM_DownloadState.Done then
      pufferManager.Download(pufferConst.ENUM_DownloadType.ODPAK, { itemId })
    end
  end)
end

local function ResolveAvatarComp(character)
  local comp = nil
  pcall(function()
    if character.getAvatarComponent2 then
      comp = character:getAvatarComponent2()
    end
  end)
  if not (comp and slua.isValid(comp)) then
    pcall(function()
      if character.CharacterAvatarComp2_BP and slua.isValid(character.CharacterAvatarComp2_BP) then
        comp = character.CharacterAvatarComp2_BP
      end
    end)
  end
  if not (comp and slua.isValid(comp)) then
    pcall(function()
      if character.GetComponentByClass then
        local ok, CAC = pcall(require, "GameLua.Mod.Library.GamePlay.Avatar.Component.CharacterAvatarComponent")
        if ok and CAC then
          comp = character:GetComponentByClass(CAC)
        end
      end
    end)
  end
  return comp
end

local function GetSlotItemId(slotData)
  if not slotData then return 0 end
  local id = 0
  pcall(function()
    id = tonumber(slotData.ItemId or slotData.itemId or slotData.TypeSpecificID or 0) or 0
    if id <= 0 and slotData.defineID then
      id = tonumber(slotData.defineID.TypeSpecificID or 0) or 0
    end
  end)
  return id
end

local function SetSlotItemId(slotData, newId)
  pcall(function()
    if slotData.ItemId ~= nil then slotData.ItemId = newId end
    if slotData.itemId ~= nil then slotData.itemId = newId end
    if slotData.TypeSpecificID ~= nil then slotData.TypeSpecificID = newId end
    if slotData.defineID and slotData.defineID.TypeSpecificID ~= nil then
      slotData.defineID.TypeSpecificID = newId
    end
  end)
end

local function ApplyIdMapCosmetics(character)
  if not character or not slua.isValid(character) then return end
  pcall(InstallCDataTableHook)

  pcall(function()
    local avatarComp = ResolveAvatarComp(character)
    if not (avatarComp and slua.isValid(avatarComp)) then return end

    -- مسار 1: NetAvatarData.SlotSyncData
    local slots = nil
    pcall(function()
      if avatarComp.NetAvatarData and slua.isValid(avatarComp.NetAvatarData) then
        slots = avatarComp.NetAvatarData.SlotSyncData
      end
    end)

    if slots and slua.isValid(slots) then
      local n = 0
      pcall(function() if slots.Num then n = slots:Num() end end)
      for i = 0, n - 1 do
        local slotData = nil
        pcall(function() if slots.Get then slotData = slots:Get(i) end end)
        if slotData then
          local curId = GetSlotItemId(slotData)
          local mappedId = ResolveMappedId(curId)
          if mappedId and mappedId ~= curId then
            local slotId = slotData.SlotID or slotData.slotID or i
            if _G.AppliedOutfitSlots[slotId] ~= mappedId then
              EnsureOdPakDownloaded(mappedId)
              SetSlotItemId(slotData, mappedId)
              pcall(function() slots:Set(i, slotData) end)
              _G.AppliedOutfitSlots[slotId] = mappedId
              pcall(function()
                if avatarComp.ChangeSlotSyncData then
                  avatarComp:ChangeSlotSyncData(slotData)
                end
                if avatarComp.OnRep_BodySlotStateChanged then
                  avatarComp:OnRep_BodySlotStateChanged()
                end
              end)
            end
          end
        end
      end
    end

    -- مسار 2: GetSlotSyncData (خفيف - كل 8 ثواني أو أول مرة فقط)
    pcall(function()
      if not avatarComp.GetSlotSyncData then return end
      local now2 = os.clock()
      if _G._IdMapSlotScanAt and (now2 - _G._IdMapSlotScanAt) < 8.0 then return end
      _G._IdMapSlotScanAt = now2
      for slotId = 0, 32 do
        local sync = avatarComp:GetSlotSyncData(slotId)
        if sync then
          local curId = GetSlotItemId(sync)
          local mappedId = ResolveMappedId(curId)
          if mappedId and mappedId ~= curId then
            if _G.AppliedOutfitSlots["g" .. slotId] ~= mappedId then
              EnsureOdPakDownloaded(mappedId)
              SetSlotItemId(sync, mappedId)
              if avatarComp.ChangeSlotSyncData then
                avatarComp:ChangeSlotSyncData(sync)
              end
              _G.AppliedOutfitSlots["g" .. slotId] = mappedId
            end
          end
        end
      end
    end)

    -- مسار 3: سلاح اليد
    local weaponMgr = nil
    pcall(function()
      if character.GetWeaponManager then
        weaponMgr = character:GetWeaponManager()
      end
    end)
    if weaponMgr and slua.isValid(weaponMgr) then
      pcall(function()
        local propSlotEnum = import("ESurviveWeaponPropSlot")
        local currentSlot = weaponMgr:GetCurrentUsingPropSlot()
        if currentSlot == propSlotEnum.SWPS_None then
          currentSlot = propSlotEnum.SWPS_MainShootWeapon1
        end
        local weapon = weaponMgr:GetInventoryWeaponByPropSlot(currentSlot)
        if slua.isValid(weapon) then
          local weaponId = tonumber(weapon:GetWeaponID()) or 0
          local mappedWeaponId = ResolveMappedId(weaponId)
          if mappedWeaponId and mappedWeaponId ~= weaponId then
            EnsureOdPakDownloaded(mappedWeaponId)
            local weaponAvatar = weapon.WeaponAvatarComponent
            if slua.isValid(weaponAvatar) and weaponAvatar.PutOnEquipmentByResID then
              weaponAvatar:PutOnEquipmentByResID(mappedWeaponId, {})
            end
          end
        end
      end)
    end
  end)
end

_G.ApplyIdMapCosmetics = ApplyIdMapCosmetics

local function ResolveLocalChar()
  local char = nil
  pcall(function()
    if _G.AddOutfit and _G.AddOutfit.getLocalChar then
      char = _G.AddOutfit.getLocalChar()
    end
  end)
  if not (char and slua.isValid(char)) then
    pcall(function()
      local GameplayData = require("GameLua.GameCore.Data.GameplayData")
      if GameplayData and GameplayData.GetPlayerCharacter then
        char = GameplayData.GetPlayerCharacter()
      end
    end)
  end
  if not (char and slua.isValid(char)) then
    pcall(function()
      if slua_GameFrontendHUD then
        local pc = slua_GameFrontendHUD:GetPlayerController()
        if slua.isValid(pc) and pc.GetPlayerCharacterSafety then
          char = pc:GetPlayerCharacterSafety()
        end
      end
    end)
  end
  return char
end

-- تطبيق دوري: لوبي + جيم
pcall(function()
  local ticker = require("common.time_ticker")
  if not (ticker and ticker.AddTimerLoop) then return end
  if _G._IdMapApplyLoop then return end
  _G._IdMapApplyLoop = true
  ticker.AddTimerLoop(0, function()
    pcall(function()
      -- ثrottle: skip heavy work if applied recently
      local now = os.clock()
      if _G._IdMapLastApplyAt and (now - _G._IdMapLastApplyAt) < 4.0 then return end
      InstallCDataTableHook()
      local char = ResolveLocalChar()
      if char and slua.isValid(char) then
        ApplyIdMapCosmetics(char)
        _G._IdMapLastApplyAt = now
      end
    end)
  end, -1, 5.0)
end)

-- إعادة تطبيق عند دخول اللوبي/الجيم
pcall(function()
  if not EventSystem or not EventSystem.registEvent then return end
  if _G._IdMapEventHooked then return end
  _G._IdMapEventHooked = true
  if EVENTTYPE_LOBBY and EVENTID_ENTER_GAME_BEGIN then
    EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_ENTER_GAME_BEGIN, function()
      _G.AppliedOutfitSlots = {}
      pcall(function()
        local char = ResolveLocalChar()
        if char then ApplyIdMapCosmetics(char) end
      end)
    end)
  end
end)

end

return result
