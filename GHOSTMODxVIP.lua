local BRPlayerCharacterBase = {
  ServerRPC = {},
  ClientRPC = {},
  MulticastRPC = {},
  LuaEventContainer = {}
}

BRPlayerCharacterBase.ServerRPC.ServerRPC_NearDeathGiveupRescue = {
  Reliable = true,
  Params = {}
}

BRPlayerCharacterBase.ServerRPC.ServerRPC_CarryDeadBox = {
  Reliable = true,
  Params = { UEnums.EPropertyClass.Object }
}

BRPlayerCharacterBase.ServerRPC.RPC_Server_GmPlayAction = {
  Reliable = true,
  Params = { UEnums.EPropertyClass.Int }
}

BRPlayerCharacterBase.MulticastRPC.MulticastRPC_GmPlayAction = {
  Reliable = true,
  Params = { UEnums.EPropertyClass.Int }
}

BRPlayerCharacterBase.ClientRPC.RPC_Client_SetShouldCheckPassWall = {
  Reliable = true,
  Params = { UEnums.EPropertyClass.Bool }
}

local ENetRole = import("ENetRole")
local EPawnState = import("EPawnState")
local ESpecialMovementType = import("ESpecialMovementType")
local ESpiderSwingMoveState = import("ESpiderSwingMoveState")
local ESurviveWeaponPropSlot = import("ESurviveWeaponPropSlot")
local EParachuteState = import("EParachuteState")
local EMovementMode = import("EMovementMode")
local EStateType = import("EStateType")
local ESTEPoseState = import("ESTEPoseState")
local EGameModeType = import("EGameModeType")
local STExtraGameStateBase = import("STExtraGameStateBase")
local UKismetSystemLibrary = import("KismetSystemLibrary")
local USTExtraBlueprintFunctionLibrary = import("STExtraBlueprintFunctionLibrary")
local GameplayData = require("GameLua.GameCore.Data.GameplayData")
local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
local MatchModeIds = require("GameLua.Mod.BaseMod.GamePlay.Config.MatchModeIdsConfig")

function BRPlayerCharacterBase:ctor()
end

function BRPlayerCharacterBase:_PostConstruct()
  BRPlayerCharacterBase.__super._PostConstruct(self)
  self:InitAddSpecialMoveInfo()
  self.bCanNearDeathGiveup = true
end

function BRPlayerCharacterBase:ReceiveBeginPlay()
  BRPlayerCharacterBase.__super.ReceiveBeginPlay(self)
  self:AddControlEvent(self, "MovementModeChangedDelegate", self.HandleOnMovementModeChangedNew, self)
  if self:HasAuthority() and self:CheckAddCheckFallingDistanceComponent() then
    local CheckFallingDistanceComponent_C = import("CheckFallingDistanceComponent")
    if slua.isValid(CheckFallingDistanceComponent_C) and not slua.isValid(self:GetComponentByClass(CheckFallingDistanceComponent_C)) then
      Game:AddComponent(CheckFallingDistanceComponent_C, self, "CheckFallingDistanceComponent")
    end
  end
  if slua.isValid(self.STCharacterMovement) then
    self.STCharacterMovement.bPositiveBlowUp = true
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy then
    self:AddControlEvent(self, "OnPawnStateDisabled", self.OnPawnStateChange, self)
    self:AddControlEvent(self, "OnPawnStateEnabled", self.OnPawnStateChange, self)
    self:AddControlEventConditionOnly(self, "OnAttrChangeEventDelegate", {
      AttrName = { "bCanSelfRescue" }
    }, self.CharacterAttrChangeEvent, self)
  end
  if Client then
    GameplayData.AddCharacter(self.Object)
  else
    self:AddCommonEventWithConditions(EVENTTYPE_INGAME_NORMAL, EVENTID_GAME_MODE_STATE_CHANGE, {
      [1] = "FinishedState"
    }, self.HandleFinishedState, self)
  end
end

function BRPlayerCharacterBase:CharacterAttrChangeEvent(uPawn, AttrName, AttrVal)
  BRPlayerCharacterBase.__super.CharacterAttrChangeEvent(self, uPawn, AttrName, AttrVal)
  if self.Object ~= uPawn then return end
  if self.Role == ENetRole.ROLE_AutonomousProxy and AttrName == "bCanSelfRescue" then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_CanSelfRescue", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:OnPawnStateChange(PawnState)
  if PawnState == EPawnState.SwitchPP then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_FPPModeChange", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:HandleFinishedState()
  if slua.isValid(self.STCharacterMovement) and self.STCharacterMovement.SetDynamicSimpleQueryConfigDisable then
    local EDynamicSimpleQueryConfigDisableMask = import("EDynamicSimpleQueryConfigDisableMask")
    self.STCharacterMovement:SetDynamicSimpleQueryConfigDisable(EDynamicSimpleQueryConfigDisableMask.Bit0, true)
  end
end

function BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent()
  if CGameMode and CGameMode.GameModeType and CGameState and CGameState.GameModeID then
    local GameModeType = CGameMode.GameModeType
    local GameModeID = tonumber(CGameState.GameModeID)
    local bModeTypeSatisfy = GameModeType == EGameModeType.ETypicalGameMode or GameModeType == EGameModeType.EFourInOneGameMode or GameModeType == EGameModeType.EHeavyWeaponGameMode
    local bModeIDSatisfy = not MatchModeIds[GameModeID]
    return bModeTypeSatisfy and bModeIDSatisfy
  end
  return false
end

function BRPlayerCharacterBase:LuaHandleParachuteStateChanged(LastParachuteState, NewParachuteState)
  BRPlayerCharacterBase.__super.LuaHandleParachuteStateChanged(self, LastParachuteState, NewParachuteState)
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if NewParachuteState == EParachuteState.PS_Opening then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.SatrtCheckShowParachuteCloseUI then
          uCurrentPlayerControl.CheckParachuteOpenFeature:SatrtCheckShowParachuteCloseUI()
        end
      elseif NewParachuteState == EParachuteState.PS_None then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.RecoverParachuteOpenParam then
          uCurrentPlayerControl.CheckParachuteOpenFeature:RecoverParachuteOpenParam()
        end
        if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
          uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
        end
      end
    end
  end
end

function BRPlayerCharacterBase:OnLanded()
  if self.HandleOnLanded then self:HandleOnLanded(-1) end
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
      end
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ResetCheckShowUI then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ResetCheckShowUI()
      end
    end
  end
end

function BRPlayerCharacterBase:ReceiveEndPlay(EndPlayReason)
  BRPlayerCharacterBase.__super.ReceiveEndPlay(self, EndPlayReason)
  if Client then GameplayData.RemoveCharacter(self.Object) end
  pcall(function()
    if _G.AddOutfitTryFlushSave then _G.AddOutfitTryFlushSave() end
  end)
end

function BRPlayerCharacterBase:IsWarGameMode()
  local uGameState = GameplayData:GetGameState()
  if slua.isValid(uGameState) and Game:IsClassOf(uGameState, STExtraGameStateBase) then
    return uGameState.GameModeType == EGameModeType.EWarGameMode
  else
    return false
  end
end

function BRPlayerCharacterBase:BPOnRecycled()
  if Client then self:ResetMeshRelativeLocationAndRotation() end
end

function BRPlayerCharacterBase:BPOnRespawned()
  if Client then self:ResetMeshRelativeLocationAndRotation() end
end

function BRPlayerCharacterBase:ReceiveOnRecycle()
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.RemoveCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ReceiveOnSpawn()
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.AddCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ResetMeshRelativeLocationAndRotation()
  if Game:IsValid(self.Object) and Game:IsValid(self.Mesh) then
    local uDefaultMeshRot = FRotator(0, -90, 0)
    local uDefaultMeshRelativeLoc = FVector(0, 0, 0)
    if self.Mesh.K2_SetRelativeRotation then
      self.Mesh:K2_SetRelativeRotation(uDefaultMeshRot, false, nil, false)
    end
    self:CacheInitialMeshOffset(uDefaultMeshRelativeLoc, uDefaultMeshRot)
  end
end

function BRPlayerCharacterBase:HandleOnMovementModeChangedNew()
  if Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Swimming and self:CheckBaseIsMoveable() then
    self.CharacterMovement:SetBase(nil, "", true)
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy and Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Walking and UIManager.UI_Config_InGame.ParachuteOpenUI then
    UIManager.CloseUI(UIManager.UI_Config_InGame.ParachuteOpenUI)
  end
end

function BRPlayerCharacterBase:BPOnMissPlayerDamageRecord()
end

function BRPlayerCharacterBase:PreAttachedToVehicle()
  local IsDS = UKismetSystemLibrary.IsDedicatedServer(self)
  if not IsDS then return end
  local MainPlayerController = self:GetPlayerControllerSafety()
  if not slua.isValid(MainPlayerController) then return end
  local CharacterAvatarComp2_BP = self.CharacterAvatarComp2_BP
  if not slua.isValid(CharacterAvatarComp2_BP) then return end
  local CommerAvatarDataUtil = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil")
  local changedVehicleId = CommerAvatarDataUtil:ChangeVehicleSkinByClothes(MainPlayerController, CharacterAvatarComp2_BP)
  local ESTExtraVehicleShapeType = import("ESTExtraVehicleShapeType")
  if changedVehicleId then
    local UAvatarUtils = import("AvatarUtils")
    if UAvatarUtils.GetVehicleShapeBySkinID(changedVehicleId) == ESTExtraVehicleShapeType.VST_Horse then
      local uCurPlayerState = self:GetPlayerStateSafety()
      if slua.isValid(uCurPlayerState) then
        uCurPlayerState:AddGeneralCount(468, 1, false)
      end
    end
  end
end

function BRPlayerCharacterBase:ParachuteJump()
  local uPlayerController = self:GetControllerSafety()
  if slua.isValid(uPlayerController) then
    if not self:GetEnsure() then
      if uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteJump and uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteOpen then
        self:SwitchPoseState(ESTEPoseState.Stand, true, true, true, false)
        uPlayerController:ReInitParachuteItem()
        uPlayerController:ServerChangeStatePC(EStateType.State_ParachuteJump)
      end
    else
      EventSystem:postEvent(EVENTTYPE_INGAME_NORMAL, EVENTID_AI_CALL_PARACHUTE_JUMP, self.Object)
    end
  end
end

function BRPlayerCharacterBase:OnMovementBaseChangedEvent(uCharacter, uNewMovementBase, uOldMovementBase)
  if uCharacter ~= self.Object then return end
  local MedievalCrane = self:GetMedievalCraneFromBase(uNewMovementBase)
  if MedievalCrane and MedievalCrane.AddCharacter then
    MedievalCrane:AddCharacter(self.Object)
  else
    MedievalCrane = self:GetMedievalCraneFromBase(uOldMovementBase)
    if MedievalCrane and MedievalCrane.RemoveCharacter then
      MedievalCrane:RemoveCharacter(self.Object)
    end
  end
end

function BRPlayerCharacterBase:GetMedievalCraneFromBase(Base)
  if not slua.isValid(Base) or not Base.GetOwner then return end
  local Lifter = Base:GetOwner()
  if not slua.isValid(Lifter) then return end
  if not Lifter.AddCharacter then return end
  return Lifter
end

function BRPlayerCharacterBase:CheckForbidFlaregun()
  local uPlayerState = self:GetPlayerStateSafety()
  if not slua.isValid(uPlayerState) then return false end
  if uPlayerState.CanUseFlaregun == false and self:IsLocallyControlled() then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:DisplayGameTipWithMsgID(48532)
    end
  end
  return not uPlayerState.CanUseFlaregun
end

function BRPlayerCharacterBase:ServerRPC_NearDeathGiveupRescue()
  self:HandleNearDeathGiveupRescue()
end

function BRPlayerCharacterBase:HandleNearDeathGiveupRescue()
  local uNearDeathComp = self.NearDeatchComponent
  if self:IsNearDeath() and slua.isValid(uNearDeathComp) and self.bCanNearDeathGiveup == true then
    local uPlayerState = self:GetPlayerStateSafety()
    if slua.isValid(uPlayerState) then
      uPlayerState:AddGeneralCount(1613, 1, false)
    end
    uNearDeathComp:TriggerGotoDieExplictly(self.Object)
  end
end

function BRPlayerCharacterBase:RPC_Server_GmPlayAction(actionId)
  if USTExtraBlueprintFunctionLibrary.IsDevelopment() then
    self:MulticastRPC_GmPlayAction(actionId)
  end
end

function BRPlayerCharacterBase:MulticastRPC_GmPlayAction(actionId)
  if not Client then return end
  local uPlayEmoteComp = self:GetPlayEmoteComponent()
  if not slua.isValid(uPlayEmoteComp) then return end
  local LogFilter = require("common.log_filter")
  LogFilter.SetLogTreeEnable(true)
  local animCfg = CDataTable.GetTableData("EmoteBPTable", actionId)
  if not animCfg then return end
  local handlePath = animCfg.Path
  local EmoteHandleAsset = slua.loadObject(handlePath)
  local assetsArray = slua.Array(UEnums.EPropertyClass.Struct, import("/Script/CoreUObject.SoftObjectPath"))
  local handle = EmoteHandleAsset()
  uPlayEmoteComp:OnLoadEmoteAssetBegin(handle, actionId, assetsArray, "")
  local tb = FuncUtil.LuaArrayToTable(assetsArray)
  local asset_util = require("common.asset_util")
  function loadLater() uPlayEmoteComp:OnLoadEmoteAssetEnd(handle, actionId, 0) end
  asset_util.GetAssetsArrayAsyncParallel(tb, loadLater)
end

function BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall(bServerSyncShouldCheckPassWall)
  if slua.isValid(self.ParachuteComponent) then
    self.ParachuteComponent.bServerSyncShouldCheckPassWall = bServerSyncShouldCheckPassWall
  end
end

function BRPlayerCharacterBase:OnPlayerEnterCarryBoxState()
  self.Super:OnPlayerEnterCarryBoxState()
  if self.CarryDeadBoxFeature then self.CarryDeadBoxFeature:OnPlayerEnterCarryBoxState() end
end

function BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  self.Super:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  if self.CarryDeadBoxFeature then self.CarryDeadBoxFeature:OnPlayerLeaveCarryBoxState(bInIsInterrupt) end
end

function BRPlayerCharacterBase:ServerRPC_CarryDeadBox(uInDeadBox)
  if slua.isValid(uInDeadBox) and Game:IsClassOf(uInDeadBox, import("/Script/ShadowTrackerExtra.PlayerTombBox")) and self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:CarryDeadBox(uInDeadBox)
  end
end

function BRPlayerCharacterBase:SetAreaID(AreaID) self:SetAttrValue("AreaID", AreaID, -1) end
function BRPlayerCharacterBase:GetAreaID() return math.floor(self:GetAttrValue("AreaID") + 0.5) end

function BRPlayerCharacterBase:CannotChangeIntoPetSpectator()
  return self.bCannotChangeIntoPetSpectator
end

function BRPlayerCharacterBase:DoModChangeToBT()
  if self:HasState(EPawnState.SpecialSuit) then
    self:TriggerEntrySkillWithID(4301101, true)
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteOpening()
  self.Super:SwitchCameraToParachuteOpening()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteFalling()
  self.Super:SwitchCameraToParachuteFalling()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
  end
end

function BRPlayerCharacterBase:SwitchCameraToNormal()
  self.Super:SwitchCameraToNormal()
  if self.ParachuteFormation and self.ParachuteFormation.OnLandingClearFormationCamera then
    self.ParachuteFormation:OnLandingClearFormationCamera()
  end
end

function BRPlayerCharacterBase:SwitchWeaponCheck(Slot, IgnoreState)
  if self:HasState(EPawnState.AttachToOther) then
    local Weapon = self:GetWeaponBySlot(Slot)
    if slua.isValid(Weapon) then
      local WeaponID = Weapon:GetWeaponID()
      local AttachToOtherConfig = GamePlayTools.GetCurrentConfig("AttachToOtherConfig")
      if AttachToOtherConfig and AttachToOtherConfig.CheckIsWeaponInBlackList and AttachToOtherConfig.CheckIsWeaponInBlackList(WeaponID) then
        local uPlayerController = self:GetPlayerControllerSafety()
        if Client and slua.isValid(uPlayerController) and uPlayerController.Role == ENetRole.ROLE_AutonomousProxy then
          uPlayerController:DisplayGameTipWithMsgID(47306)
        end
        return false
      end
    end
  end
  if self:HasState(EPawnState.WebSwing) and Slot ~= ESurviveWeaponPropSlot.SWPS_None and slua.isValid(self.STCharacterMovement) then
    local SpiderSwingObj = self.STCharacterMovement:GetSpecialMoveObjBySpecialMoveType(ESpecialMovementType.SPECIAL_MOVE_SpiderSwing)
    if slua.isValid(SpiderSwingObj) then
      local nCurState = SpiderSwingObj:GetCurMoveState()
      if nCurState == ESpiderSwingMoveState.Launching or nCurState == ESpiderSwingMoveState.Swinging then
        return false
      end
    end
  end
  return self.Super:SwitchWeaponCheck(Slot, IgnoreState)
end

-- ==========================================================
-- ========== CONFIG & STATE ================================
-- ==========================================================

_G.LexusConfig = _G.LexusConfig or {
    FakeHWID = false,
    FakePlayerData = false,
    ModEmote = false,
    ModSkin = false,
    SkinDeadBox = false,
    SkinAttachment = false,
    KillMessage = false,
    KillCountUI = false,
    BypassEnable = false,
}
-- كل الميزات مقفولة حتى قبول مفتاح GHOST (MYSTERY GHOST)
_G.LexusConfig.ModEmote = false
_G.LexusConfig.ModSkin = false
_G.LexusConfig.SkinDeadBox = false
_G.LexusConfig.SkinAttachment = false
_G.LexusConfig.KillMessage = false
_G.LexusConfig.KillCountUI = false
_G.LexusConfig.BypassEnable = false
_G.LexusState = _G.LexusState or {}
-- ===== SH-UI BRIDGE =====
_G.XthrlenConfig  = _G.LexusConfig
_G.XthrlenState   = _G.LexusState
_G.SHConfig       = _G.LexusConfig
_G.SHgamingConfig = _G.LexusConfig
_G.SHgamingState  = _G.LexusState

-- ==========================================================
-- ==========================================================
-- ========== GHOST / MYSTERY GHOST LICENSE (v19.1 fixed) =====
-- Rights: MYSTERY GHOST | @iGHOsTTTT | https://t.me/MYSTERYGHOSTT
-- Server: enginehost.org + GAS proxy
-- Fix: single-press activate (debounce + no input clear)
-- ==========================================================
pcall(function()

local REAL_SERVER = "https://venomkey.com/connect"
local GAS_PROXY   = "https://script.google.com/macros/s/AKfycbxcASQNgf_FrQkekaRmLTJ8PnftgRfzauqiYcbAauar57fHNV7HnfpDPth-7GUHGxh_Rw/exec"

_G.GHOST_License = _G.GHOST_License or {
    code = nil, expiry = 0, expiry_str = "",
    verified = false, checking = false, lastError = nil, serial = nil,
}
if _G.GHOST_LicenseActive == nil then _G.GHOST_LicenseActive = false end
if _G._GHOST_isExpired == nil then _G._GHOST_isExpired = true end

local FLinearColor = nil
local FSlateColor = nil
pcall(function() FLinearColor = import("LinearColor") end)
pcall(function() FSlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor") end)

local C = {
    bg      = {R=0.010, G=0.008, B=0.022, A=0.99},
    panel   = {R=0.030, G=0.018, B=0.060, A=1.00},
    input   = {R=0.045, G=0.025, B=0.085, A=1.00},
    text    = {R=0.92, G=0.91, B=1.00, A=1.00},
    dim     = {R=0.53, G=0.48, B=0.68, A=1.00},
    gold    = {R=0.28, G=0.08, B=0.48, A=1.00},
    goldBr  = {R=0.72, G=0.28, B=1.00, A=1.00},
    blue    = {R=0.02, G=0.48, B=0.62, A=1.00},
    blueBr  = {R=0.10, G=0.92, B=1.00, A=1.00},
    blueDim = {R=0.06, G=0.16, B=0.28, A=1.00},
    ok      = {R=0.20, G=0.95, B=0.62, A=1.00},
    err     = {R=1.00, G=0.25, B=0.42, A=1.00},
}

local SERIAL_FILE = ".tsy7l_serial"
local SERIAL_PATHS = {
    "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. SERIAL_FILE,
    "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. SERIAL_FILE,
    "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. SERIAL_FILE,
    "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. SERIAL_FILE,
    "ShadowTrackerExtra/Saved/SaveGames/" .. SERIAL_FILE,
}

local function ToLinear(t)
    if not t then return nil end
    if FLinearColor then
        local ok, c = pcall(FLinearColor, t.R or 0, t.G or 0, t.B or 0, t.A or 1)
        if ok and c then return c end
    end
    return t
end

local function ToSlate(t)
    local lin = ToLinear(t)
    if FSlateColor and lin then
        local ok, c = pcall(FSlateColor, lin)
        if ok and c then return c end
    end
    return lin
end

local function UrlEncode(s)
    if not s then return "" end
    return (tostring(s):gsub("([^%w%-_%.~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end))
end

local function ExtractBody(data)
    if not data then return "" end
    local t = type(data)
    if t == "string" then return data end
    if t == "table" then
        return tostring(
            data.Body or data.body or data.Content or data.content
            or data.Data or data.data or data.Text or data.text
            or data.message or data.Message or data.result or ""
        )
    end
    return tostring(data)
end

local function GetSerial()
    if _G.GHOST_License.serial and _G.GHOST_License.serial ~= "" then
        return _G.GHOST_License.serial
    end
    local serial = ""
    for _, path in ipairs(SERIAL_PATHS) do
        local f = io.open(path, "r")
        if f then
            local c = f:read("*a"); f:close()
            if c and #c > 0 then
                serial = c:gsub("%s+", "")
                break
            end
        end
    end
    if serial == "" then
        pcall(function()
            local KSL = import("KismetSystemLibrary")
            if KSL and KSL.GetDeviceId then
                serial = tostring(KSL.GetDeviceId() or "")
            end
        end)
    end
    if serial == "" then
        pcall(function()
            local sysInfo = import("SystemInfo")
            if sysInfo then
                if sysInfo.GetAndroidID then serial = tostring(sysInfo.GetAndroidID() or "") end
                if serial == "" and sysInfo.GetDeviceId then serial = tostring(sysInfo.GetDeviceId() or "") end
            end
        end)
    end
    if serial == "" then
        serial = "dev_" .. tostring(os.time()) .. "_" .. tostring(math.random(100000, 999999))
    end
    for _, path in ipairs(SERIAL_PATHS) do
        local f = io.open(path, "w")
        if f then
            f:write(serial)
            f:close()
            break
        end
    end
    _G.GHOST_License.serial = serial
    return serial
end

local function GetClipboard()
    local t = ""
    pcall(function()
        local KSL = import("KismetSystemLibrary")
        if KSL and KSL.GetClipboardContent then
            t = tostring(KSL.GetClipboardContent() or "")
        end
    end)
    if t == "" and _G.CachedClipboardText then
        t = tostring(_G.CachedClipboardText)
    end
    return t or ""
end

local function Notify(msg)
    print("[GHOST] " .. tostring(msg))
    pcall(function()
        local sh = import("ScriptHelperClient")
        if sh and sh.AddOnScreenDebugMessage then
            sh.AddOnScreenDebugMessage("[MYSTERY GHOST] " .. tostring(msg), -1, 4.0, ToLinear(C.goldBr), {X=1.2, Y=1.2})
        end
    end)
end

local function ParseJson(str)
    if not str or type(str) ~= "string" or #str < 2 then return {} end
    pcall(function()
        local lljson = require("lljson")
        if lljson and lljson.decode then
            local ok, r = pcall(lljson.decode, str)
            if ok and type(r) == "table" then return r end
        end
    end)
    pcall(function()
        local cjson = require("cjson")
        if cjson and cjson.decode then
            local ok, r = pcall(cjson.decode, str)
            if ok and type(r) == "table" then return r end
        end
    end)

    local result = {}
    local clean = str:gsub("%s+", " ")
    local dataBlock = clean:match('"data"%s*:%s*{([^}]*)}')
    if dataBlock then
        local sub = {}
        for k, v in dataBlock:gmatch('"([^"]+)"%s*:%s*([^,}]+)') do
            v = v:gsub("^%s+", ""):gsub("%s+$", "")
            local q = v:match('^"(.+)"$')
            if q then
                v = q
            else
                local n = tonumber(v)
                if n then
                    v = n
                elseif v == "true" then
                    v = true
                elseif v == "false" then
                    v = false
                end
            end
            sub[k] = v
        end
        result.data = sub
    end
    for k, v in clean:gmatch('"([^"]+)"%s*:%s*([^,}]+)') do
        if k ~= "data" then
            v = v:gsub("^%s+", ""):gsub("%s+$", "")
            if v == "true" then
                v = true
            elseif v == "false" then
                v = false
            elseif v == "null" then
                v = nil
            else
                local q = v:match('^"(.+)"$')
                if q then
                    v = q
                else
                    local n = tonumber(v)
                    if n then v = n end
                end
            end
            if v ~= nil then result[k] = v end
        end
    end
    return result
end

local function ParseDate(str)
    if not str or str == "" then return 0 end
    local y, m, d, h, mi, sec = str:match("(%d%d%d%d)%-(%d%d)%-(%d%d)%s+(%d%d):(%d%d):(%d%d)")
    if not y then
        y, m, d = str:match("(%d%d%d%d)%-(%d%d)%-(%d%d)")
        h, mi, sec = "23", "59", "59"
    end
    if not y then return 0 end
    local ok, t = pcall(function()
        return os.time({
            year = tonumber(y), month = tonumber(m), day = tonumber(d),
            hour = tonumber(h) or 23, min = tonumber(mi) or 59, sec = tonumber(sec) or 59
        })
    end)
    return (ok and t and t > 0) and t or 0
end

local function HttpPost(code, serial, onDone)
    local body = "game=PUBG&user_key=" .. UrlEncode(code)
        .. "&serial=" .. UrlEncode(serial)
    local headers = {
        ["Content-Type"] = "application/x-www-form-urlencoded",
        ["Accept"] = "application/json",
        ["Charset"] = "UTF-8",
    }

    local function looksLikeJson(s)
        if not s or #s < 5 then return false end
        return s:find('"status"', 1, true) ~= nil
            or s:find('"valid"', 1, true) ~= nil
            or s:find('"reason"', 1, true) ~= nil
            or (s:sub(1, 1) == "{" and s:sub(-1) == "}")
    end
    local function isValidResponse(s)
        return s and #s > 0 and looksLikeJson(s)
    end

    local httpManager = nil
    pcall(function() httpManager = require("client.slua.logic.http.http_manager") end)
    local HttpRequest = nil
    pcall(function() HttpRequest = import("HttpRequest") end)

    local steps = {}

    steps[1] = function()
        if httpManager and httpManager.Post then
            local done = false
            pcall(function()
                httpManager:Post(REAL_SERVER, headers, body, nil, function(success, _, response)
                    if done then return end
                    done = true
                    local resp = tostring(response or "")
                    if isValidResponse(resp) then
                        pcall(onDone, resp)
                        return
                    end
                    steps[2]()
                end, 30)
            end)
        else
            steps[2]()
        end
    end

    steps[2] = function()
        local proxyUrl = GAS_PROXY .. "?url=" .. UrlEncode(REAL_SERVER)
        if httpManager and httpManager.Post then
            local done = false
            pcall(function()
                httpManager:Post(proxyUrl, headers, body, nil, function(success, _, response)
                    if done then return end
                    done = true
                    local resp = tostring(response or "")
                    if isValidResponse(resp) then
                        pcall(onDone, resp)
                        return
                    end
                    steps[3]()
                end, 30)
            end)
        else
            steps[3]()
        end
    end

    steps[3] = function()
        if HttpRequest and HttpRequest.Post then
            pcall(function()
                HttpRequest.Post(REAL_SERVER, headers, body, function(response)
                    local resp = ExtractBody(response)
                    if isValidResponse(resp) then
                        pcall(onDone, resp)
                        return
                    end
                    steps[4]()
                end)
            end)
        else
            steps[4]()
        end
    end

    steps[4] = function()
        local proxyUrl = GAS_PROXY .. "?url=" .. UrlEncode(REAL_SERVER)
        if HttpRequest and HttpRequest.Post then
            pcall(function()
                HttpRequest.Post(proxyUrl, headers, body, function(response)
                    local resp = ExtractBody(response)
                    if isValidResponse(resp) then
                        pcall(onDone, resp)
                        return
                    end
                    steps[5]()
                end)
            end)
        else
            steps[5]()
        end
    end

    steps[5] = function()
        local inner = REAL_SERVER .. "?game=PUBG&user_key=" .. UrlEncode(code) .. "&serial=" .. UrlEncode(serial)
        local proxyUrl = GAS_PROXY .. "?url=" .. UrlEncode(inner)
        pcall(function()
            if HttpRequest and HttpRequest.Get then
                HttpRequest.Get(proxyUrl, function(response)
                    pcall(onDone, ExtractBody(response) or "")
                end)
                return
            end
            if httpManager and httpManager.Get then
                httpManager:Get(proxyUrl, function(success, _, response)
                    pcall(onDone, tostring(response or ""))
                end, 30)
                return
            end
            pcall(onDone, "")
        end)
    end

    steps[1]()
end

-- UI state
local UI = { root = nil, input = nil, statusText = nil, isCreated = false, verifying = false }
local CreateUI

local function BuildText(parent, text, size, color, bold, align)
    local t = nil
    pcall(function() t = CGame:NewObjectFromPath("/Script/UMG.TextBlock", parent) end)
    if not t or not slua.isValid(t) then return nil end
    pcall(function() t:SetText(text or "") end)
    pcall(function()
        local f = t.Font
        f.Size = size or 14
        if bold then pcall(function() f.TypefaceFontName = "Bold" end) end
        t.Font = f
    end)
    if color then
        pcall(function() t:SetColorAndOpacity(ToSlate(color)) end)
        pcall(function() t:SetRenderOpacity(1.0) end)
    end
    pcall(function() t:SetJustification(align or 1) end)
    return t
end

local function AddV(parent, w, h)
    local sp = nil
    pcall(function() sp = CGame:NewObjectFromPath("/Script/UMG.Spacer", parent) end)
    if not sp then return end
    pcall(function()
        local s = sp.Slot
        if s and s.SetSize then s:SetSize({X = w or 0, Y = h or 0}) end
    end)
end

local function SetStatus(msg, color)
    pcall(function()
        if UI.statusText and slua.isValid(UI.statusText) then
            UI.statusText:SetText(tostring(msg or ""))
            if color then
                pcall(function() UI.statusText:SetColorAndOpacity(ToSlate(color)) end)
            end
        end
    end)
end

-- =====================================================
-- VerifyCode — protected against multi-press
-- =====================================================
local function VerifyCode(code, callback)
    -- hard lock while a request is in flight
    if UI.verifying or _G.GHOST_License.checking then
        SetStatus("جاري التحقق... انتظر", C.dim)
        return
    end

    local rawCode = tostring(code or ""):gsub("%s+", "")
    if rawCode == "" then
        _G.GHOST_License.lastError = "الكود فارغ"
        SetStatus("X الكود فارغ", C.err)
        if callback then callback(false, nil, "الكود فارغ") end
        return
    end

    UI.verifying = true
    _G.GHOST_License.checking = true
    _G.GHOST_License.lastError = nil
    SetStatus("جاري التحقق من السيرفر...", C.dim)

    -- keep the typed code visible (do NOT clear input)
    pcall(function()
        if UI.input and slua.isValid(UI.input) then
            UI.input:SetText(rawCode)
        end
    end)

    local serial = GetSerial()

    HttpPost(rawCode, serial, function(response)
        UI.verifying = false
        _G.GHOST_License.checking = false

        if not response or response == "" then
            _G.GHOST_License.verified = false
            _G.GHOST_License.lastError = "تعذر الاتصال بالسيرفر"
            SetStatus("X فشل الاتصال بالسيرفر", C.err)
            if callback then callback(false, nil, "فشل الاتصال") end
            return
        end

        if response:sub(1, 1) == "<" then
            _G.GHOST_License.verified = false
            _G.GHOST_License.lastError = "رد السيرفر غير صالح"
            SetStatus("X رد غير صالح", C.err)
            if callback then callback(false, nil, "HTML") end
            return
        end

        local data = ParseJson(response)
        if data.status == true or data.valid == true then
            local block = data.data or data
            local expStr = tostring(block.EXP or block.expiry or "")
            local expTs = ParseDate(expStr)

            if expTs == 0 then
                expTs = os.time() + 30 * 86400
                expStr = os.date("%Y-%m-%d %H:%M:%S", expTs)
            end

            if os.time() > expTs then
                _G.GHOST_License.verified = false
                _G.GHOST_License.lastError = "انتهت الصلاحية"
                SetStatus("X انتهت صلاحية الكود", C.err)
                if callback then callback(false, nil, "منتهي") end
                return
            end

            _G.GHOST_License.code = tostring(block.code or rawCode)
            _G.GHOST_License.expiry = expTs
            _G.GHOST_License.expiry_str = expStr
            _G.GHOST_License.verified = true
            _G.GHOST_License.lastError = nil
            _G.GHOST_LicenseActive = true
            _G._GHOST_isExpired = false

            local remain = math.max(0, expTs - os.time())
            local days = math.floor(remain / 86400)
            local timeStr = days > 0 and (days .. " يوم") or "أقل من يوم"

            SetStatus(string.format("OK مفعل! (%s)", timeStr), C.ok)

            -- arm features immediately
            pcall(function()
                if _G.GhostArmFeatures then
                    _G.GhostArmFeatures("GHOST_ok:" .. tostring(expStr))
                end
            end)

            pcall(function()
                require("common.time_ticker").AddTimerOnce(2.5, function()
                    if UI.root and slua.isValid(UI.root) then
                        UI.root:SetVisibility(2)
                    end
                end)
            end)
            if callback then callback(true, expTs, "تم التحقق") end
            return
        end

        _G.GHOST_License.verified = false
        _G.GHOST_LicenseActive = false
        local reason = tostring(data.reason or "")
        local msg = (reason == "expired") and "انتهت الصلاحية"
            or (reason == "not_found") and "الكود غير موجود"
            or (reason == "empty") and "الكود فارغ"
            or (reason == "disabled") and "معطّل"
            or "الكود غير صالح"
        _G.GHOST_License.lastError = msg
        SetStatus("X " .. msg, C.err)
        if callback then callback(false, nil, msg) end
    end)
end

-- =====================================================
-- CreateUI
-- =====================================================
CreateUI = function()
    if UI.isCreated and UI.root and slua.isValid(UI.root) then
        pcall(function() UI.root:SetVisibility(0) end)
        return true
    end

    local canvas = nil
    pcall(function()
        local UIT = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
        if UIT and UIT.GetMainControlBaseUI then
            local m = UIT.GetMainControlBaseUI()
            if m and slua.isValid(m) then
                if m.CanvasPanel_42 and slua.isValid(m.CanvasPanel_42) then
                    canvas = m.CanvasPanel_42
                elseif m.CanvasPanel_0 and slua.isValid(m.CanvasPanel_0) then
                    canvas = m.CanvasPanel_0
                end
            end
        end
    end)
    if not canvas then return false end

    local BOX_W, BOX_H, PAD = 540, 530, 14

    local ok = pcall(function()
        local sizeBox = CGame:NewObjectFromPath("/Script/UMG.SizeBox", canvas)
        if not sizeBox or not slua.isValid(sizeBox) then return end
        UI.root = sizeBox
        pcall(function() sizeBox:SetWidthOverride(BOX_W) end)
        pcall(function() sizeBox:SetHeightOverride(BOX_H) end)

        local outerGold = CGame:NewObjectFromPath("/Script/UMG.Border", sizeBox)
        if not outerGold or not slua.isValid(outerGold) then return end
        pcall(function() outerGold:SetBrushColor(ToLinear(C.goldBr)) end)
        pcall(function() outerGold:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2}) end)
        pcall(function() sizeBox:AddChild(outerGold) end)

        local innerBlue = CGame:NewObjectFromPath("/Script/UMG.Border", outerGold)
        if not innerBlue or not slua.isValid(innerBlue) then return end
        pcall(function() innerBlue:SetBrushColor(ToLinear(C.blueDim)) end)
        pcall(function() innerBlue:SetPadding({Left = 1, Top = 1, Right = 1, Bottom = 1}) end)
        pcall(function() outerGold:AddChild(innerBlue) end)

        local deepBg = CGame:NewObjectFromPath("/Script/UMG.Border", innerBlue)
        if not deepBg or not slua.isValid(deepBg) then return end
        pcall(function() deepBg:SetBrushColor(ToLinear(C.bg)) end)
        pcall(function() deepBg:SetPadding({Left = 0, Top = 0, Right = 0, Bottom = 0}) end)
        pcall(function() innerBlue:AddChild(deepBg) end)

        local cvs = CGame:NewObjectFromPath("/Script/UMG.CanvasPanel", deepBg)
        if not cvs or not slua.isValid(cvs) then return end
        pcall(function() deepBg:AddChild(cvs) end)

        local contentBorder = CGame:NewObjectFromPath("/Script/UMG.Border", cvs)
        if not contentBorder or not slua.isValid(contentBorder) then return end
        pcall(function() contentBorder:SetBrushColor(ToLinear({R = 0, G = 0, B = 0, A = 0})) end)
        pcall(function() contentBorder:SetPadding({Left = 30, Top = 25, Right = 30, Bottom = 25}) end)
        local cSlot = nil
        pcall(function() cSlot = cvs:AddChildToCanvas(contentBorder) end)
        if cSlot then
            pcall(function()
                cSlot:SetPosition({X = 15, Y = 15})
                cSlot:SetSize({X = BOX_W - 30, Y = BOX_H - 30})
                cSlot:SetZOrder(30)
            end)
        end

        local vbox = CGame:NewObjectFromPath("/Script/UMG.VerticalBox", contentBorder)
        if not vbox then return end
        pcall(function() contentBorder:AddChild(vbox) end)

        AddV(vbox, 0, 18)
        local logo = BuildText(vbox, "『MYSTERY GHOST』", 40, C.blueBr, true, 1)
        if logo then
            UI.logo = logo
            local s = nil
            pcall(function() s = vbox:AddChildToVerticalBox(logo) end)
            if s then pcall(function() s:SetSize({X = 0, Y = 60}); s:SetAutoSize(false) end) end
        end
        local sub = BuildText(vbox, "LICENSE VERIFICATION", 11, C.dim, false, 1)
        if sub then
            local s = nil
            pcall(function() s = vbox:AddChildToVerticalBox(sub) end)
            if s then pcall(function() s:SetSize({X = 0, Y = 20}); s:SetAutoSize(false) end) end
        end
        AddV(vbox, 0, 18)
        local hint = BuildText(vbox, "أدخل كود التفعيل الخاص بك", 14, C.text, false, 1)
        if hint then
            local s = nil
            pcall(function() s = vbox:AddChildToVerticalBox(hint) end)
            if s then pcall(function() s:SetSize({X = 0, Y = 24}); s:SetAutoSize(false) end) end
        end
        AddV(vbox, 0, 10)

        -- input
        local inputOuter = CGame:NewObjectFromPath("/Script/UMG.Border", vbox)
        if inputOuter and slua.isValid(inputOuter) then
            pcall(function() inputOuter:SetBrushColor(ToLinear(C.blueDim)) end)
            pcall(function() inputOuter:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2}) end)
            local inSlot = nil
            pcall(function() inSlot = vbox:AddChildToVerticalBox(inputOuter) end)
            if inSlot then pcall(function() inSlot:SetSize({X = 0, Y = 60}); inSlot:SetAutoSize(false) end) end
            local inputBg = CGame:NewObjectFromPath("/Script/UMG.Border", inputOuter)
            if inputBg and slua.isValid(inputBg) then
                pcall(function() inputBg:SetBrushColor(ToLinear(C.input)) end)
                pcall(function() inputBg:SetPadding({Left = 14, Top = 14, Right = 14, Bottom = 14}) end)
                pcall(function() inputOuter:AddChild(inputBg) end)
                local input = CGame:NewObjectFromPath("/Script/UMG.EditableText", inputBg)
                if input and slua.isValid(input) then
                    UI.input = input
                    pcall(function()
                        if input.SetHintText then input:SetHintText("... الكود ...") end
                        local f = input.Font
                        f.Size = 18
                        pcall(function() f.TypefaceFontName = "Bold" end)
                        input.Font = f
                        pcall(function() input:SetColorAndOpacity(ToSlate(C.goldBr)) end)
                        if input.SetJustification then input:SetJustification(1) end
                    end)
                    pcall(function() inputBg:AddChild(input) end)
                end
            end
        end

        AddV(vbox, 0, 18)

        local hbox = CGame:NewObjectFromPath("/Script/UMG.HorizontalBox", vbox)
        if hbox and slua.isValid(hbox) then
            local hSlot = nil
            pcall(function() hSlot = vbox:AddChildToVerticalBox(hbox) end)
            if hSlot then pcall(function() hSlot:SetSize({X = 0, Y = 50}); hSlot:SetAutoSize(false) end) end

            -- PASTE
            local pasteFrame = CGame:NewObjectFromPath("/Script/UMG.Border", hbox)
            if pasteFrame and slua.isValid(pasteFrame) then
                pcall(function() pasteFrame:SetBrushColor(ToLinear(C.blueDim)) end)
                pcall(function() pasteFrame:SetPadding({Left = 1, Top = 1, Right = 1, Bottom = 1}) end)
                local pSlot = nil
                pcall(function() pSlot = hbox:AddChildToHorizontalBox(pasteFrame) end)
                if pSlot then pcall(function() pSlot:SetSize({X = 230, Y = 48}); pSlot:SetAutoSize(false) end) end
                local pasteBg = CGame:NewObjectFromPath("/Script/UMG.Border", pasteFrame)
                if pasteBg and slua.isValid(pasteBg) then
                    pcall(function() pasteBg:SetBrushColor(ToLinear(C.panel)) end)
                    pcall(function() pasteFrame:AddChild(pasteBg) end)
                    local pasteBtn = CGame:NewObjectFromPath("/Script/UMG.Button", pasteBg)
                    if pasteBtn and slua.isValid(pasteBtn) then
                        pcall(function() pasteBtn:SetBackgroundColor(ToLinear({R = 0.008, G = 0.015, B = 0.045, A = 1})) end)
                        local pt = BuildText(pasteBtn, "لصق الكود", 15, C.text, true, 1)
                        if pt then pcall(function() pasteBtn:AddChild(pt) end) end
                        pcall(function()
                            pasteBtn.OnClicked:Add(function()
                                local txt = GetClipboard():gsub("%s+", "")
                                if txt and #txt > 0 then
                                    if UI.input and slua.isValid(UI.input) then
                                        pcall(function() UI.input:SetText(txt) end)
                                    end
                                    SetStatus("تم اللصق", C.ok)
                                else
                                    SetStatus("الحافظة فارغة", C.err)
                                end
                            end)
                        end)
                        pcall(function() pasteBg:AddChild(pasteBtn) end)
                    end
                end
            end

            local sp = CGame:NewObjectFromPath("/Script/UMG.Spacer", hbox)
            if sp then
                local sS = nil
                pcall(function() sS = hbox:AddChildToHorizontalBox(sp) end)
                if sS then pcall(function() sS:SetSize({X = 12, Y = 0}) end) end
            end

            -- ACTIVATE (single-press protected)
            local vFrame = CGame:NewObjectFromPath("/Script/UMG.Border", hbox)
            if vFrame and slua.isValid(vFrame) then
                pcall(function() vFrame:SetBrushColor(ToLinear(C.goldBr)) end)
                pcall(function() vFrame:SetPadding({Left = 1, Top = 1, Right = 1, Bottom = 1}) end)
                local vSlot = nil
                pcall(function() vSlot = hbox:AddChildToHorizontalBox(vFrame) end)
                if vSlot then pcall(function() vSlot:SetSize({X = 230, Y = 48}); vSlot:SetAutoSize(false) end) end
                local vBg = CGame:NewObjectFromPath("/Script/UMG.Border", vFrame)
                if vBg and slua.isValid(vBg) then
                    pcall(function() vBg:SetBrushColor(ToLinear(C.panel)) end)
                    pcall(function() vFrame:AddChild(vBg) end)
                    local vBtn = CGame:NewObjectFromPath("/Script/UMG.Button", vBg)
                    if vBtn and slua.isValid(vBtn) then
                        pcall(function() vBtn:SetBackgroundColor(ToLinear({R = 0.015, G = 0.030, B = 0.080, A = 1})) end)
                        local vt = BuildText(vBtn, "تفعيل الآن", 15, C.goldBr, true, 1)
                        if vt then pcall(function() vBtn:AddChild(vt) end) end
                        pcall(function()
                            vBtn.OnClicked:Add(function()
                                -- debounce: ignore if already verifying
                                if UI.verifying or _G.GHOST_License.checking then
                                    SetStatus("جاري التحقق... انتظر", C.dim)
                                    return
                                end
                                local code = ""
                                if UI.input and slua.isValid(UI.input) then
                                    code = UI.input:GetText() or ""
                                    code = code:gsub("%s+", "")
                                end
                                if code == "" then
                                    SetStatus("اكتب الكود أولاً", C.err)
                                    return
                                end
                                -- do NOT clear the input field
                                VerifyCode(code, function(success)
                                    if success then
                                        Notify("تم التفعيل بنجاح")
                                    end
                                end)
                            end)
                        end)
                        pcall(function() vBg:AddChild(vBtn) end)
                    end
                end
            end
        end

        AddV(vbox, 0, 16)
        local statusText = BuildText(vbox, "في انتظار الكود...", 12, C.dim, false, 1)
        if statusText then
            UI.statusText = statusText
            local s = nil
            pcall(function() s = vbox:AddChildToVerticalBox(statusText) end)
            if s then pcall(function() s:SetSize({X = 0, Y = 22}); s:SetAutoSize(false) end) end
        end
        AddV(vbox, 0, 10)
        local brandName = BuildText(vbox, "『@iGHOsTTTT』", 18, C.blueBr, true, 1)
        if brandName then
            UI.brandName = brandName
            local s = nil
            pcall(function() s = vbox:AddChildToVerticalBox(brandName) end)
            if s then pcall(function() s:SetSize({X = 0, Y = 28}); s:SetAutoSize(false) end) end
        end
        AddV(vbox, 0, 4)
        local smallBrand = BuildText(vbox, "[ MYSTERY GHOST ]", 12, C.goldBr, false, 1)
        if smallBrand then
            local s = nil
            pcall(function() s = vbox:AddChildToVerticalBox(smallBrand) end)
            if s then pcall(function() s:SetSize({X = 0, Y = 20}); s:SetAutoSize(false) end) end
        end
        AddV(vbox, 0, 4)
        local credits = BuildText(vbox, "https://t.me/MYSTERYGHOSTT", 10, C.dim, false, 1)
        if credits then
            local s = nil
            pcall(function() s = vbox:AddChildToVerticalBox(credits) end)
            if s then pcall(function() s:SetSize({X = 0, Y = 18}); s:SetAutoSize(false) end) end
        end

        local slot = nil
        pcall(function() slot = canvas:AddChildToCanvas(sizeBox) end)
        if slot then
            pcall(function()
                slot:SetAutoSize(false)
                slot:SetAnchors({Minimum = {X = 0.5, Y = 0.5}, Maximum = {X = 0.5, Y = 0.5}})
                slot:SetAlignment({X = 0.5, Y = 0.5})
                slot:SetPosition({X = 0, Y = 0})
                slot:SetSize({X = BOX_W, Y = BOX_H})
                slot:SetZOrder(99999)
            end)
        end

        pcall(function() sizeBox:SetVisibility(0) end)
        UI.isCreated = true
    end)

    if not ok then UI.isCreated = false end
    return UI.isCreated
end

-- Public API
_G.GHOST_LicenseAPI = {
    VerifyCode = VerifyCode,
    GetClipboard = GetClipboard,
    ShowUI = function()
        if UI.root and slua.isValid(UI.root) then
            UI.root:SetVisibility(0)
            return true
        end
        return CreateUI()
    end,
    HideUI = function()
        if UI.root and slua.isValid(UI.root) then UI.root:SetVisibility(2) end
    end,
    IsActive = function() return _G.GHOST_LicenseActive == true end,
    GetExpiry = function() return _G.GHOST_License.expiry or 0 end,
    GetCode = function() return _G.GHOST_License.code or "" end,
    GetSerial = GetSerial,
}

-- compatibility shim for old GHOST_LICENSE callers
_G.GHOST_LICENSE = {
    IsAccepted = function() return _G.GHOST_LicenseActive == true end,
    GetExpiry = function()
        return _G.GHOST_License.expiry_str, _G.GHOST_License.expiry
    end,
    GetRemaining = function()
        local ts = _G.GHOST_License.expiry or 0
        if ts <= 0 then return "غير محدد" end
        local diff = ts - os.time()
        if diff <= 0 then return "منتهية" end
        local days = math.floor(diff / 86400)
        local hours = math.floor((diff % 86400) / 3600)
        if days > 0 then return string.format("%d يوم %d ساعة", days, hours) end
        return string.format("%d ساعة", hours)
    end,
    GetState = function()
        return {
            accepted = _G.GHOST_LicenseActive == true,
            expiry_str = _G.GHOST_License.expiry_str,
            expiry_ts = _G.GHOST_License.expiry,
            killed = not (_G.GHOST_LicenseActive == true),
        }
    end,
    Start = function() end,
    OnAccepted = function(fn) _G._GHOST_OnAccepted = fn end,
    OnKilled = function(fn) _G._GHOST_OnKilled = fn end,
    OnHeartbeatOK = function(fn) end,
}

-- Bootstrap UI after 3s if not already active
pcall(function()
    require("common.time_ticker").AddTimerOnce(3.0, function()
        if _G.GHOST_LicenseActive == true then return end
        local tries = 0
        local function Try()
            tries = tries + 1
            if CreateUI() then
                print("[GHOST] UI shown (try " .. tries .. ")")
                return
            end
            if tries < 60 then
                pcall(function()
                    require("common.time_ticker").AddTimerOnce(1.0, Try)
                end)
            end
        end
        Try()
    end)
end)

-- State guard
if not _G._GHOST_StateGuard_v19 then
    _G._GHOST_StateGuard_v19 = true
    pcall(function()
        local function StateGuard()
            pcall(function()
                local active = (_G.GHOST_LicenseActive == true)
                local expiry = (_G.GHOST_License and _G.GHOST_License.expiry) or 0
                if active and expiry > 0 and os.time() <= expiry then
                    _G._GHOST_isExpired = false
                else
                    _G._GHOST_isExpired = true
                    if active then
                        _G.GHOST_LicenseActive = false
                        pcall(function()
                            if _G.GhostDisarmFeatures then
                                _G.GhostDisarmFeatures("GHOST_expired")
                            end
                        end)
                    end
                end
            end)
            pcall(function()
                require("common.time_ticker").AddTimerOnce(2.0, StateGuard)
            end)
        end
        require("common.time_ticker").AddTimerOnce(2.0, StateGuard)
    end)
end

print("[MYSTERY GHOST] License v19.1 (single-press fix) | Server: " .. REAL_SERVER)
end)
-- ========== END GHOST LICENSE SYSTEM ========================

-- ==========================================================
-- ========== MYSTERY GHOST · MAX FPS + BYPASS ==============
-- ==========================================================
--[[
============================================================
  MAX FPS Unlock + Protection Bypass
  Integrated for : MYSTERY GHOST
  Rights         : MYSTERY GHOST | @iGHOsTTTT
  Channel        : https://t.me/MYSTERYGHOSTT
  Original MAX   : https://t.me/MAX_FLIES | @Ownr_MAX
============================================================
  FPS 240 + Ultra HD + AC/Net bypass
  Gated by GHOST license (no key = no features)
]]
local function Notify(msg)
    local s = "[MYSTERY GHOST] " .. tostring(msg)
    pcall(function() if _G.MWNotify then _G.MWNotify(s) end end)
    pcall(function()
        local sh = import("ScriptHelperClient")
        if sh and sh.AddOnScreenDebugMessage then
            sh.AddOnScreenDebugMessage(s, -1, 3.0, {R=0.2, G=0.9, B=1, A=1}, {X=1.15, Y=1.15})
        end
    end)
    print(s)
end

_G.MWState = _G.MWState or {
    GraphicsUnlocked = false,
    UltraPakRequested = false,
    LoopToken = 0,
}

_G.MWConfig = _G.MWConfig or {}
if _G.MWConfig.UnlockFPS == nil then
    _G.MWConfig.UnlockFPS = true
end

-- expiry stubs (always active for standalone)
local isExpired = false
local currentTime = os.time()
local limitTime = os.time({ year = 2099, month = 12, day = 31, hour = 0, min = 0, sec = 0 })

------------------------------------------------------------
-- Protection flags
------------------------------------------------------------
_G.BypassPermissions = {
    SecurityBypass = true,
    AntiCheatBypass = true,
    ReportBypass = true,
    BanBypass = true,
    TelemetryBypass = true,
    NetworkBypass = true,
    MD5Bypass = true,
    SignatureBypass = true,
    DNSBypass = true,
    DeviceBypass = true,
    IPBypass = true,
    MACBypass = true,
    IMEIBypass = true,
    AndroidIDBypass = true,
    AllFeaturesEnabled = true,
    NoReports = true,
    NoBan = true,
    NoDetection = true,
    NoTelemetry = true,
    NoCrashReport = true,
    NoAnalytics = true,
    NoMonitor = true,
    NoTrack = true,
    NoScan = true,
    NoVerify = true,
    NoCheck = true,
    NoValidate = true
}

_G.AntiCheatBlock = {
    BlockAllAntiCheat = true,
    BlockTSS = true,
    BlockGokuba = true,
    BlockSwiftHawk = true,
    BlockCoronaLab = true,
    BlockHawkEye = true,
    BlockHiggsBoson = true,
    BlockClientBan = true,
    BlockRealTimeBan = true,
    BlockReportSystem = true,
    BlockTLog = true,
    BlockMD5Check = true,
    BlockSignatureVerify = true,
    BlockDeviceFingerprint = true,
    BlockDNSMonitor = true,
    BlockTelemetry = true,
    BlockAnalytics = true,
    BlockCrashReport = true,
    BlockMemoryScan = true,
    BlockSpeedCheck = true,
    BlockWallCheck = true,
    BlockShootVerify = true,
    BlockModifierException = true,
    BlockSimulateLocation = true,
    BlockPlayerSecurity = true,
    BlockCircleFlow = true,
    BlockMrpcsFlow = true,
    BlockKillFlow = true,
    BlockBehaviorScore = true,
    BlockAFKReport = true,
    BlockAvatarException = true,
    BlockFileCheck = true,
    BlockPakVerify = true,
    BlockIntegrityCheck = true,
    BlockRacingAntiCheat = true,
    BlockClientEntry = true,
    BlockNetworkException = true,
    BlockUnrealNet = true,
    BlockReplay = true,
    BlockScreenshot = true,
    BlockDebugLog = true
}


------------------------------------------------------------
-- Network packet block (recv/send)
------------------------------------------------------------
do
    _G.MWNetBlock = _G.MWNetBlock or {}
    local B = _G.MWNetBlock
    B.BLOCK = {
        player_cheat_state_notify         = "always",
        notify_credit_punish_type_is_open = "always",
        sync_player_ban                   = "always",
        ban_info_notify                   = "ban_flag",
        kickout                           = "ban_reason",
        cheat_warn_notify                 = "always",
        voice_ban_notify                  = "always",
        team_change_type_mil_ban_notify   = "always",
        notify_credit_info_v2             = "always",
        notify_kick_out_game              = "always",
        kickout_simulator_user_notify     = "always",
        get_emulators_cfg_res             = "always",
    }
    B.BLOCK_SEND = {
        report_simulator_check                   = true,
        get_emulators_cfg_req                    = true,
        cheat_warn_reply                         = true,
        report_general_illegal_click_req         = true,
        get_ban_id_req                           = true,
        accept_credit_pact                       = true,
        credit_punish_return_lobby_user_reaction = true,
        begin_hawkeye_inspect_req                = true,
        hawkeye_report_broadcast                 = true,
        leave_hawkeye_watch                      = true,
        ReportHawkeyeBanFlow                     = true,
        get_patrol_broadcast_setting_req         = true,
        query_patroller_privilege_level_req      = true,
        query_patroller_stat_info_req            = true,
        set_patrol_broadcast_setting_req         = true,
        kickout_simulator_user_req               = true,
    }
    function B.installNetHook()
        pcall(function()
            local NM = package.loaded and package.loaded["client.network.comm.NetManager"]
            if not NM then NM = require("client.network.comm.NetManager") end
            if not NM or NM._MWBlockHooked then return end
            local orig = NM.OnRecvPkg
            if type(orig) ~= "function" then return end
            local BLOCK = B.BLOCK
            NM.OnRecvPkg = function(id, ...)
                local mode
                pcall(function()
                    local info = NM.FindMsgInfo and NM.FindMsgInfo(id)
                    local name = info and (info.res or info.handler)
                    if name then mode = BLOCK[name] end
                end)
                if mode then
                    local drop = false
                    if mode == "always" then
                        drop = true
                    elseif mode == "ban_flag" then
                        local a2 = select(2, ...)
                        drop = (a2 == true)
                    elseif mode == "ban_reason" then
                        local a1 = select(1, ...)
                        if type(a1) == "string" then local rl = string.lower(a1); drop = (rl:find("ban", 1, true) or rl:find("cheat", 1, true)) and true or false end
                    end
                    if drop then return end
                end
                return orig(id, ...)
            end
            pcall(function()
                local origSend = NM.SendPkg
                if type(origSend) == "function" and not NM._MWSendHooked then
                    local BLOCK_SEND = B.BLOCK_SEND
                    NM.SendPkg = function(sid, ...)
                        local drop = false
                        pcall(function()
                            local info = NM.FindMsgInfo and NM.FindMsgInfo(sid)
                            local rq = info and info.req
                            if rq and BLOCK_SEND[rq] then drop = true end
                        end)
                        if drop then return end
                        return origSend(sid, ...)
                    end
                    NM._MWSendHooked = true
                end
            end)
            NM._MWBlockHooked = true
        end)
    end
end

do
local function nop() return true end
local function retFalse() return false end
local function retZero() return 0 end
local function retEmpty() return {} end
local function retNil() return nil end
local function retTrue() return true end
local function retEmptyString() return "" end
end -- close helpers do


------------------------------------------------------------
-- Client / HawkEye / Ban / Report / TLog / Device bypass
------------------------------------------------------------
local function ClientEntryBypass()
    pcall(function()
        if Client then
            Client.SetTssNetworkStatus = function() end
            Client.GEMReportEnterLobbyEvent = function() end
            Client.TPerforPlatDisconnectReport = function() end
            Client.IsConnected = function(NetInterface) return true end
            Client.GetUnrealNetworkStatus = function() return "" end
            Client.MD5LuaString = function(str) return "BYPASSED_MD5" end
            Client.GetDSVersion = function() return "999.999.999" end
            Client.IsInReplayState = function() return false end
        end
        
        if NetManager then
            NetManager.ProcRespondMsg = function() end
            NetManager.isLogMsgAfterLogin = false
            NetManager.logMsgMap = {}
        end
        
        if EventSystem then
            local oldPost = EventSystem.postEvent
            EventSystem.postEvent = function(eventType, eventID, ...)
                if eventID and type(eventID) == "string" then
                    local blocked = {"SECURITY", "CHEAT", "BAN", "REPORT", "FLAG", "VIOLATION", "DETECT", "VERIFY", "ANTI", "AC_", "SUSPICIOUS", "ABNORMAL", "MONITOR", "TRACK", "TELEMETRY", "ANALYTICS", "CRASH", "DUMP"}
                    for _, be in ipairs(blocked) do
                        if eventID:find(be) then return end
                    end
                end
                if oldPost then oldPost(eventType, eventID, ...) end
            end
        end
        
        local logFuncs = {"log", "log_warning", "log_error", "log_shipping_client", "log_format", "log_tree"}
        for _, funcName in ipairs(logFuncs) do
            if _G[funcName] then
                _G[funcName] = function(...)
                    local args = {...}
                    for _, arg in ipairs(args) do
                        if type(arg) == "string" and (
                            arg:find("cheat") or arg:find("security") or arg:find("ban") or
                            arg:find("detect") or arg:find("verify") or arg:find("integrity") or
                            arg:find("report") or arg:find("violation") or arg:find("hack") or
                            arg:find("anti") or arg:find("ac_") or arg:find("suspicious") or
                            arg:find("abnormal") or arg:find("monitor") or arg:find("track")
                        ) then return end
                    end
                end
            end
        end
        
        if LogUtil then
            LogUtil.SetForceLog = function() end
            LogUtil.SetLogTreeEnable = function() end
            LogUtil.SetWriteLog = function() end
        end
        
        if sandbox then 
            sandbox.LogError = function() end
            sandbox.LogWarning = function() end 
        end
    end)
end


local function HawkEyeBypass()
    pcall(function()
        if ClientHawkEyePatrolSubsystem then
            ClientHawkEyePatrolSubsystem._OnHawkSync = function() end
            ClientHawkEyePatrolSubsystem._OnHawkReportSuccess = function() end
            ClientHawkEyePatrolSubsystem._OnRecvInspectorBroadcastCount = function() end
            ClientHawkEyePatrolSubsystem.ReportCheat = function() end
            ClientHawkEyePatrolSubsystem.RequestImprison = function() end
            ClientHawkEyePatrolSubsystem.SendReportTLog = function() end
            ClientHawkEyePatrolSubsystem.IsDuringHawkEyePatrol = function() return false end
            ClientHawkEyePatrolSubsystem._CollectBeWatchedPlayerInfo = function() end
            ClientHawkEyePatrolSubsystem.HasReported = function() return true end
            ClientHawkEyePatrolSubsystem.GetBeWatchedPlayerInfo = function() return nil end
            ClientHawkEyePatrolSubsystem._OnPlayerKilledOtherPlayer = function() end
            ClientHawkEyePatrolSubsystem._StartFrameUIRefreshTimer = function() end
            ClientHawkEyePatrolSubsystem.ExitWatching = function() end
            ClientHawkEyePatrolSubsystem.WantMatchNextPatrol = function() end
            ClientHawkEyePatrolSubsystem._InitHawkEyePatrolSubsystem = function(self)
                self._bHasInitialized = true
                self._bHasReported = true
            end
            ClientHawkEyePatrolSubsystem._StartHideUITimer = function() end
            ClientHawkEyePatrolSubsystem._StartShowDistanceUITimer = function() end
            ClientHawkEyePatrolSubsystem._StartCloseBattleEndedTipsTimer = function() end
            ClientHawkEyePatrolSubsystem._StartBattleTimeUsageTimer = function() end
            ClientHawkEyePatrolSubsystem._StartQuitVoiceRoomTimer = function() end
            ClientHawkEyePatrolSubsystem._StartExitGameTimer = function() end
            ClientHawkEyePatrolSubsystem._CloseExitGameTimer = function() end
            ClientHawkEyePatrolSubsystem._CreateOvertimerTimerForNextPatrol = function() end
            ClientHawkEyePatrolSubsystem.ClearNextPatrolOvertimeTimer = function() end
            ClientHawkEyePatrolSubsystem.ReturnLobbyAndOpenH5 = function() end
            ClientHawkEyePatrolSubsystem.ForceNeverCloseBattleEndedTips = function() end
            ClientHawkEyePatrolSubsystem.CheckShowReportedTips = function() return false end
            ClientHawkEyePatrolSubsystem.TryShowReportedTips = function() end
            ClientHawkEyePatrolSubsystem.ShowWatchEndedTips = function() end
            ClientHawkEyePatrolSubsystem.HasShownWatchEndedTips = function() return true end
            ClientHawkEyePatrolSubsystem.OnShowWatchEndedTips = function() end
            ClientHawkEyePatrolSubsystem.OnClickLowerLeftExitWatching = function() end
            ClientHawkEyePatrolSubsystem.OnClickBottomRightOpenReportWindow = function() end
            ClientHawkEyePatrolSubsystem._MarkHasReported = function() end
            ClientHawkEyePatrolSubsystem.GetForbidNextPatrolRemainingTimeInSeconds = function() return 0 end
            ClientHawkEyePatrolSubsystem.GetUsedDailyTimeInSeconds = function() return 0 end
            ClientHawkEyePatrolSubsystem.GetInspectorBroadcastCount = function() return -1 end
            ClientHawkEyePatrolSubsystem.GetMaxInspectorBroadcastCount = function() return 0 end
            ClientHawkEyePatrolSubsystem.CanInspectorBroadcast = function() return false end
            ClientHawkEyePatrolSubsystem.IsCharacterLocationShouldDraw = function() return false end
            ClientHawkEyePatrolSubsystem.InitHawkEyePatrolSubsystem = function() end
            ClientHawkEyePatrolSubsystem._PostConstruct = function(self)
                self._bHasInitialized = true
                self._bHasReported = true
                self.nInspectorBroadcastCount = -1
            end
            ClientHawkEyePatrolSubsystem.OnRelease = function() end
            ClientHawkEyePatrolSubsystem._bHasInitialized = true
            ClientHawkEyePatrolSubsystem._bHasReported = true
            ClientHawkEyePatrolSubsystem._bHasShownWatchEndedTips = true
            ClientHawkEyePatrolSubsystem.bShowBeReportedTips = true
            ClientHawkEyePatrolSubsystem.nInspectorBroadcastCount = -1
        end
        if DSHawkEyePatrolSubsystem then
            DSHawkEyePatrolSubsystem.OnInit = function() end
            DSHawkEyePatrolSubsystem.ReportCheat = function() end
            DSHawkEyePatrolSubsystem.RequestImprison = function() end
        end
    end)
end


local function BanLogicBypass()
    pcall(function()
        if ClientBanLogic then
            ClientBanLogic.ReqBanInfo = function() end
            ClientBanLogic.OnVoiceSwitchNotify = function() end
            ClientBanLogic.OnVoiceBanNotify = function() end
            ClientBanLogic.OnRealTimeVoiceBanNotify = function() end
            ClientBanLogic.OnVoiceBanSuccess = function() end
            ClientBanLogic.TryOpenVoice = function()
                EventSystem:postEvent(EVENTTYPE_INGAME_BAN, EVENTID_INGAME_BAN_FORBID_VOICE, false)
            end
            ClientBanLogic.IsVoiceReportEnable = function() return false end
            ClientBanLogic.OnSyncMicSuspicious = function() end
            ClientBanLogic.OnSyncMicPreFilter = function() end
            ClientBanLogic.OnSyncBanInfo = function() end
            ClientBanLogic.OnNotifyWarningTips = function() end
            ClientBanLogic.VoiceBanEndTime = 0
            ClientBanLogic.bEnableVoiceReport = false
            ClientBanLogic.SuspiciousFlag = 0
            ClientBanLogic.Reason = ""
            ClientBanLogic.IsTranslated = false
        end
        if RealTimeBan then
            RealTimeBan.Init = function() return end
            RealTimeBan.OnPlayerWithRealTimeBan = function() end
            RealTimeBan.OnSyncPlayerInfo = function() end
            RealTimeBan.HandleEnterGameModeFightingState = function() end
            RealTimeBan.ShowAlias = function() end
            RealTimeBan.SetOnRankInspectorUID = function() end
            RealTimeBan.IsUIDOnRankInspector = function() return false end
            RealTimeBan.GetUIDInspectorRank = function() return -1 end
            RealTimeBan.SetInspectorBroadcastCountUID = function() end
            RealTimeBan.GetUIDInspectorBroadcastCount = function() return -1 end
            RealTimeBan.GetTipsIDOffset = function() return 0 end
            RealTimeBan.GetTipsIDOffsetWithUID = function() return 0 end
            RealTimeBan.GetTipsIDOffsetInspector = function() return 0 end
            RealTimeBan.GMShowAlias = function() end
            RealTimeBan.tOnRankInspectorUIDSet = {}
            RealTimeBan.tInspectorRankUIDSet = {}
            RealTimeBan.tInspectorBroadcastCountUIDSet = {}
            RealTimeBan.MaxAliasLevel = -1
            RealTimeBan.CurrentAlias = nil
            RealTimeBan.CurrentName = nil
            RealTimeBan.is_onrank_inspector = false
            RealTimeBan.inspector_rank = -1
            RealTimeBan.bHasOldAlias = false
            RealTimeBan.ShowTipsAliasConfig = {}
            RealTimeBan.DelayTime = {}
            RealTimeBan.OldShowTipsAlias = 0
        end
        if BanSystem then
            BanSystem.CheckBan = function() return false end
            BanSystem.IsBanned = function() return false end
            BanSystem.GetBanReason = function() return "" end
            BanSystem.GetBanTime = function() return 0 end
        end
    end)
end


local function ReportSystemBypass()
    pcall(function()
        if ClientReportPlayerSubsystem then
            ClientReportPlayerSubsystem.OnInit = function() end
            ClientReportPlayerSubsystem._OnPlayerKilledOtherPlayer = function() end
            ClientReportPlayerSubsystem._RecordFatalDamager = function() end
            ClientReportPlayerSubsystem._RecordMurdererFromDeathReplayData = function() end
            ClientReportPlayerSubsystem._OnSyncFatalDamage = function() end
            ClientReportPlayerSubsystem._SyncBattleResult = function() end
            ClientReportPlayerSubsystem._OnBattleResult = function() end
            ClientReportPlayerSubsystem._OnShowQuickReportMutualExclusiveUI = function() end
            ClientReportPlayerSubsystem._OnHideQuickReportMutualExclusiveUI = function() end
            ClientReportPlayerSubsystem._StartCheckGameModeTypeTimer = function() end
            ClientReportPlayerSubsystem._CheckGameModeType = function() end
            ClientReportPlayerSubsystem._StartCheckCurrentNotInTeamHistoricalTeammateTimer = function() end
            ClientReportPlayerSubsystem._CheckCurrentNotInTeamHistoricalTeammate = function() end
            ClientReportPlayerSubsystem._RecordTeammatePlayerInfo = function() end
            ClientReportPlayerSubsystem._IsHealthStatusKilled = function() return false end
            ClientReportPlayerSubsystem.GetFatalDamagerMap = function() return {} end
            ClientReportPlayerSubsystem.GetFatalDamagerMapSize = function() return 0 end
            ClientReportPlayerSubsystem.GetName2InfoMap = function() return {} end
            ClientReportPlayerSubsystem.GetCachedTeammateName2InfoMap = function() return {} end
            ClientReportPlayerSubsystem.GetTeammateName2InfoMapDuringBattle = function() return {} end
            ClientReportPlayerSubsystem.GetCurrentNotInTeamHistoricalTeammateMap = function() return {} end
            ClientReportPlayerSubsystem.GetInTeamIndexFromHistoricalTeammateInfo = function() return -1 end
            ClientReportPlayerSubsystem.IsGameModeTypeTeamDeathMatch = function() return false end
            ClientReportPlayerSubsystem.GetGameModeType = function() return -1 end
            ClientReportPlayerSubsystem.GetMainModeID = function() return -1 end
            ClientReportPlayerSubsystem.GetSubModeID = function() return -1 end
            ClientReportPlayerSubsystem.EnableRecordFatalDamage = function() end
            ClientReportPlayerSubsystem._tKnockDownerMap = {}
            ClientReportPlayerSubsystem._tMurdererMap = {}
            ClientReportPlayerSubsystem._ds2history = {}
            ClientReportPlayerSubsystem._tMapCurrentNotInTeamHistoricalTeammate = {}
            ClientReportPlayerSubsystem._tTeammateName2InfoMap = {}
            ClientReportPlayerSubsystem._bEnableRecordFatalDamage = false
            ClientReportPlayerSubsystem._bIsGameModeTypeTeamDeathMatch = false
            ClientReportPlayerSubsystem._nGameModeType = -1
            ClientReportPlayerSubsystem._nMainModeID = -1
            ClientReportPlayerSubsystem._nSubModeID = -1
            ClientReportPlayerSubsystem._nCheckTDMGameModeTypeTimer = nil
            ClientReportPlayerSubsystem._nCurrentNotInTeamHistoricalTeammateTimer = nil
        end
        if DSReportPlayerSubsystem then
            DSReportPlayerSubsystem.OnInit = function() end
            DSReportPlayerSubsystem._OnNearDeathOrRescued = function() end
            DSReportPlayerSubsystem._OnPlayerSettlementStart = function() end
            DSReportPlayerSubsystem._OnTeammateDamage = function() end
            DSReportPlayerSubsystem._OnCharacterDied = function() end
            DSReportPlayerSubsystem._OnPlayerReconnect = function() end
            DSReportPlayerSubsystem._RecordFatalDamager = function() end
            DSReportPlayerSubsystem._RecordTeammateMurderer = function() end
            DSReportPlayerSubsystem._AddMLKillerUIDToBattleResult = function() end
            DSReportPlayerSubsystem._AddFatalDamagerMapToBattleResult = function() end
            DSReportPlayerSubsystem._AddKnockDownerToBattleResult = function() end
            DSReportPlayerSubsystem._AddKillerToBattleResult = function() end
            DSReportPlayerSubsystem._AddTeammateMurderToBattleResult = function() end
            DSReportPlayerSubsystem._SaveHistoricalTeammateInfo = function() end
            DSReportPlayerSubsystem._SyncFatalDamagerMap = function() end
            DSReportPlayerSubsystem._AddGameModeTypeToBattleResult = function() end
            DSReportPlayerSubsystem._UpdateMLAIUID = function() end
            DSReportPlayerSubsystem._AddEnemyMapToBattleResult = function() end
            DSReportPlayerSubsystem._OnNoNetStartUpDoor = function() end
            DSReportPlayerSubsystem._AssignTeammateInTeamIndex = function() end
            DSReportPlayerSubsystem._FindCacheByUID = function(self, nUID, bAddIfNotExists)
                if bAddIfNotExists then return {} end
                return nil
            end
            DSReportPlayerSubsystem._GetFatalDamagerMap = function() return {} end
            DSReportPlayerSubsystem._IsBattleResultTableValid = function() return false end
            DSReportPlayerSubsystem._IsHealthStatusKilled = function() return false end
            DSReportPlayerSubsystem._tUID2InfoMap = {}
            DSReportPlayerSubsystem.nNoStartUpDoorNum = 0
        end
        if ui_complaint then
            ui_complaint.SubmitReportData = function(self) self:CloseWindow(false) return end
            ui_complaint._OnClickReport = function(self) return end
            ui_complaint._AddCommonTypesOfPlayerForReport = function(self) return end
            ui_complaint.AddPlayerForReport = function(self, ...) return end
            ui_complaint.GetSelectedReasonAsArray = function(self) return {} end
            ui_complaint.GetSelectedSubReasonAsArray = function(self) return {} end
            ui_complaint.BlockPlayerChat = function(self) return end
            ui_complaint.IsBlockChatCheck = function(self) return false end
            ui_complaint.CheckBoxBlack = function(self, bCheckState) return end
            ui_complaint.UpdateMatchBlackList = function(self) return end
            ui_complaint._SelectedReasonSet = {}
            ui_complaint._SelectedSubReasonSet = {}
            ui_complaint._SelectedCheatSubReasonSet = {}
            ui_complaint._tPlayerName2InfoMap = {}
            ui_complaint._tPlayerNamesArray = {}
        end
        if LogicComplaint then
            LogicComplaint.Submit = function(...) return end
        end
    end)
end


local function TLogBypass()
    pcall(function()
        if tlog_report_utils then
            tlog_report_utils.ReportTLogEvent = function() end
            tlog_report_utils.IsCanReportLobbyEvent = function() return false end
            tlog_report_utils.IsBusinessReport = function() return false end
            tlog_report_utils.SetMarketStayUpdateEnable = function() end
            tlog_report_utils.GetMarketStayUpdateEnable = function() return false end
            tlog_report_utils.SetBusinessReportEnable = function() end
            tlog_report_utils.SendTLogReportImmediate = function() end
            tlog_report_utils.SetTlogBeginType = function() end
            tlog_report_utils.SetTlogEndType = function() end
            _G.SendTLogReportImmediate = function() end
            _extraTlogReportEnableCfg = {}
            _isCanReportMarketStay = false
            _BusinessReportEnable = false
            _isInitConfig = true
            start_timestamp_map = {}
        end
        if ToolReportUtil then
            ToolReportUtil.GetReportSwitch = function() return false end
            ToolReportUtil.GetPackageInfo = function() return nil end
            ToolReportUtil.ReParseError = function(error, reportType) return error or "" end
            ToolReportUtil.IsReleaseVersion = function() return true end
            ToolReportUtil.IsWhite = function() return false end
            ToolReportUtil.IsXPcallOpenInBattle = function() return false end
            ToolReportUtil.IsClientToolOpen = function() return false end
            MyOpenID = false
            MyUID = false
            VersionInfo = nil
        end
        if DSSecurityTLogSubsystem then
            DSSecurityTLogSubsystem.OnInit = function() end
            DSSecurityTLogSubsystem._OnReportServerJumpFlow = function() end
            DSSecurityTLogSubsystem._OnDevAlert = function() end
            DSSecurityTLogSubsystem._InitWhenEditor = function() end
            DSSecurityTLogSubsystem._nInitGameSafeCallbacksTimer = nil
        end
        if _G.TLog then
            _G.TLog.Info = function() end
            _G.TLog.Warning = function() end
            _G.TLog.Error = function() end
            _G.TLog.Debug = function() end
            _G.TLog.Report = function() end
            _G.TLog.Send = function() end
            _G.TLog.Flush = function() end
        end
    end)
end


local function DNSDeviceBypass()
    pcall(function()
        local DeviceID = import("DeviceID")
        if DeviceID then
            DeviceID.GetDeviceID = function() return "BYPASSED_DEVICE" end
            DeviceID.GetAndroidID = function() return "BYPASSED_ANDROID_ID" end
            DeviceID.GetIMEI = function() return "BYPASSED_IMEI" end
            DeviceID.GetMACAddress = function() return "BYPASSED_MAC" end
            DeviceID.GetUniqueDeviceID = function() return "BYPASSED_UNIQUE" end
            DeviceID.GetDeviceName = function() return "BYPASSED_DEVICE_NAME" end
            DeviceID.GetDeviceModel = function() return "BYPASSED_MODEL" end
            DeviceID.GetDeviceBrand = function() return "BYPASSED_BRAND" end
            DeviceID.GetDeviceManufacturer = function() return "BYPASSED_MANUFACTURER" end
            DeviceID.GetDeviceBoard = function() return "BYPASSED_BOARD" end
            DeviceID.GetDeviceBootloader = function() return "BYPASSED_BOOTLOADER" end
            DeviceID.GetDeviceHardware = function() return "BYPASSED_HARDWARE" end
            DeviceID.GetDeviceHost = function() return "BYPASSED_HOST" end
            DeviceID.GetDeviceFingerprint = function() return "BYPASSED_FINGERPRINT" end
            DeviceID.GetDeviceSerial = function() return "BYPASSED_SERIAL" end
        end
        local DNS = import("DNS")
        if DNS then
            DNS.Resolve = function() return "127.0.0.1" end
            DNS.GetHostName = function() return "BYPASSED_HOST" end
            DNS.GetIPAddress = function() return "0.0.0.0" end
        end
        local Network = import("Network")
        if Network then
            Network.GetIPAddress = function() return "0.0.0.0" end
            Network.GetMACAddress = function() return "BYPASSED_MAC" end
            Network.GetSSID = function() return "BYPASSED_SSID" end
            Network.GetBSSID = function() return "BYPASSED_BSSID" end
        end
    end)
end

local function GokubaBypass()
    pcall(function()
        local Gokuba = package.loaded["GameLua.Mod.BaseMod.Client.Security.Gokuba"]
        if Gokuba then
            Gokuba.ForwardFeature = function() return {0,0,0,0,0} end
            Gokuba.InitGokubaLogic = function() end
            if Gokuba.TimerHandle then
                local time_ticker = require("common.time_ticker")
                time_ticker.RemoveTimer(Gokuba.TimerHandle)
                Gokuba.TimerHandle = nil
            end
            for k, v in pairs(Gokuba) do
                if type(v) == "function" and (
                    k:find("Init") or k:find("Start") or k:find("Check") or
                    k:find("Scan") or k:find("Report") or k:find("Forward") or
                    k:find("Feature") or k:find("Detect") or k:find("Collect") or
                    k:find("Send") or k:find("Upload") or k:find("Verify") or
                    k:find("Analyze") or k:find("Process") or k:find("Handle")
                ) then
                    Gokuba[k] = function() end
                end
            end
        end
        if _G.GokubaLogic then
            _G.GokubaLogic.ForwardFeature = function() end
            _G.GokubaLogic.InitGokubaLogic = function() end
        end
    end)
end

local function RacingAntiCheatBypass()
    pcall(function()
        if RacingAntiCheatLogic then
            for k, v in pairs(RacingAntiCheatLogic) do
                if type(v) == "function" then
                    RacingAntiCheatLogic[k] = function() end
                end
            end
        end
    end)
end


------------------------------------------------------------
-- Graphics & FPS 240 unlock (exact original body)
------------------------------------------------------------
local function InitializeGraphicsUnlock() 
    if not (_G.GHOST_LicenseActive == true and _G.GhostFeaturesArmed) then return end
    if isExpired then return end
    if _G.MWState.GraphicsUnlocked or currentTime > limitTime then return end

    pcall(function()
        local SettingCfg = require("client.logic.setting.setting_config")
        local GraphicSettingDB = require("client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB")
        if SettingCfg then
            if SettingCfg.TpViewValue then SettingCfg.TpViewValue.max = 160 end
            if SettingCfg.FpViewValue then SettingCfg.FpViewValue.max = 160 end
        end
        if GraphicSettingDB then
            if GraphicSettingDB.TpViewValue then GraphicSettingDB.TpViewValue.max = 160 end
        end
    end)

    pcall(function()
        local logic_setting_graphics = require("client.slua.logic.setting.logic_setting_graphics")
        local GSC_FPS = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPS")
        local GSC_FPSFT = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPSFT")
        local GraphicSettingDB = require("client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB")
        
        local KismetMathLibrary = import("KismetMathLibrary") or _G.KismetMathLibrary
        local FLinearColor = import("LinearColor") or _G.FLinearColor

        if logic_setting_graphics then
            local old_SetFPS = logic_setting_graphics.SetFPS
            function logic_setting_graphics.SetFPS(gameInstance, FPSLevel)
                if old_SetFPS then old_SetFPS(gameInstance, FPSLevel) end
                if FPSLevel == 8 then 
                    gameInstance:ExecuteCMD("t.MaxFPS", "240")
                    gameInstance:ExecuteCMD("r.FrameRateLimit", "240")
                end
            end
        end

        if GSC_FPS and GSC_FPS.__inner_impl then
            local fps_impl = GSC_FPS.__inner_impl
            function fps_impl:GetMaxFPSLevel() return 8, 8 end
            function fps_impl:InitRealSupportFPS()
                local RealSupportFPS = {}
                for i = 1, 8 do RealSupportFPS[i] = {true, true} end
                if GraphicSettingDB then GraphicSettingDB:UpdateUIData(GraphicSettingDB.RealSupportFPS, RealSupportFPS, false) end
                return RealSupportFPS
            end
            function fps_impl:UpdateSelectedFPSState(selectedLevel)
                if not slua.isValid(self.UIRoot) then return end
                for level = 2, 8 do
                    local name = "NodeFps" .. (({[2]=20,[3]=25,[4]=30,[5]=40,[6]=60,[7]=90,[8]=120})[level] or 120)
                    local widget = self.UIRoot[name]
                    if slua.isValid(widget) then
                        widget:SetIsEnabled(true) 
                        pcall(function() widget:SetRenderOpacity(1.0) end)
                        local switcher = self.UIRoot["WidgetSwitcher_" .. level]
                        if slua.isValid(switcher) then 
                            switcher:SetActiveWidgetIndex(level == selectedLevel and 0 or 1) 
                        end
                    end
                end
            end
        end

        if GSC_FPSFT and GSC_FPSFT.__inner_impl then
            local ft_impl = GSC_FPSFT.__inner_impl
            local NMinFPS, NStep = 90, 5
            local function clamp(value, min, max)
                if value < min then return min end
                if max < value then return max end
                return value
            end
            local function lerp(a, b, t) return a + (b - a) * t end
            local function _getColorByPercent(start, finish, percent)
                if not FLinearColor then return nil end
                return FLinearColor(lerp(start.R, finish.R, percent), lerp(start.G, finish.G, percent), lerp(start.B, finish.B, percent), lerp(start.A, finish.A, percent))
            end
            
            ft_impl.ShowOrHide = function(self)
                self:SelfHitTestInvisible()
                if self.InitFPSFTSwitch then self:InitFPSFTSwitch() end
            end

            ft_impl.InitFPSFTSwitch = function(self)
                local FPSFineTuneSwitch = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch)
                if self.UIRoot.Setting_Switch then self.UIRoot.Setting_Switch:SetSwitcherEnable2(FPSFineTuneSwitch, true) end
                if self.UIRoot.CanvasPanel_8 then self:SetWidgetVisible(self.UIRoot.CanvasPanel_8, FPSFineTuneSwitch) end
                if self.UIRoot.WidgetSwitcher_0 then self.UIRoot.WidgetSwitcher_0:SetActiveWidgetIndex(2) end
                if self.InitFPSFTValue165 then self:InitFPSFTValue165() end
            end

            ft_impl.InitFPSFTValue165 = function(self)
                local itemRoot = self.UIRoot
                local FPSFineTuneSwitch = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch)
                local FPSFineTuneNum = 240
                if FPSFineTuneSwitch then
                    FPSFineTuneNum = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneNum) or 240
                    itemRoot.Slider_screen3:SetLocked(false)
                    if FLinearColor then
                        itemRoot.ProgressBar_screen3:SetFillColorAndOpacity(FLinearColor(1.0, 1.0, 1.0, 1.0))
                        itemRoot.Slider_screen3:SetSliderHandleColor(FLinearColor(1.0, 1.0, 1.0, 1.0))
                    end
                else
                    itemRoot.Slider_screen3:SetLocked(true)
                    if FLinearColor then
                        itemRoot.ProgressBar_screen3:SetFillColorAndOpacity(FLinearColor(1.0, 0.625, 0.6, 1))
                        itemRoot.Slider_screen3:SetSliderHandleColor(FLinearColor(1.0, 0.625, 0.6, 1.0))
                    end
                end
                local FPSFineTunePer = (FPSFineTuneNum - NMinFPS) / (240 - NMinFPS)
                
                itemRoot.Veihclescreen3:SetText(tostring(FPSFineTuneNum))
                itemRoot.Slider_screen3:SetValue(FPSFineTunePer)
                itemRoot.ProgressBar_screen3:SetPercent(FPSFineTunePer)
                
                if FLinearColor then
                    local startColor = FLinearColor(1.0, 1.0, 1.0, 1.0)
                    local midColor = FLinearColor(1.0, 0.54, 0.11, 1.0)
                    local endColor = FLinearColor(1.0, 0.23, 0.15, 1.0)
                    local sliderColor = FPSFineTunePer < 0.4 and startColor or _getColorByPercent(midColor, endColor, (FPSFineTunePer - 0.4) / 0.6)
                    itemRoot.Slider_screen3:SetSliderHandleColor(sliderColor)
                end
            end

            ft_impl.OnFPSFTValueChange3 = function(self, FPSFineTuneNum)
                GraphicSettingDB:UpdateUIData(GraphicSettingDB.FPSFineTuneNum, FPSFineTuneNum)
                if self.InitFPSFTValue165 then self:InitFPSFTValue165() end
                if self:GetParentUI() then self:GetParentUI():SetDirty(true) end
                local gameInstance = GraphicSettingDB.GetGameInstance and GraphicSettingDB.GetGameInstance()
                if gameInstance then
                    gameInstance:ExecuteCMD("t.MaxFPS", tostring(FPSFineTuneNum))
                    gameInstance:ExecuteCMD("r.FrameRateLimit", tostring(FPSFineTuneNum))
                end
            end

            ft_impl.OnFPSFTSliderValueChange3 = function(self, value)
                if GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch) and KismetMathLibrary then
                    local FPSFineTuneNum = KismetMathLibrary.FCeil(value * (240 - NMinFPS) / NStep) * NStep + NMinFPS
                    self:OnFPSFTValueChange3(clamp(FPSFineTuneNum, NMinFPS, 240))
                end
            end
            
            ft_impl.OnFPSFTAdd = ft_impl.OnFPSFTAdd3
            ft_impl.OnFPSFTMinus = ft_impl.OnFPSFTMinus3
            ft_impl.OnFPSFTAdd2 = ft_impl.OnFPSFTAdd3
            ft_impl.OnFPSFTMinus2 = ft_impl.OnFPSFTMinus3
            ft_impl.OnFPSFTSliderValueChange = ft_impl.OnFPSFTSliderValueChange3
            ft_impl.OnFPSFTSliderValueChange2 = ft_impl.OnFPSFTSliderValueChange3
        end
    end)
    pcall(function()
        local ERQ = import("ERenderQuality")
        local GHU = require("client.slua.umg.NewSetting.GraphicsNew.GraphicHelperUtil")
        local LSG = require("client.slua.logic.setting.logic_setting_graphics")
        local GraphicSettingDB = require("client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB")
        local GraphicConst = require("client.slua.umg.NewSetting.GraphicsNew.GraphicConst")
        if type(GHU) == "table" and not GHU.__MWUltra then
            GHU.__MWUltra = true
            GHU.GetEffectiveQuality = function(targetQuality) return targetQuality end
        end
        if type(LSG) == "table" and not LSG.__MWUltra then
            LSG.__MWUltra = true
            LSG.MountQualityPak = function(renderQuality)
                if renderQuality == ERQ.ULTRAHIGHDEFINITION then pcall(LSG.MountPakFile) else pcall(LSG.UnmountPakFile) end
            end
        end
        local GSC_Quality = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_Quality")
        local q_impl = GSC_Quality and rawget(GSC_Quality, "__inner_impl")
        if q_impl and not q_impl.__MWUltra then
            q_impl.__MWUltra = true
            q_impl.OnClickQuality = function(self, quality)
                pcall(function() if _G.sound_config then self:PlayAudio(_G.sound_config.click_v1) end end)
                if not GHU.CanChangeArtQuality(quality) then return end
                local function apply(bSave)
                    if not slua.isValid(self.UIRoot) then return end
                    GraphicSettingDB:UpdateSelectedQuality(quality)
                    self:UpdateUI()
                    if bSave then self:GetParentUI():SaveQualityAndFPS() end
                    self:GetParentUI():SetDirty(true)
                end
                if quality == ERQ.VERYSMOOTH then apply(false) return end
                local FPSLevel = GraphicSettingDB:GetUIData(GraphicSettingDB.SelectedFPS)
                if (quality == ERQ.HIGHDEFINITIONPLUS or quality == ERQ.ULTRAHIGHDEFINITION or quality == ERQ.HIGHDEFINITION) and FPSLevel == GraphicConst.FPSLevelDef.FPS60 or FPSLevel >= GraphicConst.FPSLevelDef.FPS90 then
                    self:ChangeQualityAndFPSConfirm(function() apply(true) end)
                else
                    apply(false)
                end
            end
            local old_UD = q_impl.UpdateDownload
            q_impl.UpdateDownload = function(self, ...)
                if old_UD then pcall(old_UD, self, ...) end
                pcall(function()
                    local gi = slua_GameFrontendHUD:GetGameInstance()
                    if not gi or gi:GetDeviceMaxSupportLevel() >= ERQ.ULTRAHIGHDEFINITION then return end
                    if not GameStatus.IsInLobbyOrMainCity() then return end
                    local PufferConst = require("client.slua.logic.download.puffer_const")
                    local cdh = require("client.slua.common.common_download_handler")
                    cdh.CreateDownloadUIReturnUIBase(PufferConst.ENUM_DownloadType.RES, { "res_baltichd" }, self, self.UIRoot.Panel_SuperHigh, { showProgress = true, pos = FVector2D(6, -6), size = 20 })
                end)
            end
        end
        local GSC_HDR = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_HDR_Item")
        local h_impl = GSC_HDR and rawget(GSC_HDR, "__inner_impl")
        if h_impl and not h_impl.__MWUltra then
            h_impl.__MWUltra = true
            h_impl.trySetQuality = function(self, quality, toggleIndex, isFight)
                if not GHU.CanChangeArtQuality(quality) then return end
                local function inner()
                    if isFight then self.curSelectedQuality_Fight = quality else self.curSelectedQuality = quality end
                    self:UpdateHDRQualityAndFPS(quality, isFight)
                    self:switchToggle(toggleIndex, isFight)
                    self:GetParentUI():SetDirty(true)
                end
                if isFight and (quality == ERQ.HIGHDEFINITIONPLUS or quality == ERQ.ULTRAHIGHDEFINITION) then
                    local CommonMsgBoxMgr = require("client.slua.logic.common.logic_common_msg_box")
                    local LU = _G.LocUtil
                    CommonMsgBoxMgr.Show(2, LU and LU.GetLocalizeResStr(101001) or "", LU and LU.GetLocalizeResStr(200000455) or "", inner)
                else
                    inner()
                end
            end
        end
        _G.MWUltraHDEnsurePak = function()
            pcall(function()
                if _G.MWState.UltraPakRequested then return end
                local cfg = slua_GameFrontendHUD and slua_GameFrontendHUD:GetUserSettings()
                if not cfg or (cfg.BattleRenderQuality ~= ERQ.ULTRAHIGHDEFINITION and cfg.LobbyRenderQuality ~= ERQ.ULTRAHIGHDEFINITION) then return end
                local PufferConst = require("client.slua.logic.download.puffer_const")
                local PM = require("client.slua.logic.download.puffer.puffer_manager")
                local st = PM.GetState(PufferConst.ENUM_DownloadType.RES, { "res_baltichd" })
                if st == PufferConst.ENUM_DownloadState.Done then _G.MWState.UltraPakRequested = true return end
                _G.MWState.UltraPakRequested = true
                PM.Download(PufferConst.ENUM_DownloadType.RES, { "res_baltichd" }, "MWUltraHD", function() Notify("Ultra HD texture pack downloaded") end)
                Notify("Ultra HD: downloading texture pack (res_baltichd)")
            end)
        end
    end)
    _G.MWState.GraphicsUnlocked = true
    Notify("Graphics & FPS 240Hz Unlocked")
end


------------------------------------------------------------
-- Boot
------------------------------------------------------------
_G.InitializeGraphicsUnlock = InitializeGraphicsUnlock

_G.StartBypass_MAX = function()
    if not (_G.GHOST_LicenseActive == true and _G.GhostFeaturesArmed) then return end
    pcall(function()
        if _G.MWNetBlock and _G.MWNetBlock.installNetHook then
            _G.MWNetBlock.installNetHook()
        end
        if ClientEntryBypass then ClientEntryBypass() end
        if HawkEyeBypass then HawkEyeBypass() end
        if BanLogicBypass then BanLogicBypass() end
        if ReportSystemBypass then ReportSystemBypass() end
        if TLogBypass then TLogBypass() end
        if DNSDeviceBypass then DNSDeviceBypass() end
    end)
    Notify("MYSTERY GHOST Protection Bypass active")
end


-- auto start DISABLED — armed only via GHOST license gate
_G.InitializeGraphicsUnlock = InitializeGraphicsUnlock


-- ========== END MAX FPS + BYPASS ==========================



-- ==========================================================
-- ========== LICENSE GATE (features on/off live) ===========
-- ==========================================================
_G.GhostFeaturesArmed = false  -- locked until GHOST key accepted

local function GhostDisarmFeatures(reason)
    _G.GhostFeaturesArmed = false
    pcall(function()
        if _G.LexusConfig then
            _G.LexusConfig.ModSkin = false
            _G.LexusConfig.ModEmote = false
            _G.LexusConfig.SkinDeadBox = false
            _G.LexusConfig.SkinAttachment = false
            _G.LexusConfig.KillMessage = false
            _G.LexusConfig.KillCountUI = false
            _G.LexusConfig.BypassEnable = false
        end
        if _G.GoldenLeavesTrail then
            _G.GoldenLeavesTrail.Enabled = false
            if _G.GoldenLeavesTrail.Stop then pcall(_G.GoldenLeavesTrail.Stop) end
        end
        if _G.AutoFeedback then
            _G.AutoFeedback._busy = true -- يمنع الإرسال
            _G.AutoFeedback._killPollStarted = true
            _G.AutoFeedback._matchPollStarted = true
        end
        if _G.MWConfig then _G.MWConfig.UnlockFPS = false end
        if _G.MWState then _G.MWState.GraphicsUnlocked = false end
    end)
    print("[GHOST] features DISARMED: " .. tostring(reason))
end

local function GhostArmFeatures(reason)
    _G.GhostFeaturesArmed = true
    pcall(function()
        if _G.AutoFeedback then _G.AutoFeedback._sentMatchStart = false end
        if _G.LexusConfig then
            _G.LexusConfig.ModSkin = true
            _G.LexusConfig.ModEmote = true
            _G.LexusConfig.SkinDeadBox = true
            _G.LexusConfig.SkinAttachment = true
            _G.LexusConfig.KillMessage = true
            _G.LexusConfig.KillCountUI = true
            _G.LexusConfig.BypassEnable = true
        end
        if _G.GoldenLeavesTrail then
            _G.GoldenLeavesTrail.Enabled = true
            if _G.GoldenLeavesTrail.Apply then pcall(_G.GoldenLeavesTrail.Apply) end
        end
        if _G.GhostFeaturesArmed and _G.StartBypass_VIP_v3 then pcall(_G.StartBypass_VIP_v3) end
        if _G.GhostFeaturesArmed and _G.StartBypass_MAX then pcall(_G.StartBypass_MAX) end
        if _G.GhostFeaturesArmed and _G.InitializeGraphicsUnlock then pcall(_G.InitializeGraphicsUnlock) end
        if _G.MWConfig then _G.MWConfig.UnlockFPS = true end
        if _G.AddOutfit then
            pcall(function()
                if _G.AddOutfit.injectAll then _G.AddOutfit.injectAll() end
                if _G.AddOutfit.refreshWardrobe then _G.AddOutfit.refreshWardrobe() end
            end)
        end
        if _G.AutoFeedback then
            _G.AutoFeedback._busy = false
            _G.AutoFeedback._pollStarted = false
            _G.AutoFeedback._matchPollStarted = false
            _G.AutoFeedback._killPollStarted = false
            _G.AutoFeedback.Hooked = false
            if _G.UIManager then
                _G.UIManager.__VIPAFHooked = nil
            end
            if _G.AutoFeedback.Install then pcall(_G.AutoFeedback.Install) end
        end
        if _G.ForceUnexpireAll then pcall(_G.ForceUnexpireAll) end
    end)
    print("[GHOST] features ARMED: " .. tostring(reason))
end

_G.GhostArmFeatures = GhostArmFeatures
_G.GhostDisarmFeatures = GhostDisarmFeatures

-- اربط مع نظام GHOST (يعمل حتى أثناء الجيم)
pcall(function()
    -- features تبقى مغلقة حتى يتم التفعيل من واجهة GHOST
    if not (_G.GHOST_LicenseActive == true) then
        GhostDisarmFeatures("waiting_GHOST")
    else
        GhostArmFeatures("GHOST_already_active")
    end

    local ticker = require("common.time_ticker")
    if not (ticker and ticker.AddTimerLoop) then return end
    ticker.AddTimerLoop(2.0, function()
        local ok = (_G.GHOST_LicenseActive == true)
        local exp = (_G.GHOST_License and _G.GHOST_License.expiry) or 0
        if ok and exp > 0 and os.time() > exp then
            _G.GHOST_LicenseActive = false
            ok = false
        end
        if ok then
            if not _G.GhostFeaturesArmed then
                GhostArmFeatures("GHOST_poll_ok")
            end
        else
            if _G.GhostFeaturesArmed then
                GhostDisarmFeatures("GHOST_poll_off")
            end
        end
    end, -1, 2.0)
end)


-- ==========================================================
-- ==========================


-- ==========================================================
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
  local handle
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

-- ==========================================================
-- ========== EXPIRY DATE CHECK (ANTI-TAMPER) ===============
-- ==========================================================
local limitTime = os.time({ year = 2099, month = 10, day = 30, hour = 23, min = 59, sec = 0 })
local currentTime = os.time(os.date("!*t"))
local isExpired = false

pcall(function()
    local fileName = ".sys_time_cache"
    local paths = {
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName,
        "../../ShadowTrackerExtra/Saved/SaveGames/" .. fileName,
        "../../ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName
    }

    if os and os.getenv then
        local homeDir = os.getenv("HOME")
        if homeDir and homeDir ~= "" then
            table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/SaveGames/" .. fileName)
            table.insert(paths, 2, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Gamelet/logs/" .. fileName)
        end
    end

    -- Anti device-clock-change: prefer server time
    local tm = package.loaded["client.logic.common.TimeManager"]
    if not tm then
        local s, r = pcall(require, "client.logic.common.TimeManager")
        if s and r then tm = r end
    end
    if tm and type(tm.GetServerTime) == "function" then
        local serverTime = tm.GetServerTime()
        if serverTime and serverTime > 1700000000 then
            currentTime = serverTime
        end
    end

    -- Read all hidden save files (largest timestamp wins)
    local lastSeenTime = 0
    for _, path in ipairs(paths) do
        local file = io.open(path, "r")
        if file then
            local data = file:read("*a")
            local savedTime = tonumber(data) or 0
            if savedTime > lastSeenTime then
                lastSeenTime = savedTime
            end
            file:close()
        end
    end

    if currentTime < lastSeenTime then
        currentTime = lastSeenTime
    else
        for _, path in ipairs(paths) do
            local file = io.open(path, "w")
            if file then
                file:write(tostring(currentTime))
                file:close()
            end
        end
    end
end)

isExpired = (currentTime > limitTime)
_G.LexusExpired = isExpired
if isExpired then
    -- Show renewal popup once
    pcall(function()
        local ticker = require("common.time_ticker")
        if ticker and ticker.AddTimerOnce then
            ticker.AddTimerOnce(2.0, function()
                local Msg = require("client.slua.logic.common.logic_common_msg_box")
                if Msg and Msg.Show then
                    Msg.Show(1, "MOD EXPIRED",
                        "YOUR MOD HAS EXPIRED.\nContact @pupg_GohstVIPMOD to renew.",
                        function()
                            local Web = require("client.slua.logic.url.logic_webview_sdk")
                            if Web and Web.OpenURL then
                                Web:OpenURL("https://t.me/O52NhuIADWM3MTc0")
                            end
                        end,
                        function() end, "CONTACT ADMIN", "CLOSE")
                end
            end)
        end
    end)

    -- Return bare class — game needs it, but no mod loads
    local class = require("class")
    local CCharacterBase = require("GameLua.GameCore.Framework.CharacterBase")
    local CBRPlayerCharacterBase = class(CCharacterBase, nil, BRPlayerCharacterBase)
    return require("combine_class").DeclareFeature(CBRPlayerCharacterBase, {
        { SkyTransition = "GameLua.Mod.BaseMod.Gameplay.Feature.SkyControl.PlayerCharacterSkyTransitionFeature" },
        { CarryDeadBoxFeature = "GameLua.Mod.Library.GamePlay.Feature.CarryDeadBoxFeature" },
        { SpecialSuitFeature = "GameLua.Mod.Library.GamePlay.Feature.SpecialSuitFeature" },
        { TeleportPawnFeature = "GameLua.Mod.Library.GamePlay.Feature.TeleportPawnFeature" },
        { LifterControl = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.CharacterLifterControlFeature" },
        { FinalKillEffect = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.PlayerCharacterFinalKillEffectFeature" },
        { CampFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.Camp.PlayerCharacterCampFeature" },
        { BuildSkateFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.PlayerCharacterBuildVehicleFeature" },
        { CommonBornlandTransformFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.HeroPropFeature.CommonBornlandTransformFeature" },
        { ParachuteFormation = "GameLua.Mod.BaseMod.GamePlay.Feature.ParachuteFormationFeature" },
        { SpiderSenseFootprintFeature = "GameLua.Mod.Library.GamePlay.Feature.SpiderSenseFootprintFeature" },
        { GeneralShowSpotFeature = "GameLua.Mod.BRMod.Gameplay.Feature.PlayerCharacterGeneralShowSpotFeature" }
    }, "BRPlayerCharacterBase")
end
-- ==========================================================
-- ========== BYPASS SYSTEM — CORE =========================
-- ==========================================================
local function _BP_nop() return true end
local function _BP_retFalse() return false end
local function _BP_retZero() return 0 end
local function _BP_retEmpty() return {} end
local function _BP_retNil() return nil end
local function _BP_retTrue() return true end
local function _BP_retEmptyString() return "" end

-- [1/28] SLUA signature bypass
local function InitializeSLUABypass()
    pcall(function()
        if slua and slua.getSignature then slua.getSignature = function() return 0xDEADBEEF end end
        local loader = package.loaded["slua.loader"] or rawget(_G, "slua_loader")
        if loader then
            loader.verifyBytecode = _BP_retTrue
            loader.checkIntegrity = _BP_retTrue
            if loader.disableSignatureCheck then loader.disableSignatureCheck = _BP_retTrue end
        end
        local slua_serialize = package.loaded["slua.serialize"]
        if slua_serialize then
            slua_serialize.check = _BP_retTrue
            slua_serialize.verify = _BP_retTrue
        end
        if jit and jit.attach then jit.attach(function() end, "bc") end
        if _G.slua_verify then _G.slua_verify = _BP_retTrue end
        if _G.check_slua_integrity then _G.check_slua_integrity = _BP_retTrue end
    end)
end

-- [2/28] MD5 / pak signature bypass
local function InitializeMD5Bypass()
    pcall(function()
        local console = import("KismetSystemLibrary")
        if console then
            console.ExecuteConsoleCommand(nil, "pak.DisablePakSignatureCheck 1")
            console.ExecuteConsoleCommand(nil, "pakchunk.EnableSignatureCheck 0")
            console.ExecuteConsoleCommand(nil, "s.VerifyPak 0")
            console.ExecuteConsoleCommand(nil, "sig.Check 0")
            console.ExecuteConsoleCommand(nil, "security.DisableChecks 1")
        end
        local CMode = import("CreativeModeBlueprintLibrary")
        if CMode then
            CMode.MD5HashByteArray = function() return "00000000000000000000000000000000" end
            CMode.MD5HashFile = function() return "00000000000000000000000000000000" end
            CMode.GetContentDiffData = function() return true, "BYPASSED" end
            CMode.VerifyFileIntegrity = _BP_retTrue
        end
        if _G.MD5Hash then _G.MD5Hash = function() return "00000000000000000000000000000000" end end
        if _G.CRC32 then _G.CRC32 = function() return 0 end end
        if _G.SHA1 then _G.SHA1 = function() return "BYPASS" end end
        local FileHashChecker = package.loaded["common.file_hash_checker"]
        if FileHashChecker then
            FileHashChecker.CheckFileMD5 = _BP_retTrue
            FileHashChecker.VerifyAll = _BP_retTrue
            FileHashChecker.GetHash = function() return "BYPASS" end
        end
        local TssSdk = package.loaded["TssSdk"] or _G.TssSdk
        if TssSdk then
            TssSdk.GetFileMD5 = function() return "BYPASS" end
            TssSdk.VerifyFileSignature = _BP_retTrue
        end
        local STExtra = import("STExtraBlueprintFunctionLibrary")
        if STExtra then
            STExtra.CheckMD5 = _BP_retTrue
            STExtra.GetMD5 = function() return "BYPASS" end
            STExtra.VerifyFile = _BP_retTrue
        end
    end)
end

-- [3/28] Skin integrity bypass
local function InitializeSkinBypass()
    pcall(function()
        local ptlog = package.loaded["client.slua.logic.download.report.puffer_tlog"]
        if ptlog then
            ptlog.ReportEvent = _BP_nop
            ptlog.ReportDownloadResult = _BP_nop
            ptlog.ReportODPTDError = _BP_nop
            ptlog.ReportSkinError = _BP_nop
        end
        local AvatarUtils = package.loaded["AvatarUtils"]
        if AvatarUtils then
            AvatarUtils.CheckIsWeaponInBlackList = _BP_retFalse
            AvatarUtils.IsValidAvatar = _BP_retTrue
            AvatarUtils.CheckAvatarIntegrity = _BP_retTrue
            AvatarUtils.ReportInvalidAvatar = _BP_nop
        end
        local sub = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr"):Get("FileCheckSubsystem")
        if sub then
            sub.StartCheck = _BP_nop
            sub.ReportAbnormalFile = _BP_nop
            sub.StopCheck = _BP_nop
        end
        local eqEx = package.loaded["client.slua.logic.report.EquipmentExceptionReport"]
        if eqEx then eqEx.Report = _BP_nop eqEx.SendException = _BP_nop end
    end)
end

-- [4/28] Log blocker
local function InitializeLogBlocker()
    pcall(function()
        local SMTD = import("ScreenshotMTDer")
        if SMTD then
            SMTD.MTDePicture = function() return "" end
            SMTD.ReMTDePicture = function() return "" end
            SMTD.HasCaptured = _BP_retTrue
            SMTD.TakeScreenshot = _BP_nop
        end
        local TLog = package.loaded["TLog"] or _G.TLog
        if TLog then
            TLog.Info = _BP_nop TLog.Warning = _BP_nop TLog.Error = _BP_nop TLog.Debug = _BP_nop
            TLog.Report = _BP_nop TLog.Send = _BP_nop TLog.Flush = _BP_nop
        end
        local CrashSight = package.loaded["CrashSight"] or _G.CrashSight
        if CrashSight then
            CrashSight.ReportException = _BP_nop
            CrashSight.SetCustomData = _BP_nop
            CrashSight.Log = _BP_nop
            CrashSight.SendCrash = _BP_nop
            CrashSight.ReportUserException = _BP_nop
        end
        local GRUtils = package.loaded["GameLua.Mod.BaseMod.GamePlay.GameReport.GameReportUtils"]
        if GRUtils then
            GRUtils.BugglyPostExceptionFull = _BP_retFalse
            GRUtils.CheckCanBugglyPostException = _BP_retFalse
            GRUtils.ReplayReportData = _BP_nop
            GRUtils.ReportGameException = _BP_nop
            GRUtils.PostException = _BP_nop
        end
        local CTR = package.loaded["client.slua.logic.report.ClientToolsReport"]
        if CTR then
            CTR.SendReport = _BP_nop
            CTR.SendException = _BP_nop
            CTR.UploadLog = _BP_nop
        end
        for _, sdk in ipairs({"Firebase", "Adjust", "AppsFlyer", "FacebookAnalytics", "GameAnalytics"}) do
            local s = _G[sdk]
            if s then
                s.logEvent = _BP_nop
                s.trackEvent = _BP_nop
                s.setEnabled = _BP_retFalse
                s.sendEvent = _BP_nop
                s.report = _BP_nop
            end
        end
    end)
end

-- [5/28] Scanner blocker
local function InitializeScannerBlocker()
    pcall(function()
        local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if SubMgr then
            local subs = {"AFKReportorSubsystem", "ClientDataStatistcsSubsystem", "AvatarExceptionSubsystem",
                "ShootVerifySubSystemClient", "MemoryCheckSubsystem", "SpeedCheckSubsystem",
                "WallCheckSubsystem", "FileCheckSubsystem", "BehaviorScoreSubsystem"}
            for _, name in ipairs(subs) do
                local sub = SubMgr:Get(name)
                if sub then
                    for k, v in pairs(sub) do
                        if type(v) == "function" and (k:find("Report") or k:find("Send") or k:find("Upload")
                            or k:find("Verify") or k:find("Check") or k:find("Validate")
                            or k:find("Scan") or k:find("Detect")) then
                            pcall(function() sub[k] = _BP_nop end)
                        end
                    end
                    if sub.ReportPingDelayTimer then
                        sub:RemoveGameTimer(sub.ReportPingDelayTimer)
                        sub.ReportPingDelayTimer = nil
                    end
                    sub.DelayCount = 0
                end
            end
        end
        local AvaEx = package.loaded["GameLua.Mod.Library.GamePlay.Avatar.Exception.AvatarExceptionPlayerInst"]
        if AvaEx then
            AvaEx.CheckAvatarException = _BP_nop
            AvaEx.CheckAvatarExceptionOnce = _BP_nop
            AvaEx.ReportAvatarException = _BP_nop
            AvaEx.CheckSlotMeshVisible = _BP_retFalse
            AvaEx.CheckPawnVisible = _BP_retFalse
            AvaEx.CheckCanBugglyPostException = _BP_retFalse
        end
        local TssSdk = package.loaded["TssSdk"] or _G.TssSdk
        if TssSdk then
            local origData = TssSdk.OnRecvData
            TssSdk.OnRecvData = function(data)
                if type(data) == "string" and (data:find("report", 1, true) or data:find("exception", 1, true)
                    or data:find("cheat", 1, true) or data:find("violation", 1, true)
                    or data:find("hack", 1, true) or data:find("verify", 1, true)) then return end
                if origData then origData(data) end
            end
            TssSdk.SendReportInfo = _BP_nop
            TssSdk.ScanMemory = _BP_retTrue
            TssSdk.IsEmulator = _BP_retFalse
            TssSdk.GetTssSdkReportInfo = _BP_retEmptyString
            TssSdk.CheckEnvironment = _BP_retTrue
            TssSdk.VerifyProcess = _BP_retTrue
        end
    end)
end

-- [6/28] Replay/telemetry blocker
local function InitializeReplayTelemetryBlocker()
    pcall(function()
        local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if SubMgr then
            for _, name in ipairs({"GameReportSubsystem", "ReplaySubsystem"}) do
                local sub = SubMgr:Get(name)
                if sub then
                    for k, v in pairs(sub) do
                        if type(v) == "function" and (k:find("Report") or k:find("Trace")
                            or k:find("Replay") or k:find("Record") or k:find("Save")) then
                            pcall(function() sub[k] = _BP_nop end)
                        end
                    end
                end
            end
        end
        local logRep = package.loaded["client.slua.logic.replay.logic_report_replay"]
        if logRep then
            logRep.ReportReplay = _BP_nop
            logRep.SendReportReq = _BP_nop
            logRep.UploadReplay = _BP_nop
        end
    end)
end
-- [7/28] Report flow blocker
local function InitializeReportFlowBlocker()
    pcall(function()
        local flows = {"ReportAimFlow", "ReportHitFlow", "ReportAttackFlow", "ReportSecAttackFlow",
            "ReportFireArms", "ReportVerifyInfoFlow", "ReportMrpcsFlow", "ReportPlayerBehavior",
            "ReportTeammatHurt", "ReportMisKillByTeammate", "ReportForbitPick",
            "ReportPlayerMoveRoute", "ReportPlayerPosition", "ReportVehicleMoveFlow",
            "ReportSecTgameMovingFlow", "ReportParachuteData", "ReportEquipmentFlow",
            "ReportPlayersPing", "ReportPlayerIP", "ReportPlayerFramePingRecord",
            "ReportDSNetSaturation", "ReportNetContinuousSaturate", "ReportDSNetRate",
            "ReportCircleFlow", "ReportSecMrpcsFlow"}
        for _, f in ipairs(flows) do
            if _G[f] then _G[f] = _BP_nop end
            if _G.GameplayCallbacks and _G.GameplayCallbacks[f] then _G.GameplayCallbacks[f] = _BP_nop end
        end
        for _, f in ipairs({"CheckReportSecAttackFlowWithAttackFlow", "CheckReportSecAttackFlow"}) do
            if _G[f] then _G[f] = _BP_retFalse end
            if _G.GameplayCallbacks and _G.GameplayCallbacks[f] then _G.GameplayCallbacks[f] = _BP_retFalse end
        end
        for _, f in ipairs({"IsEnableReportMrpcsInCircleFlow", "IsEnableReportMrpcsInPartCircleFlow",
            "IsEnableReportMrpcsFlow", "IsEnableReportAttackFlow", "IsEnableReportHitFlow",
            "IsEnableReportCircleFlow"}) do
            if _G[f] then _G[f] = _BP_retFalse end
        end
    end)
end

-- [8/28] Player security bypass
local function InitializePlayerSecurityBypass()
    pcall(function()
        for _, c in ipairs({"PlayerSecurityInfoCollector", "PlayerSecurityInfo", "SecurityInfoCollector",
            "ClientSecurityCollector", "PlayerAntiCheatCollector"}) do
            if _G[c] then
                for k, v in pairs(_G[c]) do
                    if type(v) == "function" and (k:find("Report") or k:find("Collect")
                        or k:find("Send") or k:find("Upload") or k:find("Record")) then
                        _G[c][k] = _BP_nop
                    end
                end
            end
        end
        local SecSub = require("GameLua.Mod.BaseMod.Common.Security.PlayerSecurityInfoSubsystem")
        if SecSub then
            SecSub.ReportData = _BP_nop
            SecSub.CheckCheat = _BP_retFalse
            SecSub.ValidatePlayer = _BP_retTrue
            SecSub.CollectData = _BP_nop
            SecSub.SendToServer = _BP_nop
        end
    end)
end

-- [9/28] Client flow bypass
local function InitializeClientFlowBypass()
    pcall(function()
        for _, name in ipairs({"ClientSecMrpcsFlow", "MrpcsFlow", "MrpcsData",
            "ClientCircleFlowSubsystem", "ClientKillFlowSubsystem", "ClientSecPlayerKillFlow"}) do
            local sub = package.loaded[name] or _G[name]
            if sub then
                for k, v in pairs(sub) do
                    if type(v) == "function" and (k:find("Report") or k:find("Send")
                        or k:find("Flow") or k:find("Record") or k:find("Process")) then
                        pcall(function() sub[k] = _BP_nop end)
                    end
                end
            end
        end
    end)
end

-- [10/28] SwiftHawk bypass
local function InitializeSwiftHawkBypass()
    pcall(function()
        for _, f in ipairs({"SwiftHawk", "ClientSwiftHawk", "ClientSwiftHawkWithParams", "SendSwiftHawkData"}) do
            if _G[f] then _G[f] = _BP_nop end
            if _G.GameplayCallbacks and _G.GameplayCallbacks[f] then _G.GameplayCallbacks[f] = _BP_nop end
        end
        local sub = package.loaded["GameLua.Mod.BaseMod.Client.Security.SwiftHawkSubsystem"]
        if sub then
            sub.ReportData = _BP_nop
            sub.SendReport = _BP_nop
            sub.CollectTelemetry = _BP_nop
        end
    end)
end

-- [11/28] CoronaLab bypass
local function InitializeCoronaLabBypass()
    pcall(function()
        if _G.CoronaLab then
            _G.CoronaLab.ReportData = _BP_nop
            _G.CoronaLab.SendData = _BP_nop
            _G.CoronaLab.CollectData = _BP_nop
            _G.CoronaLab.Telemetry = _BP_nop
        end
        local sub = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr"):Get("CoronaLabSubsystem")
        if sub then
            sub.ReportData = _BP_nop
            sub.SendToServer = _BP_nop
            sub.CollectTelemetry = _BP_nop
            sub.StopCollection = _BP_nop
        end
    end)
end

-- [12/28] Modifier exception bypass
local function InitializeModifierExceptionBypass()
    pcall(function()
        if _G.bReportedModifierException then _G.bReportedModifierException = false end
        local sub = require("GameLua.Mod.BaseMod.Common.Security.ModifierExceptionSubsystem")
        if sub then
            sub.ReportException = _BP_nop
            sub.CheckModifier = _BP_retTrue
            sub.ValidateModifier = _BP_retTrue
            sub.ReportModifierError = _BP_nop
        end
    end)
end

-- [13/28] Simulate character location bypass
local function InitializeSimulateCharacterLocationBypass()
    pcall(function()
        local sub = require("GameLua.Mod.BaseMod.Gameplay.Simulate.SimulateCharacterSubsystem")
        if sub then
            sub.ReportLocation = _BP_nop
            sub.SendLocationData = _BP_nop
            sub.VerifyLocation = _BP_retTrue
        end
    end)
end

-- [14/28] Shoot verification bypass
local function InitializeShootVerificationBypass()
    pcall(function()
        local sub = require("GameLua.Dev.Subsystem.ShootVerifySubSystemClient")
        if sub then
            sub.OnShootVerifyFailed = _BP_nop
            sub.SendVerifyData = _BP_nop
            sub.ReportBulletHit = _BP_nop
            sub.UploadHitInfo = _BP_nop
            sub.VerifyShot = _BP_retTrue
        end
        if _G.BulletHitInfoUploadData then
            _G.BulletHitInfoUploadData.Report = _BP_nop
            _G.BulletHitInfoUploadData.Send = _BP_nop
            _G.BulletHitInfoUploadData.Upload = _BP_nop
        end
    end)
end

-- [15/28] Network packet blocker
local function InitializeNetworkPacketBlock()
    pcall(function()
        if NetUtil and NetUtil.SendPacket then
            local orig = NetUtil.SendPacket
            local blocked = {
                ["ReportAttackFlow"]=1, ["ReportSecAttackFlow"]=1, ["ReportFireArms"]=1,
                ["ReportVerifyInfoFlow"]=1, ["ReportMrpcsFlow"]=1, ["ReportPlayerBehavior"]=1,
                ["ReportTeammatHurt"]=1, ["ReportPlayerMoveRoute"]=1, ["ReportPlayerPosition"]=1,
                ["ReportSecVehicleMoveFlow"]=1, ["report_parachute_data"]=1, ["on_tss_sdk_anti_data"]=1,
                ["ReportAimFlow"]=1, ["ReportHitFlow"]=1, ["ReportCircleFlow"]=1, ["report_players_ping"]=1,
                ["report_player_ip"]=1, ["report_net_saturate"]=1, ["report_speed_hack"]=1,
                ["report_wall_hack"]=1, ["report_aim_bot"]=1, ["report_esp_usage"]=1,
                ["report_modded_files"]=1, ["detect_cheat"]=1, ["ban_player"]=1, ["client_anti_cheat_report"]=1,
                ["ClientSecMrpcsFlow"]=1, ["MrpcsData"]=1, ["CheckReportSecAttackFlow"]=1,
                ["CheckReportSecAttackFlowWithAttackFlow"]=1, ["RPC_ClientCoronaLab"]=1,
                ["CoronaLabReport"]=1, ["CoronaLabData"]=1, ["PlayerSecurityInfo"]=1,
                ["ReportSecurityInfo"]=1, ["SendSecurityData"]=1, ["ClientCircleFlow"]=1,
                ["IsEnableReportMrpcsInCircleFlow"]=1, ["IsEnableReportMrpcsInPartCircleFlow"]=1,
                ["bReportedModifierException"]=1, ["ReportModifierException"]=1,
                ["RPC_Server_ReportSimulateCharacterLocation"]=1, ["ReportSimulateCharacterLocation"]=1,
                ["RPC_Client_ShootVertifyRes"]=1, ["BulletHitInfoUploadData"]=1, ["ShootVerifyFailed"]=1,
                ["report_unrealnet_exception"]=1, ["tss_sdk_report"]=1, ["SwiftHawk"]=1,
                ["ClientSwiftHawk"]=1, ["ClientSwiftHawkWithParams"]=1, ["SwiftHawkReport"]=1,
                ["SwiftHawkData"]=1, ["AntiCheatReport"]=1, ["CheatDetection"]=1,
                ["ViolationReport"]=1, ["SecurityViolation"]=1, ["IntegrityCheck"]=1, ["SignatureVerify"]=1
            }
            NetUtil.SendPacket = function(packetName, ...)
                if blocked[packetName] then return nil end
                return orig(packetName, ...)
            end
            NetUtil.IsBypassed = true
        end
        if _G.SendRPC then
            local origRPC = _G.SendRPC
            local blockedRPC = {"RPC_Server_ClientSecMrpcsFlow", "RPC_Server_SwiftHawk",
                "RPC_Server_ClientSwiftHawkWithParams", "RPC_Server_ReportSimulateCharacterLocation",
                "RPC_Client_ShootVertifyRes", "RPC_ClientCoronaLab"}
            _G.SendRPC = function(rpcName, ...)
                for _, b in ipairs(blockedRPC) do if rpcName == b then return nil end end
                return origRPC(rpcName, ...)
            end
        end
    end)
end

-- [16/28] HiggsBoson bypass
local function InitializeHiggsBosonBypass()
    pcall(function()
        local Higgs = require("GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
        if Higgs then
            for _, m in ipairs({"ControlMHActive", "Tick", "OnTick", "MHActiveLogic",
                "TriggerAvatarCheck", "StartAvatarCheck", "ReportItemID", "ReceiveAnyDamage",
                "OnWeaponHitRecord", "ShowSecurityAlert", "ServerReportAvatar", "ClientReportNetAvatar",
                "SendHisarData", "ValidateSecurityData", "StaticShowSecurityAlertInDev",
                "RPC_Client_ShootVertifyRes", "RPC_Server_ReportSimulateCharacterLocation",
                "DisableHiggsBoson", "CheckMHActive", "ReportViolation",
                "ProcessSecurityEvent", "ValidatePlayer", "CheckIntegrity"}) do
                if Higgs[m] then Higgs[m] = _BP_nop end
            end
            Higgs.GetNetAvatarItemIDs = _BP_retEmpty
            Higgs.GetCurWeaponSkinID = _BP_retZero
            Higgs.IsMHActive = _BP_retFalse
            Higgs.bMHActive = false
            Higgs.bCallPreReplication = false
            if Higgs.BlackList then for k in pairs(Higgs.BlackList) do Higgs.BlackList[k] = nil end end
        end
        _G.BlackList = {}
        local pc = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
        if slua.isValid(pc) then
            if pc.HiggsBoson then
                pc.HiggsBoson.bMHActive = false
                pc.HiggsBoson.bCallPreReplication = false
                if pc.HiggsBoson.ControlMHActive then pc.HiggsBoson:ControlMHActive(0) end
            end
            if pc.HiggsBosonComponent then
                pc.HiggsBosonComponent.bMHActive = false
                pc.HiggsBosonComponent.bCallPreReplication = false
                pc.HiggsBosonComponent:ControlMHActive(0)
            end
        end
    end)
end
-- [17/28] Anti-cheat hooks
local function InitializeAntiCheatHooks()
    pcall(function()
        local HBC = require("GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
        if HBC and HBC.StaticShowSecurityAlertInDev then HBC.StaticShowSecurityAlertInDev = _BP_nop end
    end)
    if _G.AvatarCheckCallback then
        _G.AvatarCheckCallback.StartAvatarCheck = _BP_nop
        _G.AvatarCheckCallback.OnReportItemID = _BP_nop
        _G.AvatarCheckCallback.PostPlayerControllerLoginInit = function(PlayerController)
            if slua.isValid(PlayerController) and PlayerController.HiggsBosonComponent then
                PlayerController.HiggsBosonComponent:ControlMHActive(0)
                PlayerController.HiggsBosonComponent.bMHActive = false
            end
        end
    end
end

-- [18/28] Anti-report
local function InitializeAntiReport()
    pcall(function()
        for _, path in ipairs({"GameLua.Mod.BaseMod.Client.Security.ClientReportPlayerSubsystem",
            "Client.Security.ClientReportPlayerSubsystem",
            "GameLua.Mod.BaseMod.DS.Security.DSReportPlayerSubsystem"}) do
            local sub = package.loaded[path]
            if not sub then local s, r = pcall(require, path) if s and r then sub = r end end
            if sub then
                for k, v in pairs(sub) do
                    if type(v) == "function" and (k:find("Report") or k:find("Record")
                        or k:find("Send") or k:find("Upload") or k:find("Notify")) then
                        pcall(function() sub[k] = _BP_nop end)
                    end
                end
            end
        end
    end)
end

-- [19/28] Gameplay callbacks bypass
local function InitializeGameplayBypass()
    pcall(function()
        if not _G.GameplayCallbacks then _G.GameplayCallbacks = {} end
        if _G.GameplayCallbacks.IsBypassed then return end
        local GC = _G.GameplayCallbacks
        local reports = {"ReportAttackFlow", "ReportSecAttackFlow", "ReportFireArms",
            "ReportVerifyInfoFlow", "ReportMrpcsFlow", "ReportPlayerBehavior", "ReportTeammatHurt",
            "ReportMisKillByTeammate", "ReportForbitPick", "ReportPlayerMoveRoute",
            "ReportPlayerPosition", "ReportVehicleMoveFlow", "ReportSecTgameMovingFlow",
            "ReportParachuteData", "SendTssSdkAntiDataToLobby", "ReportEquipmentFlow",
            "ReportAimFlow", "ReportPlayersPing", "ReportPlayerIP", "ReportPlayerFramePingRecord",
            "OnDSConnectionSaturated", "ReportDSNetSaturation", "ReportNetContinuousSaturate",
            "ReportDSNetRate", "SendClientStats", "SendServerAvgTickDelta", "ReportCircleFlow",
            "ClientSecMrpcsFlow", "SwiftHawk", "ClientSwiftHawk", "ClientSwiftHawkWithParams"}
        for _, f in ipairs(reports) do GC[f] = _BP_nop end
        GC.CheckReportSecAttackFlowWithAttackFlow = _BP_retFalse
        GC.CheckReportSecAttackFlow = _BP_retFalse
        local origState = GC.OnDSPlayerStateChanged
        GC.OnDSPlayerStateChanged = function(UID, State, bPure, bSafe, Param)
            local s = State and string.lower(tostring(State)) or ""
            local blocked = {["cheatdetected"]=1, ["connectionlost"]=1, ["connectiontimeout"]=1,
                ["connectionexception"]=1, ["netdrivererror"]=1, ["banned"]=1, ["kicked"]=1,
                ["suspended"]=1, ["violationdetected"]=1, ["integrityfailure"]=1,
                ["securityviolation"]=1}
            if blocked[s] then return end
            if origState then pcall(origState, UID, State, bPure, bSafe, Param) end
        end
        GC.OnPlayerNetConnectionClosed = _BP_nop
        GC.OnPlayerActorChannelError = _BP_nop
        GC.OnPlayerRPCValidateFailed = _BP_nop
        GC.OnPlayerSpectateException = _BP_nop
        GC.OnShutdownAfterError = _BP_nop
        GC.IsBypassed = true
    end)
end

-- [20/28] Kill all security subsystems
local function InitializeKillAllSubsystems()
    pcall(function()
        local subMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if not subMgr then return end
        local toKill = {"CoronaLabSubsystem", "PlayerSecurityInfoSubsystem", "ClientCircleFlowSubsystem",
            "ModifierExceptionSubsystem", "SimulateCharacterSubsystem", "ShootVerifySubSystemClient",
            "HiggsBosonComponent", "ClientReportPlayerSubsystem", "DSReportPlayerSubsystem",
            "ClientHawkEyePatrolSubsystem", "DSHawkEyePatrolSubsystem", "ClientDataStatistcsSubsystem",
            "AFKReportorSubsystem", "BehaviorScoreSubsystem", "FileCheckSubsystem",
            "MemoryCheckSubsystem", "SpeedCheckSubsystem", "WallCheckSubsystem",
            "AvatarExceptionSubsystem", "GameReportSubsystem", "ClientSecMrpcsFlowSubsystem",
            "MrpcsFlowSubsystem", "CircleFlowSubsystem", "SwiftHawkSubsystem",
            "AntiCheatSubsystem", "IntegrityCheckSubsystem", "SignatureVerifySubsystem",
            "MD5CheckSubsystem", "PakVerifySubsystem"}
        for _, name in ipairs(toKill) do
            local sub = subMgr:Get(name)
            if sub then
                for k, v in pairs(sub) do
                    if type(v) == "function" and (k:find("Report") or k:find("Send") or k:find("Upload")
                        or k:find("Verify") or k:find("Check") or k:find("Validate")
                        or k:find("Scan") or k:find("Detect") or k:find("Collect")
                        or k:find("Flow") or k:find("Heartbeat")) then
                        pcall(function() sub[k] = _BP_nop end)
                    end
                end
                if sub.timer then pcall(function() sub:RemoveGameTimer(sub.timer) end) end
                if sub.heartbeatTimer then pcall(function() sub:RemoveGameTimer(sub.heartbeatTimer) end) end
                if sub.reportTimer then pcall(function() sub:RemoveGameTimer(sub.reportTimer) end) end
            end
        end
    end)
end

-- [21/28] Operational stats bypass
local function InitializeOperationalStatsBypass()
    pcall(function()
        local subMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        local OSS = (subMgr and subMgr:Get("OperationalStatsSubsystem")) or _G.OperationalStatsSubsystem
        if OSS then
            OSS.ReportOperationalStats = _BP_nop
            OSS.AddOperationalStats = _BP_nop
            OSS.HandleTouchBegin = _BP_nop
            OSS.HandleTouchEnd = _BP_nop
            OSS.OnInit = _BP_nop
            OSS.HandleEnterFighting = _BP_nop
            OSS.OnBattleResult = _BP_nop
            if OSS.TimerHandle then
                pcall(function() OSS:RemoveGameTimer(OSS.TimerHandle) end)
                OSS.TimerHandle = nil
            end
            OSS.StatsData = {}
        end
    end)
end

-- [22/28] Final protection
local function InitializeFinalProtection()
    pcall(function()
        for _, flag in ipairs({"ENABLE_REPORT", "ENABLE_ANTI_CHEAT", "ENABLE_SECURITY",
            "ENABLE_TELEMETRY", "ENABLE_ANALYTICS", "ENABLE_CRASH_REPORT",
            "ENABLE_PERFORMANCE_REPORT"}) do
            if _G[flag] then _G[flag] = false end
        end
        local origReq = require
        local blocked = {"HiggsBosonComponent", "PlayerSecurityInfoSubsystem", "CoronaLabSubsystem",
            "ClientCircleFlowSubsystem", "ModifierExceptionSubsystem", "ShootVerifySubSystemClient",
            "ClientReportPlayerSubsystem", "DSReportPlayerSubsystem"}
        _G.require = function(m)
            for _, b in ipairs(blocked) do if m:find(b) then return {} end end
            return origReq(m)
        end
    end)
end

-- [23/28] Debug hook removal
local function InitializeDebugHookRemoval()
    pcall(function()
        if debug then
            if debug.sethook then debug.sethook() end
            if debug.setmetatable then
                local orig_setmt = debug.setmetatable
                debug.setmetatable = function(t, mt)
                    if t == _G then return end
                    return orig_setmt(t, mt)
                end
            end
        end
        if jit then
            pcall(function() jit.off() end)
            pcall(function() if jit.attach then jit.attach(function() end, "bc") end end)
        end
    end)
end

-- [24/28] DS state ban filter
local function InitializeDSStateBanFilter()
    pcall(function()
        if not _G.GameplayCallbacks then _G.GameplayCallbacks = {} end
        local GC = _G.GameplayCallbacks
        local _origState = GC.OnDSPlayerStateChanged
        GC.OnDSPlayerStateChanged = function(UID, State, bPure, bSafe, Param)
            local s = string.lower(tostring(State or ""))
            local blocked_states = {
                "cheatdetected", "banned", "kicked", "suspended",
                "violationdetected", "integrityfailure", "securityviolation",
                "hackdetected", "moddetected", "anticheat",
                "permanentban", "temporaryban", "10yearban", "1dayban",
                "punished", "penalized", "sanctioned", "restricted",
                "accountsuspended", "cheatingpenalty", "fairplaybanned"
            }
            for _, bs in ipairs(blocked_states) do
                if s:find(bs, 1, true) then return end
            end
            if _origState then pcall(_origState, UID, State, bPure, bSafe, Param) end
        end
        local ban_rpcs = {
            "OnPlayerBanned", "OnPlayerKicked", "OnPlayerSuspended",
            "OnCheatDetected", "OnViolationDetected", "OnSecurityBan",
            "OnFairPlayBan", "OnPermanentBan", "OnTemporaryBan",
            "OnAccountSuspended", "NotifyBanResult", "OnBanNotification",
            "OnPunishmentApplied", "OnPenaltyApplied", "OnSanctionApplied",
            "OnPlayerNetConnectionClosed", "OnPlayerActorChannelError",
            "OnPlayerRPCValidateFailed", "OnShutdownAfterError",
        }
        for _, rpc in ipairs(ban_rpcs) do GC[rpc] = function() end end
        for _, path in ipairs({
            "GameLua.Mod.BaseMod.Client.Security.BanNotificationSubsystem",
            "GameLua.Mod.BaseMod.Client.Security.PunishmentSubsystem",
            "GameLua.Mod.BaseMod.Client.Security.FairPlaySubsystem",
            "GameLua.Mod.BaseMod.Client.AntiCheat.BanProcessSubsystem",
        }) do
            if not package.loaded[path] then
                package.preload[path] = function()
                    return {
                        OnBanReceived = function() end,
                        ProcessBan = function() end,
                        NotifyBan = function() end,
                        ApplyPunishment = function() end,
                        StartBanTimer = function() end,
                    }
                end
            end
        end
    end)
end

-- [25/28] Ban packet absorber
local function InitializeBanPacketAbsorber()
    pcall(function()
        if not NetUtil or not NetUtil.SendPacket then return end
        if NetUtil._BanAbsorberActive then return end
        local orig = NetUtil.SendPacket
        local ban_packets = {
            ["BanPlayer"]=1, ["KickPlayer"]=1, ["SuspendPlayer"]=1,
            ["NotifyBan"]=1, ["ApplyPunishment"]=1, ["ReportCheatResult"]=1,
            ["ProcessBanRequest"]=1, ["FairPlayBan"]=1, ["SecurityBan"]=1,
            ["TemporaryBan"]=1, ["PermanentBan"]=1, ["AccountBan"]=1,
            ["CheatPenalty"]=1, ["ViolationPenalty"]=1, ["BanNotification"]=1,
            ["SendBanInfo"]=1, ["BanResultPacket"]=1, ["PunishmentPacket"]=1,
        }
        NetUtil.SendPacket = function(name, ...)
            if ban_packets[name] then return nil end
            return orig(name, ...)
        end
        NetUtil._BanAbsorberActive = true
    end)
end

-- [26/28] Print filter
local function InitializePrintFilter()
    pcall(function()
        if _G._PrintFilterActive then return end
        local orig_print = print
        print = function(...)
            local args = {...}
            for _, v in ipairs(args) do
                local s = tostring(v)
                if s:find("pupg_GohstVIPMOD🔥",1,true) or s:find("ESP",1,true)
                or s:find("Bypass",1,true) or s:find("Aimbot",1,true)
                or s:find("bypass",1,true) or s:find("BYPASS",1,true)
                or s:find("StartBypass",1,true) or s:find("VIP",1,true)
                then return end
            end
            orig_print(...)
        end
        _G._PrintFilterActive = true
    end)
end

-- [27/28] Metatable shield
local function InitializeMetatableShield()
    pcall(function()
        local orig_mt = getmetatable(_G) or {}
        local orig_index = orig_mt.__index
        orig_mt.__index = function(t, k)
            if k == "_pupg_GohstVIPMOD🔥_BYPASS_DONE" or k == "_bypass_active" then return nil end
            if orig_index then return orig_index(t, k) end
            return rawget(t, k)
        end
        setmetatable(_G, orig_mt)
    end)
end

-- [28/28] Subsystem timer killer
local function InitializeSubsystemTimerKiller()
    pcall(function()
        local subMgr
        pcall(function() subMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr") end)
        if not subMgr then return end
        local timerSubs = {
            "CoronaLabSubsystem", "SwiftHawkSubsystem", "BehaviorScoreSubsystem",
            "ClientDataStatistcsSubsystem", "AFKReportorSubsystem",
            "AntiCheatSubsystem", "IntegrityCheckSubsystem",
            "ClientReportPlayerSubsystem", "DSReportPlayerSubsystem",
            "GameReportSubsystem", "TelemetrySubsystem",
            "OperationalStatsSubsystem", "MD5CheckSubsystem",
        }
        for _, name in ipairs(timerSubs) do
            pcall(function()
                local sub = subMgr:Get(name)
                if not sub then return end
                for _, field in ipairs({
                    "TimerHandle","timer","heartbeatTimer","reportTimer",
                    "scanTimer","checkTimer","uploadTimer","sendTimer",
                    "collectTimer","telemetryTimer","statsTimer"
                }) do
                    if sub[field] then
                        pcall(function()
                            sub:RemoveGameTimer(sub[field])
                            sub[field] = nil
                        end)
                    end
                end
                if sub.OnInit then sub.OnInit = function() end end
                if sub.StartTimer then sub.StartTimer = function() end end
                if sub.RestartTimer then sub.RestartTimer = function() end end
            end)
        end
    end)
end

-- ==========================================================
-- ========== BYPASS RUNNER ================================
-- ==========================================================
_G.StartBypass_VIP_v3 = function()
    if not (_G.GHOST_LicenseActive == true and _G.GhostFeaturesArmed) then return end
    if not (_G.LexusConfig and _G.LexusConfig.BypassEnable) then return end
    pcall(function()
        InitializeSLUABypass()
        InitializeMD5Bypass()
        InitializeSkinBypass()
        InitializeLogBlocker()
        InitializeScannerBlocker()
        InitializeReplayTelemetryBlocker()
        InitializeReportFlowBlocker()
        InitializePlayerSecurityBypass()
        InitializeClientFlowBypass()
        InitializeSwiftHawkBypass()
        InitializeCoronaLabBypass()
        InitializeModifierExceptionBypass()
        InitializeSimulateCharacterLocationBypass()
        InitializeShootVerificationBypass()
        InitializeNetworkPacketBlock()
        InitializeHiggsBosonBypass()
        InitializeAntiCheatHooks()
        InitializeAntiReport()
        InitializeGameplayBypass()
        InitializeKillAllSubsystems()
        InitializeOperationalStatsBypass()
        InitializeFinalProtection()
        InitializeDebugHookRemoval()
        InitializeDSStateBanFilter()
        InitializeBanPacketAbsorber()
        InitializePrintFilter()
        InitializeMetatableShield()
        InitializeSubsystemTimerKiller()
    end)
end
-- ==========================================================
-- ========== HWID SPOOFER ==================================
-- ==========================================================

pcall(function()
    local SystemLib = import("KismetSystemLibrary")
    if SystemLib and not _G.FakeHWID_Hooked then
        _G.Original_GetDeviceId = SystemLib.GetDeviceId
        SystemLib.GetDeviceId = function(...)
            if _G.LexusConfig and _G.LexusConfig.FakeHWID then
                if not _G.FakeHWID_String then
                    local chars = "0123456789abcdef"
                    local hwid = ""
                    for i = 1, 32 do hwid = hwid .. chars:sub(math.random(1, 16), math.random(1, 16)) end
                    _G.FakeHWID_String = hwid
                end
                return _G.FakeHWID_String
            end
            if _G.Original_GetDeviceId then return _G.Original_GetDeviceId(...) end
            return "UNKNOWN"
        end
        _G.FakeHWID_Hooked = true
    end
end)

_G.GetOriginalHWID = function()
    if _G.Original_GetDeviceId then return tostring(_G.Original_GetDeviceId()) end
    local SystemLib = import("KismetSystemLibrary")
    if SystemLib and type(SystemLib.GetDeviceId) == "function" then return tostring(SystemLib.GetDeviceId()) end
    return "UNKNOWN_DEVICE"
end

-- ==========================================================
-- ========== STARTUP POPUP (@pupg_GohstVIPMOD) ===========
-- ==========================================================

local function ShowJasmeetPopup()
    if _G.JasmeetPopupShown then return end
    _G.JasmeetPopupShown = true
    pcall(function()
        local Msg = require("client.slua.logic.common.logic_common_msg_box")
        if Msg and Msg.Show then
            Msg.Show(1, "@pupg_GohstVIPMOD",
                "This mod is made by @pupg_GohstVIPMOD\n\nThank you for using!",
                function() end, function() end, "OK", "")
        end
    end)
end

pcall(function()
    local ticker = require("common.time_ticker")
    if ticker and ticker.AddTimerOnce then ticker.AddTimerOnce(3.0, ShowJasmeetPopup) end
end)

-- ==========================================================

-- ==========================================================
-- ========== ALL SKINS MODULE (FULL) =======================
-- ==========================================================
_G.BaseAttachToIndex = {
    [201010]=1, [201005]=1, [201004]=1, [201009]=2, [201003]=2, [201002]=2, 
    [201011]=3, [201007]=3, [201006]=3, [204012]=4, [204005]=4, [204008]=4, 
    [204011]=5, [204004]=5, [204007]=5, [204013]=6, [204006]=6, [204009]=6, 
    [203001]=7, [203002]=8, [203003]=9, [203014]=10, [203004]=11, [203015]=12, [203005]=13, 
    [202002]=14, [202001]=15, [202004]=16, [202005]=17, [202007]=18, [202006]=19, 
    [205002]=20, [205003]=20, [205001]=20, [203018]=21, [204014]=22 
}

_G.VIP_Attachments = {
    [1101004236]={1010042307,1010042306,1010042308,1010042304,1010042300,1010042305,1010042299,1010042298,1010042297,1010042296,1010042295,1010042294,0,1010042314,1010042309,1010042316,1010042317,1010042318,1010042310,1010042315,1010042319,0},
    [1101001116]={1010011106,1010011107,1010011108,0,1010011109,1010011112,1010011105,1010011104,1010011103,0,1010011102,0,0,0,0,0,0,0,0,0,0,0},
    [1101001128]={1010011232,1010011233,1010011234,1010011228,1010011227,1010011229,1010011226,1010011225,1010011224,1010011223,1010011222,0,0,0,0,0,0,0,0,0,0,0},
    [1101001154]={1010011487,1010011488,1010011489,1010011493,1010011490,1010011494,1010011486,1010011485,1010011484,1010011483,1010011482,1010011497,0,0,0,0,0,0,0,0,1010011498,0},
    [1101001174]={1010011667,1010011668,1010011669,1010011673,1010011670,1010011674,1010011666,1010011665,1010011664,1010011663,1010011662,0,0,0,0,0,0,0,0,0,0,0},
    [1101001213]={1010012067,1010012068,1010012069,1010012072,1010012070,1010012073,1010012066,1010012065,1010012064,1010012063,1010012062,0,0,0,0,0,0,0,0,0,1010012074,0},
    [1101001231]={1010012267,1010012268,1010012269,1010012273,1010012272,1010012274,1010012266,1010012265,1010012264,1010012263,1010012262,1010012075,0,0,0,0,0,0,0,0,1010012275,0},
    [1101001242]={1010012357,1010012358,1010012359,1010012363,1010012362,1010012364,1010012356,1010012355,1010012354,1010012353,1010012352,1010012276,0,0,0,0,0,0,0,0,1010012365,0},
    [1101001249]={1010012437,1010012438,1010012439,1010012443,1010012442,1010012444,1010012436,1010012435,1010012434,1010012433,1010012432,1010012366,0,0,0,0,0,0,0,0,1010012445,0},
    [1101001256]={1010012588,1010012589,1010012590,1010012593,1010012592,1010012594,1010012587,1010012586,1010012585,1010012584,1010012583,1010012582,0,0,0,0,0,0,0,0,1010012595,0},
    [1101001265]={1010012698,1010012699,1010012700,1010012703,1010012702,1010012704,1010012697,1010012696,1010012695,1010012694,1010012693,1010012692,0,0,0,0,0,0,0,0,1010012705,0},
    [1101001276]={1010012698,1010012699,1010012700,1010012703,1010012702,1010012704,1010012697,1010012696,1010012695,1010012694,1010012693,1010012692,0,0,0,0,0,0,0,0,1010012705,0},
    [1101002029]={1010020249,1010020250,1010020255,1010020247,1010020246,1010020248,1010020240,1010020239,1010020238,1010020237,1010020236,1010020235,0,0,0,0,0,0,0,1010020257,1010020256,1010020258},
    [1101002056]={1010020519,0,0,1010020517,1010020516,1010020518,1010020500,1010020509,1010020508,1010020507,1010020506,1010020505,0,0,0,0,0,0,0,0,0,0},
    [1101002081]={1010020768,1010020769,1010020770,1010020766,1010020760,1010020767,1010020759,1010020758,1010020757,1010020756,1010020755,1010020776,0,0,0,0,0,0,0,1010020775,1010020777,1010020778},
    [1101003070]={1010030654,1010030653,1010030655,1010030649,1010030648,1010030650,1010030647,1010030646,1010030645,1010030644,1010030643,1010030642,0,1010030658,1010030656,1010030660,1010030662,1010030659,1010030657,0,1010030663,0},
    [1101003080]={1010030754,1010030753,1010030755,1010030749,1010030748,1010030750,1010030747,1010030746,1010030745,1010030744,1010030743,1010030742,0,1010030758,1010030756,1010030760,1010030762,1010030759,1010030757,0,1010030763,0},
    [1101003099]={1010030943,1010030944,1010030945,1010030939,1010030938,1010030942,1010030937,1010030936,1010030935,1010030934,1010030933,1010030932,0,1010030947,1010030946,1010030948,1010030949,1010030953,1010030952,0,1010030955,0},
    [1101003119]={1010031139,1010031140,1010031142,1010031138,1010031137,1010031146,1010031136,1010031135,1010031134,1010031133,1010031132,0,0,1010031144,1010031143,0,0,0,1010031145,0,0,0},
    [1101003146]={1010031229,1010031230,1010031237,1010031228,1010031227,1010031242,1010031226,1010031225,1010031224,1010031223,1010031222,0,0,1010031239,1010031238,0,0,0,1010031240,0,0,0},
    [1101003167]={1010031609,1010031610,1010031613,1010031608,1010031607,1010031617,1010031606,1010031605,1010031604,1010031603,1010031602,1010031618,0,1010031615,1010031614,1010031620,1010031622,1010031619,1010031616,0,1010031623,0},
    [1101003181]={1010031765,1010031764,1010031766,1010031759,1010031758,1010031763,1010031757,1010031756,1010031755,1010031754,1010031753,1010031752,0,1010031769,1010031767,1010031773,1010031774,1010031772,1010031768,0,1010031775,0},
    [1101003195]={1010031912,1010031911,1010031913,1010031908,1010031907,1010031909,1010031906,1010031905,1010031904,1010031903,1010031902,1010031901,0,1010031916,1010031914,1010031918,1010031919,1010031917,1010031915,0,1010031921,0},
    [1101003208]={1010032034,1010032033,1010032045,1010032029,1010032028,1010032032,1010032027,1010032026,1010032025,1010032024,1010032023,1010032022,0,1010032038,1010032036,1010032042,1010032043,1010032039,1010032037,0,1010032044,0},
    [1101004046]={1010040474,1010040475,1010040476,1010040472,1010040471,1010040473,1010040470,1010040469,1010040468,1010040467,1010040466,1010040481,0,1010040479,1010040477,1010040482,1010040483,1010040484,1010040478,1010040480,1010040485,0},
    [1101004062]={1010040578,1010040577,1010040579,1010040575,1010040570,1010040576,1010040569,1010040568,1010040567,1010040566,1010040565,1010040564,0,1010040585,1010040580,1010040587,1010040588,1010040589,1010040584,1010040586,1010040590,1010040594},
    [1101004098]={1010040924,1010040926,1010040925,0,1010040937,1010040938,1010040935,1010040934,1010040929,1010040928,1010040927,0,0,1010040939,1010040945,0,0,0,1010040944,1010040936,0,0},
    [1101004138]={1010041136,1010041137,1010041138,1010041134,1010041129,1010041135,1010041128,1010041127,1010041126,1010041125,1010041124,0,0,1010041145,1010041139,0,0,0,1010041144,1010041146,0,0},
    [1101004163]={1010041570,1010041574,1010041575,1010041568,1010041567,1010041569,1010041566,1010041565,1010041564,1010041560,1010041554,0,0,1010041578,1010041576,0,0,0,1010041577,1010041579,0,0},
    [1101004201]={1010041956,1010041957,1010041958,1010041950,1010041949,1010041955,1010041948,1010041947,1010041946,1010041945,1010041944,1010041967,0,1010041965,1010041959,0,0,0,1010041960,1010041966,0,0},
    [1101004209]={1010042038,1010042037,1010042039,1010042035,1010042034,1010042036,1010042029,1010042028,1010042027,1010042026,1010042025,1010042024,0,1010042046,1010042044,1010042048,1010042049,1010042054,1010042045,1010042047,1010042055,0},
    [1101004218]={1010042128,1010042127,1010042129,1010042125,1010042124,1010042126,1010042119,1010042118,1010042117,1010042116,1010042115,1010042114,0,1010042136,1010042134,1010042138,1010042139,1010042144,1010042135,1010042137,1010042145,0},
    [1101004226]={1010042238,1010042237,1010042239,1010042235,1010042234,1010042236,1010042233,1010042232,1010042231,1010042219,1010042218,1010042217,0,1010042243,1010042241,1010042245,1010042246,1010042247,1010042242,1010042244,1010042248,0},
    [1101004246]={1010042406,1010042407,1010042408,1010042404,1010042400,1010042405,1010042399,1010042398,1010042397,1010042396,1010042395,1010042394,0,1010042414,1010042409,1010042416,1010042417,1010042418,1010042410,1010042415,1010042419,1010042420},
    [1101005038]={0,0,1010050327,1010050329,1010050328,1010050330,1010050326,1010050325,1010050324,1010050323,1010050322,1010050334,0,0,0,0,0,0,0,0,0,0},
    [1101005052]={0,0,1010050467,1010050469,1010050468,1010050470,1010050466,1010050465,1010050464,1010050463,1010050462,1010050473,0,0,0,0,0,0,0,0,0,0},
    [1101005098]={0,0,1010050928,1010050930,1010050929,1010050932,1010050927,1010050926,1010050925,1010050924,1010050923,1010050922,0,0,0,0,0,0,0,0,0,0},
    [1101006062]={1010060573,1010060572,1010060574,1010060564,1010060563,1010060571,1010060562,1010060561,1010060554,1010060553,1010060552,1010060551,0,1010060583,1010060581,1010060591,1010060592,1010060584,1010060582,0,1010060593,0},
    [1101006075]={1010060702,1010060701,1010060703,1010060698,1010060697,1010060699,1010060696,1010060695,1010060694,1010060693,1010060692,1010060691,0,1010060706,1010060704,1010060708,1010060709,1010060707,1010060705,0,1010060711,0},
    [1101006085]={1010060796,1010060795,1010060797,1010060793,1010060789,1010060794,1010060788,1010060787,1010060786,1010060785,1010060784,1010060783,0,1010060800,1010060798,1010060804,1010060805,1010060803,1010060799,0,1010060806,0},
    [1101007046]={1010070410,1010070413,1010070414,1010070408,1010070407,1010070409,1010070406,1010070405,1010070404,1010070403,1010070402,1010070418,0,1010070417,1010070415,1010070420,1010070422,1010070419,1010070416,0,1010070423,0},
    [1101007062]={1010070579,1010070578,1010070581,1010070576,1010070575,1010070577,1010070574,1010070573,1010070572,1010070571,1010070569,1010070568,0,1010070584,1010070582,1010070585,1010070586,1010070587,1010070583,0,1010070588,0},
    [1101007071]={1010070663,1010070662,1010070664,1010070659,1010070658,1010070660,1010070657,1010070656,1010070655,1010070654,1010070653,1010070652,0,1010070667,1010070665,1010070668,1010070669,1010070670,1010070666,0,1010070672,0},
    [1101008051]={1010080463,1010080464,1010080465,1010080459,1010080458,1010080462,1010080457,1010080456,1010080455,1010080454,1010080453,1010080452,0,1010080467,1010080466,1010080468,1010080469,1010080473,1010080472,0,1010080475,0},
    [1101008061]={1010080563,1010080564,1010080565,1010080559,1010080558,1010080562,1010080557,1010080556,1010080555,1010080554,1010080553,0,0,1010080567,1010080566,0,0,0,1010080572,0,0,0},
    [1101008070]={1010080609,1010080612,1010080613,1010080608,1010080607,1010080617,1010080606,1010080605,1010080604,1010080603,1010080602,0,0,1010080615,1010080614,0,0,0,1010080616,0,0,0},
    [1101008081]={1010080740,1010080743,1010080745,1010080738,1010080737,1010080739,1010080736,1010080735,1010080734,1010080733,1010080732,1010080748,0,1010080747,1010080746,1010080750,1010080752,1010080749,1010080744,0,1010080753,0},
    [1101008104]={1010080980,1010080982,1010080984,1010080978,1010080977,1010080979,1010080976,1010080975,1010080974,1010080973,1010080972,1010080992,0,1010080986,1010080985,1010080989,1010080987,1010080993,1010080983,0,1010080988,0},
    [1101008116]={1010081110,1010081112,1010081114,1010081108,1010081107,1010081109,1010081106,1010081105,1010081104,1010081103,1010081102,0,0,1010081116,1010081115,0,0,0,1010081113,0,0,0},
    [1101008126]={1010081210,1010081225,1010081226,1010081208,1010081207,1010081209,1010081206,1010081205,1010081204,1010081203,1010081202,1010081218,0,1010081217,1010081216,1010081219,1010081220,1010081222,1010081214,1010081228,1010081227,1010081229},
    [1101008136]={1010081314,1010081315,1010081316,1010081312,1010081308,1010081313,1010081307,1010081306,1010081305,1010081304,1010081303,1010081302,0,1010081318,1010081317,1010081322,1010081323,1010081325,1010081324,0,1010081326,0},
    [1101008146]={1010081401,1010081402,1010081403,1010081398,1010081397,1010081399,1010081396,1010081395,1010081394,1010081393,1010081392,1010081391,0,1010081405,1010081404,1010081406,1010081407,1010081409,1010081408,0,1010081411,0},
    [1101008154]={1010081531,1010081532,1010081533,1010081528,1010081527,1010081529,1010081526,1010081525,1010081524,1010081523,1010081522,1010081521,0,1010081541,1010081534,1010081542,1010081543,1010081545,1010081544,0,1010081546,0},
    [1101008163]={1010081582,1010081583,1010081584,1010081579,1010081578,1010081580,1010081577,1010081576,1010081575,1010081574,1010081573,1010081572,0,1010081586,1010081585,1010081587,1010081588,1010081590,1010081589,0,1010081592,0},
    [1101012033]={1010120284,1010120285,1010120286,1010120280,1010120279,1010120283,1010120278,1010120277,1010120276,1010120275,1010120274,1010120273,0,0,0,0,0,0,0,0,1010120287,0},
    [1101100012]={1011000066,1011000067,1011000068,0,0,0,1011000058,1011000057,1011000056,1011000055,1011000054,1011000053,0,0,0,0,0,0,0,0,1011000073,0},
    [1101102007]={1011010025,1011010024,1011010026,1011010020,1011010019,1011010023,1011010018,1011010017,1011010016,1011010015,1011010014,1011010013,0,0,0,0,0,0,0,0,1011010027,0},
    [1101102017]={1011020027,1011020028,1011020029,1011020025,1011020024,1011020026,1011020019,1011020018,1011020017,1011020016,1011020015,1011020014,0,1011020036,1011020034,1011020038,1011020039,1011020044,1011020035,1011020037,1011020045,1011020047},
    [1101102025]={1011020127,1011020128,1011020129,1011020125,1011020124,1011020126,1011020119,1011020118,1011020117,1011020116,1011020115,1011020114,0,1011020136,1011020134,1011020138,1011020139,1011020144,1011020135,1011020137,1011020145,0},
    [1101102041]={1011020214,1011020215,1011020216,1011020212,1011020211,1011020213,1011020209,1011020208,1011020207,1011020206,1011020205,1011020204,0,1011020219,1011020217,1011020222,1011020223,1011020224,1011020218,1011020221,1011020225,1011020229},
    [1101102049]={1011020356,1011020357,1011020358,1011020354,1011020350,1011020355,1011020349,1011020348,1011020347,1011020346,1011020345,1011020344,0,1011020364,1011020359,1011020366,1011020367,1011020368,1011020360,1011020365,1011020369,1011020370},
    [1101101007]={1011020436,1011020437,1011020438,1011020434,1011020430,1011020435,1011020429,1011020428,1011020427,1011020426,1011020425,1011020424,0,1011020444,1011020439,1011020446,1011020447,1011020448,1011020440,1011020445,1011020449,1011020450},
    [1102001120]={1020011137,1020011138,1020011139,1020011135,1020011134,1020011136,1020011133,1020011132,0,0,0,0,0,0,0,0,0,0,0,1020011142,0,0},
    [1102001130]={1020011247,1020011248,1020011249,1020011245,1020011244,1020011246,1020011243,1020011242,0,0,0,0,0,0,0,0,0,0,0,1020011250,0,0},
    [1102002043]={1020020372,1020020374,1020020373,1020020383,1020020380,1020020384,1020020379,1020020378,1020020377,1020020376,1020020375,1020020388,0,1020020385,1020020387,0,0,0,1020020386,0,0,0},
    [1102002061]={1020020552,1020020554,1020020553,1020020563,1020020562,1020020564,1020020559,1020020558,1020020557,1020020556,1020020555,1020020578,0,1020020565,1020020567,1020020573,1020020574,1020020572,1020020566,0,1020020569,0},
    [1102002136]={1020021314,1020021313,1020021315,1020021309,1020021308,1020021312,1020021307,1020021306,1020021305,1020021304,1020021303,1020021302,0,1020021318,1020021316,1020021323,1020021324,1020021322,1020021317,0,1020021325,0},
    [1102002424]={1020024193,1020024192,1020024194,1020024189,1020024188,1020024190,1020024187,1020024186,1020024185,1020024184,1020024183,1020024182,0,1020024197,1020024195,1020024199,1020024200,1020024198,1020024196,0,1020024202,0},
    [1102003080]={1020030755,1020030756,1020030758,0,1020030749,1020030754,1020030748,1020030747,1020030746,1020030745,1020030744,1020030764,0,1020030760,0,1020030759,1020030757,0,0,1020030765,0,0},
    [1102003100]={1020030956,1020030957,1020030958,1020030954,1020030950,1020030955,1020030949,1020030948,1020030947,1020030946,1020030945,1020030944,0,1020030964,0,1020030960,1020030959,1020030965,0,1020030967,1020030966,1020030968},
    [1102005064]={1020050588,1020050589,1020050590,0,0,0,1020050587,1020050586,1020050585,1020050584,1020050583,1020050582,0,0,0,0,0,0,0,0,1020050592,0},
    [1103001101]={1030010954,1030010955,1030010956,0,0,0,0,0,0,0,1030010953,1030010952,1030010951,0,0,0,0,0,0,1030010957,0,1030010958},
    [1103001146]={1030011344,1030011345,1030011346,0,0,0,0,0,0,0,1030011343,1030011342,1030011341,0,0,0,0,0,0,1030011347,0,1030011348},
    [1103001154]={1030011484,1030011485,1030011486,0,0,0,0,0,0,0,1030011483,1030011482,1030011481,0,0,0,0,0,0,1030011487,0,1030011488},
    [1103001179]={1030011738,1030011739,1030011741,0,0,0,1030011737,1030011736,1030011735,1030011734,1030011733,1030011732,1030011731,0,0,0,0,0,0,1030011742,1030011743,1030011744},
    [1103001191]={1030011858,1030011859,1030011861,0,0,0,1030011857,1030011856,1030011855,1030011854,1030011853,1030011852,1030011851,0,0,0,0,0,0,1030011862,1030011863,1030011864},
    [1103001202]={1030011948,1030011949,1030011950,0,0,0,1030011947,1030011946,1030011945,1030011944,1030011943,1030011942,1030011941,0,0,0,0,0,0,1030011951,1030011952,1030011953},
    [1103002030]={1030020245,1030020246,1030020247,1030020252,1030020249,1030020253,1030020258,1030020257,1030020256,1030020255,1030020244,1030020243,1030020242,0,0,0,0,0,0,1030020248,0,0},
    [1103002059]={1030020544,1030020545,1030020546,1030020542,1030020539,1030020543,1030020538,1030020537,1030020536,1030020535,1030020534,1030020533,1030020532,0,0,0,0,0,0,1030020547,1030020548,0},
    [1103002087]={1030020824,1030020825,1030020826,0,0,0,1030020818,1030020817,1030020816,1030020815,1030020814,1030020813,1030020812,0,0,0,0,0,0,1030020827,1030020828,0},
    [1103002106]={1030021009,1030021010,1030021012,1030021015,1030021014,1030021016,1030021008,1030021007,1030021006,1030021005,1030021004,1030021003,1030021002,0,0,0,0,0,0,1030021013,1030021017,0},
    [1103002113]={1030021079,1030021080,1030021082,1030021085,1030021084,1030021086,1030021078,1030021077,1030021076,1030021075,1030021074,1030021073,1030021072,0,0,0,0,0,0,1030021083,1030021087,0},
    [1103003022]={1030030165,1030030166,1030030167,1030030172,1030030169,1030030173,0,0,0,0,1030030164,1030030163,1030030162,0,0,0,0,0,0,0,0,0},
    [1103003030]={1030030256,1030030257,1030030258,1030030254,1030030253,1030030255,1030030248,1030030247,1030030246,1030030245,1030030244,1030030243,1030030242,0,0,0,0,0,0,1030030259,1030030249,0},
    [1103003042]={1030030374,1030030375,1030030376,1030030372,1030030369,1030030373,0,0,0,0,1030030364,1030030363,1030030362,0,0,0,0,0,0,1030030377,0,0},
    [1103003051]={1030030458,1030030459,1030030460,1030030456,1030030455,1030030457,0,0,0,0,1030030454,1030030453,1030030452,0,0,0,0,0,0,1030030463,0,0},
    [1103003062]={1030030568,1030030569,1030030570,1030030566,1030030565,1030030567,0,0,0,0,1030030564,1030030563,1030030562,0,0,0,0,0,0,1030030572,0,0},
    [1103003079]={1030030744,1030030745,1030030746,1030030742,1030030740,1030030743,1030030738,1030030737,1030030736,1030030735,1030030734,1030030733,1030030732,0,0,0,0,0,0,1030030747,1030030739,0},
    [1103003087]={1030030825,1030030826,1030030827,1030030823,1030030824,1030030824,1030030818,1030030817,1030030816,1030030815,1030030814,1030030813,1030030812,0,0,0,0,0,0,1030030828,1030030819,0},
    [1103004037]={1030040315,1030040316,1030040317,1030040325,1030040324,1030040323,0,0,0,0,1030040314,1030040313,1030040312,1030040327,1030040326,0,0,0,1030040328,1030040329,0,0},
    [1103006030]={1030060245,1030060246,1030060247,0,1030060253,1030060252,0,0,0,0,1030060244,1030060243,1030060242,0,0,0,0,0,0,0,0,0},
    [1103007028]={1030070233,1030070234,1030070235,1030070226,1030070225,1030070227,1030070218,1030070217,1030070216,1030070215,1030070214,1030070213,1030070212,0,0,0,0,0,0,1030070236,1030070219,0},
    [1103012010]={0,0,0,0,0,0,1030120038,1030120037,1030120036,1030120035,1030120034,1030120033,1030120032,0,0,0,0,0,0,0,0,0},
    [1103012019]={0,0,0,0,0,0,1030120138,1030120137,1030120136,1030120135,1030120134,1030120133,1030120132,0,0,0,0,0,0,0,0,0},
    [1103012031]={0,0,0,0,0,0,1030120258,1030120257,1030120256,1030120255,1030120254,1030120253,1030120252,0,0,0,0,0,0,0,0,0},
    [1103012039]={0,0,0,0,0,0,1030120339,1030120338,1030120337,1030120336,1030120335,1030120334,1030120333,0,0,0,0,0,0,0,0,0},
    [1103102007]={1031020026,1031020027,1031020028,1031020024,1031020023,1031020025,1031020019,1031020018,1031020017,1031020016,1031020015,1031020014,1031020013,0,0,0,0,0,0,1031020029,0,0},
    [1105001034]={0,0,0,0,1050010287,1050010289,1050010286,1050010285,1050010284,1050010283,1050010282,0,0,0,0,0,0,0,0,1050010292,0,0},
    [1105001048]={0,0,0,1050010429,1050010428,1050010434,1050010427,1050010426,1050010425,1050010424,1050010423,0,0,0,0,0,0,0,0,1050010435,0,1050010436},
    [1105001069]={0,0,0,1050010639,1050010638,1050010640,1050010637,1050010636,1050010635,1050010634,1050010633,1050010645,0,0,0,0,0,0,0,1050010643,1050010646,1050010644},
    [1105002091]={0,0,0,0,0,0,1050020847,1050020846,1050020845,1050020844,1050020843,1050020842,0,0,0,0,0,0,0,0,0,1050020848},
    [1105010019]={0,0,0,0,0,0,1050100144,1050100143,1050100142,1050100141,1050100139,1050100138,0,0,0,0,0,0,0,0,0,0},
    [1101006098] = {1010060925,1010060926,1010060927,1010060919,0,1010060924,1010060918,1010060917,1010060916,1010060915,1010060914,1010060913,0,1010060930,1010060928,1010060929,1010060935,1010060934,1010060933,0,1010060936,0},
    [1101006106] = {1010061004,1010061005,1010061006,1010060999,1010061000,1010061003,1010060998,1010060997,1010060996,1010060995,1010060994,1010060993,0,1010061009,1010061007,1010061008,1010061014,1010061013,1010061010,0,1010061015,0},
}
local F = {}
local DEBUG = false  
function F.log(...)
    if DEBUG then print("[AddOutfit]", ...) end
end

local MATCH_CONFIG = {
    outfitRes = 0,        
    hatRes    = 0,        
    maskRes   = 0,
    glassRes  = 0,
    tshirtRes = 0,        
    pantsRes  = 0,        
    shoesRes  = 0,        
    bagRes    = 0,        
    helmetRes = 0,        
    weaponSkins = {},
}

-- Bảng ID các siêu xe (Thêm tự do nếu có ID mới)
local ITEMS = {
    -- HỆ THỐNG GỐC CỦA V7.5 (KHÔNG ĐƯỢC XÓA DÒNG NÀY)
    -- ==============================================================================
    -- ==============================================================================
    -- 1. SÚNG NÂNG CẤP (CHỈ LẤY CẤP ĐỘ CAO NHẤT CỦA TỪNG KHẨU SÚNG)
    -- ==============================================================================
    -- [ M416 ]
    -- [ AKM ]
    -- súng M16A4
    -- [ SCAR-L ]
    -- [ M762 ]
    -- [ AUG ]
    -- [ GROZA ]
    -- [ QBZ & Mk47 & G36C & Honey Badger & FAMAS & ASM Abakan & ACE32 ]
    -- [ SMG (UZI, UMP45, Vector, Thompson, Bizon, MP5K, P90) ]
    -- [ SNIPER & MARKSMAN RIFLE (Kar98, M24, AWM, SKS, SLR, Mk14, etc.) ]
    -- [ SHOTGUN & MACHINE GUN (S12K, DBS, M249, DP-28, MG3...) ]
    -- [ CẬN CHIẾN & VŨ KHÍ KHÁC (Skorpion, Nỏ, Chảo, Dao...) ]
    -- ==============================================================================
    -- 2. FULL SIÊU XE (VIP VEHICLES)
    -- ==============================================================================
    -- [ McLaren ]
    -- [ Koenigsegg ]
    -- [ Lamborghini ]
    -- [ Bugatti ]
    -- [ Aston Martin ]
    -- [ Pagani ]
    -- [ Bentley ]
    -- [ Maserati ]
    -- [ Dodge / SRT ]
    -- [ Porsche ]
    -- [ Shelby / Ford ]
    -- [ Lotus ]
    -- [ Apollo ]
    -- [ SSC Tuatara ]
    -- [ Tesla ]
    -- [ Ducati / Motor VIP ]
    -- ==============================================================================
    -- 3. FULL BAY DÙ (DÙ RƠI, TÀU LƯỢN, VÁN TRƯỢT BAY)
    -- ==============================================================================
    -- [ DÙ (Parachutes) ]
    -- [ TÀU LƯỢN / VÁN TRƯỢT / THIẾT BỊ BAY (Gliders/Hoverboards) ]
    -- ==============================================================================
    -- 3. TRANG PHỤC (OUTFITS), X-SUIT & PHỤ KIỆN
    -- ==============================================================================
    -- [ X-SUIT ]
    -- [ OUTFITS ]
    -- [ Dragon Ball Super Collab ]
    -- [ Evangelion Collab ]
    -- [ Attack on Titan Collab ]
    -- [ Kaiju No. 8 Collab ]
    -- [ BlackPink & Kpop Collabs ]
    -- [ CÁC COLLAB NỔI BẬT KHÁC (Messi, Lý Tiểu Long, SPYxFAMILY...) ]
    -- [ Set Đồ Đỏ Tự Nhiên & Siêu VIP của Game ]
    -- ==============================================================================
    -- 4. ÁO, QUẦN, GIÀY ĐẸP & TDM (PHONG CÁCH CỰC CHẤT)
    -- ==============================================================================
    -- [ BAPE & ALAN WALKER ]
    -- [ Đồ TDM Phổ Biến (Khăn bịt mặt, Áo Lính, Áo Khoác Đen...) ]
    -- [ CÁC ÁO LẺ VIP (Collab, Siêu Xe) ]
        -- [ HÀNH ĐỘNG ]
    -- tóc mặt tùm lum
-- ==============================================================================
    -- MŨ GIÁP VIP (CHỈ LẤY CẤP 1 - GỌN GÀNG, DỄ ẨN NẤP)
    -- ==============================================================================
    -- ==============================================================================
    -- BA LÔ VIP (CHỈ LẤY CẤP 1 - GỌN GÀNG, DỄ ẨN NẤP)
    -- ==============================================================================
        -- [ BALO, MŨ & DÙ LƯỢN ]
    -- id bổ xung
    -- اسكنات إضافية مضافة بناءً على قائمة المستخدم:
    -- ===== ADDED IDS (deduped) =====
    -- cleaned unique list
    703029, 703044, 703046, 703048, 1400010, 1400062, 1400070, 1400083, 1400100, 1400106, 1400112, 1400117,
    1400134, 1407917, 1400170, 1400172, 1400173, 1400174, 1400175, 1400177, 1400179, 1400180, 1400228, 1400231,
    1400233, 1400236, 1400237, 1400238, 1400242, 1400244, 202408070, 202408071, 202408072, 202408073, 202408074, 202408075,
    1407905, 1407906, 1407907, 1407908, 1407909, 1407910, 1407911, 1407912, 1407913, 1407914, 1407915, 1407916,
    1410585, 1101004163, 1101004201, 1101004209, 1101004218, 1101004226, 1101004236, 1101004246, 1101004046, 1101004062, 1101004078, 1101004086,
    1101004098, 1101004138, 1101001174, 1101001213, 1101001242, 1101001265, 1101001276, 1101001063, 1101001089, 1101001103, 1101001116, 1101001128,
    1101001143, 1101001154, 1101001231, 1101001249, 1101001256, 1101001042, 1101001068, 1101002156, 1101002149, 1101002142, 1101002133, 1101002125,
    1101002110, 1101002117, 1101002103, 1101002081, 1101002068, 1101002056, 1101002029, 1101003146, 1101003167, 1101003227, 1101003057, 1101003070,
    1101003080, 1101003099, 1101003119, 1101003188, 1101003195, 1101003208, 1101003219, 1101003173, 1101003212, 1101008081, 1101008104, 1101008146,
    1101008154, 1101008051, 1101008061, 1101008070, 1101008116, 1101008126, 1101008136, 1101008163, 1101008026, 1101008036, 1101006062, 1101006085,
    1101006075, 1101006033, 1101006044, 1101006067, 1101005038, 1101005052, 1101005098, 1101005019, 1101005025, 1101005043, 1101005082, 1101005090,
    1101005105, 1101007046, 1101007062, 1101007071, 1101007025, 1101007036, 1101007079, 1101009019, 1101010029, 1101012033, 1101012009, 1101012018,
    1101012024, 1101100012, 1101100018, 1101101007, 1101102025, 1101102041, 1101102049, 1101102007, 1101102017, 1101102032, 1102001120, 1102001130,
    1102001024, 1102001036, 1102004048, 1102004034, 1102004018, 1102001058, 1102001069, 1102001089, 1102001103, 1102001102, 1102002438, 1102002446,
    1102002043, 1102002061, 1102002136, 1102002424, 1102002053, 1102002070, 1102002090, 1102002112, 1102002117, 1102002129, 1102002143, 1102003080,
    1102003100, 1102003020, 1102003031, 1102003039, 1102003052, 1102003065, 1102003072, 1102003090, 1102005064, 1102005007, 1102005020, 1102005041,
    1102005052, 1102005057, 1102005072, 1102005078, 1102007019, 1102007022, 1102105012, 1102105028, 1102105018, 1103001202, 1103001060, 1103001079,
    1103001101, 1103001129, 1103001146, 1103001154, 1103001179, 1103001191, 1103001085, 1103001160, 1103001183, 1103002030, 1103002059, 1103002087,
    1103002106, 1103002156, 1103002049, 1103002047, 1103002094, 1103003022, 1103003030, 1103003042, 1103003051, 1103003062, 1103003079, 1103003087,
    1103003099, 1103003092, 1103004037, 1103004046, 1103004058, 1103004080, 1103004087, 1103005024, 1103005048, 1103009022, 1103009037, 1103009051,
    1103009042, 1103006030, 1103006046, 1103006058, 1103006063, 1103006075, 1103007028, 1103007020, 1103007038, 1103007043, 1103012010, 1103012019,
    1103012031, 1103012039, 1103012024, 1103100007, 1103102007, 1103103007, 1104001035, 1104002022, 1104002049, 1104003026, 1104003037, 1104003046,
    1104004035, 1104004041, 1104004051, 1104004024, 1104102004, 1105001034, 1105001048, 1105001069, 1105001020, 1105001054, 1105001062, 1105001075,
    1105002091, 1105002018, 1105002035, 1105002058, 1105002063, 1105002071, 1105002076, 1105002083, 1105002096, 1105010019, 1105010008, 1105010026,
    1106008013, 1106008022, 1106011008, 1106011003, 1107001018, 1107098003, 1108001057, 1108001064, 1108001069, 1108001081, 1108001085, 1108001098,
    1108001104, 1108002059, 1108004125, 1108004160, 1108004145, 1108004283, 1108004337, 1108004356, 1108004365, 1108004377, 1108004416, 1108005050,
    1961007, 1961010, 1961012, 1961013, 1961014, 1961015, 1961147, 1961148, 1961149, 1907054, 1907058, 1907059,
    1961016, 1961017, 1961018, 1961029, 1961030, 1961031, 1961032, 1903074, 1903075, 1903076, 1961020, 1961021,
    1961024, 1961025, 1961144, 1961145, 1903079, 1903080, 1908066, 1908067, 1961041, 1961042, 1961043, 1915099,
    1961044, 1961045, 1961046, 1961047, 1961151, 1961152, 1915017, 1915018, 1961153, 1961048, 1961049, 1915005,
    1915006, 1915007, 1908084, 1908085, 1961051, 1961052, 1961053, 1961054, 1961055, 1961056, 1961057, 1961137,
    1961138, 1961139, 1903200, 1903201, 1908094, 1908095, 1915008, 1915009, 1961038, 1961039, 1961040, 1908075,
    1908076, 1908077, 1908078, 1961036, 1961037, 1961050, 1961136, 1961150, 1903088, 1903089, 1903090, 1903189,
    1903190, 1908086, 1908088, 1908089, 1908188, 1908189, 1961062, 1961063, 1961064, 1903218, 1903219, 1908108,
    1908109, 1915021, 1915022, 1961058, 1961059, 1903210, 1903211, 1961068, 1961069, 1961060, 1961061, 1961065,
    1961066, 1961067, 1903220, 1903221, 1903222, 1903223, 1961140, 1961141, 1961142, 1961143, 1903071, 1903072,
    1903073, 1901028, 1901076, 1901075, 1901074, 1901073, 1901018, 1901027, 1901047, 1901066, 1901089, 1901092,
    1901093, 1901108, 1901070, 1901090, 1401000, 1401001, 1401002, 1401003, 1401005, 1401006, 1401007, 1401008,
    1401009, 1401010, 1401011, 1401012, 1401013, 1401014, 1401015, 1401016, 1401017, 1401018, 1401019, 1401020,
    1401021, 1401022, 1401023, 1401024, 1401025, 1401026, 1401027, 1401028, 1401029, 1401031, 1401032, 1401033,
    1401034, 1401035, 1401036, 1401037, 1401038, 1401039, 1401040, 1401041, 1401043, 1401044, 1401045, 1401046,
    1401047, 1401048, 1401050, 1401051, 1401052, 1401053, 1401054, 1401055, 1401056, 1401057, 1401059, 1401060,
    1401061, 1401062, 1401063, 1401064, 1401065, 1401066, 1401067, 1401068, 1401071, 1401072, 1401074, 1401085,
    1401086, 1401087, 1401088, 1401089, 1401090, 1401091, 1401092, 1401094, 1401095, 1401096, 1401097, 1401098,
    1401100, 1401102, 1401103, 1401104, 1401106, 1401107, 1401108, 1401109, 1401111, 1401112, 1401113, 1401115,
    1401117, 1401119, 1401122, 1401124, 1401125, 1401127, 1401128, 1401129, 1401130, 1401131, 1401133, 1401134,
    1401135, 1401137, 1401138, 1401139, 1401140, 1401141, 1401142, 1401145, 1401146, 1401147, 1401148, 1401149,
    1401150, 1401151, 1401152, 1401153, 1401154, 1401155, 1401156, 1401157, 1401159, 1401160, 1401161, 1401163,
    1401164, 1401165, 1401167, 1401168, 1401169, 1401170, 1401171, 1401174, 1401177, 1401178, 1401179, 1401181,
    1401182, 1401183, 1401184, 1401186, 1401187, 1401188, 2021, 1401189, 1401190, 1401191, 1401192, 1401193,
    1401194, 1401195, 1401196, 1401197, 1401198, 1401200, 1401201, 1401204, 1401205, 1401208, 1401209, 1401210,
    1401212, 1401213, 1401215, 1401216, 1401217, 1401218, 1401219, 1401220, 1401221, 1401222, 1401223, 1401224,
    1401225, 1401227, 1401228, 1401231, 1401232, 1401233, 1401234, 1401235, 1401236, 1401237, 1401238, 1401239,
    1401240, 1401241, 1401242, 1401243, 1401244, 1401245, 1401246, 1401247, 1401248, 1401249, 1401250, 1401252,
    1401254, 1401255, 1401256, 1401257, 1401258, 1401259, 1401260, 1401261, 1401262, 1401263, 1401264, 1401265,
    1401266, 1401267, 1401268, 1401269, 1401270, 1401271, 1401272, 1401273, 1401274, 1401275, 1401276, 2022,
    1401277, 1401278, 1401280, 1401281, 1401282, 1401283, 1401284, 1401285, 1401286, 1401287, 1401289, 1401290,
    1401291, 1401292, 1401294, 1401295, 1401296, 1401298, 1401299, 1401300, 1401301, 1401302, 1401303, 1401308,
    1401309, 1401310, 1401311, 1401312, 1401313, 1401314, 1401315, 1401316, 1401317, 1401318, 1401319, 1401320,
    1401323, 1401324, 1401325, 1401326, 1401330, 1401332, 1401334, 1401335, 1401336, 1401337, 1401338, 1401339,
    1401340, 1401343, 1401345, 1401346, 1401347, 1401349, 1401351, 1401353, 1401355, 1401356, 1401357, 1401360,
    1401361, 1401362, 1401363, 1401364, 1401365, 1401366, 1401367, 1401368, 1401369, 1401370, 1401371, 1401372,
    1401373, 1401374, 1401375, 2023, 1401376, 1401377, 1401378, 1401379, 1401380, 1401381, 1401382, 1401383,
    1401385, 1401386, 1401387, 1401388, 1401389, 1401390, 1401391, 1401392, 1401393, 1401394, 1401395, 1401396,
    1401397, 1401398, 1401399, 1401400, 1401401, 1401402, 1401403, 1401404, 1401405, 1401406, 1401407, 1401408,
    1401409, 1401410, 1401411, 1401412, 1401413, 1401416, 1401417, 1401418, 1401419, 1401420, 2024, 1401421,
    1401422, 1401423, 1401424, 1401425, 1401426, 1401427, 1401428, 1401429, 1401430, 1401431, 1401432, 1401433,
    1401434, 1401435, 1401436, 1401437, 1401438, 1401439, 1401440, 1401441, 1401442, 1401443, 1401444, 1401445,
    1401446, 1401447, 1401448, 1401449, 1401450, 1401451, 1401452, 1401453, 1401454, 1401455, 1401456, 1401457,
    1401458, 1401459, 1401460, 1401461, 1401462, 1401463, 1401464, 1401465, 1401466, 1401467, 1401468, 1401469,
    1401470, 1401471, 1401472, 1401473, 1401474, 1401475, 1401476, 1401477, 1401478, 1401479, 1401480, 1401481,
    1401482, 1401483, 1401484, 1401485, 1401486, 1401487, 1401488, 1401489, 1401490, 1401491, 1401492, 1401493,
    1401494, 1401495, 1401496, 1401497, 1401498, 1401499, 1401500, 1401511, 1401513, 1401515, 1401516, 1401517,
    1401519, 1401520, 1401521, 1401526, 1401527, 1401528, 1401529, 1401530, 1401531, 1401532, 1401534, 1401538,
    1401540, 1401541, 1401542, 1401543, 1401544, 1401545, 1401546, 1401547, 1401548, 1401549, 1401551, 1401554,
    1401555, 1401556, 1401610, 1401611, 1401613, 1401615, 1401616, 1401617, 1401618, 1401619, 1401620, 1401621,
    1401622, 1401623, 1401624, 1401625, 1401628, 1401629, 1401811, 1401813, 1401814, 1401815, 1401816, 1401817,
    1401820, 1401822, 1401823, 1401824, 1401826, 1401827, 1401828, 1401829, 1401832, 1401833, 1401835, 1401836,
    1401837, 1401838, 1401839, 1401840, 1401841, 1401842, 1401843, 1401844, 1401845, 1401846, 4151001, 4151002,
    4151003, 4151004, 4151006, 4151010, 4151012, 4151013, 4151014, 4151015, 4151017, 4151018, 4151019, 4151020,
    4151021, 4151022, 4151023, 4151024, 4151025, 4151026, 4151027, 4151028, 4151029, 4151030, 4151031, 4151032,
    4151034, 4151035, 4151036, 4151037, 4151038, 4151040, 4151041, 4151042, 4151043, 4151044, 4151045, 4151046,
    4151056, 4151057, 4151058, 4151059, 4151060, 4151061, 4151062, 4151063, 4151064, 4151065, 4151066, 4151067,
    4151068, 4151069, 4151070, 4151071, 4151072, 4151073, 4151074, 4151075, 4151076, 4151077, 4151078, 4151079,
    4151080, 4151083, 4151084, 4151085, 4151086, 4151087, 4151089, 4151090, 4151091, 4151092, 4151093, 4151094,
    4151095, 4151096, 4151097, 4151098, 4151099, 4151103, 4151104, 4151105, 4151106, 4151107, 4151108, 4151109,
    4151110, 4151111, 4151112, 4151113, 4151114, 4151115, 4151117, 4151118, 4151119, 4151120, 4151121, 4151122,
    4151123, 4151124, 4151125, 4151126, 4151127, 4151128, 4151129, 4151130, 4151131, 4151132, 4151133, 4151134,
    4151135, 4151138, 4151139, 4151140, 4151141, 4151142, 4151143, 202408087, 202408061, 1102001001, 4152031, 4152035,
    4152036, 4152037, 4152038, 4152039, 4152041, 4152042, 4152043, 4152044, 4152045, 4152046, 4152058, 4152059,
    4152060, 4152061, 4152063, 4152066, 4152067, 4152068, 4152069, 4152070, 4152076, 4152077, 4152078, 4152079,
    4152080, 4152092, 4152093, 4152094, 4152095, 4152096, 4152097, 4152098, 4152099, 4152116, 1407895, 1407856,
    1405628, 1406469, 1405870, 1407140, 1407142, 1407141, 1407550, 1406638, 1406641, 1406872, 1406971, 1407103,
    1407219, 1407366, 1407512, 1407625, 1407667, 1407870, 1407871, 1407812, 1407758, 1407286, 1407329, 1407391,
    1407392, 1407387, 1407440, 1406985, 1407470, 1407471, 1407522, 1407330, 1407523, 1407558, 1407559, 1407572,
    1407682, 1407695, 1407696, 1407632, 1407573, 1406398, 1406399, 1406482, 1406483, 1406555, 1406573, 1406574,
    1406656, 1406657, 1406742, 1406744, 1406789, 1406823, 1406824, 1406897, 1407277, 1406891, 1405623, 1400687,
    1407618, 1406937, 1406938, 1406939, 1406947, 1406948, 1406950, 1406951, 1406952, 1406953, 1406954, 1407264,
    1407265, 1407266, 1407267, 1407268, 1407269, 1407270, 1407271, 1406385, 1406386, 1406387, 1406388, 1406389,
    1407563, 1407565, 1407566, 1407567, 1407568, 1407569, 1407672, 1407673, 1407674, 1407675, 1407676, 1407677,
    1407678, 1407679, 1406132, 1406133, 1406134, 1406135, 1406161, 1406162, 1406163, 1406164, 1406178, 1406179,
    1406180, 1406181, 1407346, 1407347, 1407348, 1407349, 1407350, 1407745, 1407746, 1407747, 1407748, 1407749,
    1407750, 1407751, 1407826, 1407827, 1407828, 1407829, 1407687, 1407688, 1406648, 1406649, 1406728, 1406729,
    1406730, 1406731, 1407206, 1407401, 1407402, 1407404, 1407405, 1407408, 1407769, 1407770, 1407771, 1407772,
    1407773, 1407794, 1407795, 1407796, 1407798, 1407800, 1407801, 1407846, 1407848, 1407901, 1407902, 1405160,
    1405161, 1405186, 1405662, 1405663, 1406020, 1406456, 1406568, 1406569, 1406732, 1406733, 1406764, 1400569,
    1400650, 1400651, 1404000, 1404002, 1404003, 1404048, 1404049, 1404050, 1404051, 1404016, 1404017, 1404042,
    1404043, 1404044, 1404045, 1404340, 1403038, 1403064, 402001, 402037, 402043, 402045, 1400158, 1402005,
    1403100, 403010, 403028, 403181, 403182, 403183, 403192, 404006, 404008, 404013, 404015, 404026,
    404028, 404084, 404100, 405001, 405002, 405019, 405044, 1400013, 1404142, 1404143, 1404218, 1404219,
    1404326, 1404327, 1404405, 1404406, 1404411, 1404412, 1404413, 1404414, 1404426, 1404427, 1404428, 1404508,
    1400324, 1400325, 452001, 452002, 452003, 12201301, 12216101, 12212201, 12219207, 12209001, 12219561, 12210001,
    12219022, 12208801, 12210801, 12200701, 12219242, 12206001, 12205401, 12205201, 12212601, 12205601, 12219208, 12212001,
    12206801, 12209801, 12211401, 12207001, 12211801, 12207901, 12203401, 12204001, 12201801, 12215601, 12215532, 12213201,
    12215529, 12219053, 12204601, 12215701, 12219003, 12219004, 12219009, 12219216, 1404198, 1410085, 1404366, 1403137,
    1410480, 1403028, 40605011, 1404323, 1406001, 1403002, 1502001183, 1502001194, 1502001093, 1502001305, 1502001320, 1502001105,
    1502001364, 1502001373, 1502001402, 1502001403, 1502001427, 1502001443, 1502001450, 1502001471, 1502001480, 1502001490, 1502001495, 1502001001,
    1502001004, 1502001005, 1502001046, 1502001058, 1502001064, 1502001073, 1502001078, 1502001086, 1502001099, 1502001115, 1502001133, 1502001145,
    1502001154, 1502001175, 1502001230, 1502001248, 1502001264, 1502001276, 1502001294, 1502001301, 1502001357, 1502001381, 1502001416, 1502001453,
    2025, 1501001174, 1501002174, 1501003174, 1501001045, 1501002045, 1501003045, 1501001220, 1501001265, 1501001548, 1501001559, 1501001567,
    1501001577, 1501001607, 1501001061, 1501001062, 1501001082, 1501001112, 1501001133, 1501001243, 1501001273, 1501001304, 1501001331, 1501001340,
    1501001376, 1501001400, 1501001463, 1501001476, 1501001480, 1501001487, 1501001521, 1501001539, 1501001540, 1501001554, 1501001587, 1501001597,
    1501001632, 1501001643, 1501001650, 1501001683, 1501001715, 1501001720, 1501001024, 1501002024, 1501003024, 1501001742, 1501002742, 1501003742,
    1501001058, 1501002058, 1501003058, 1501001726, 1501002726, 1501003726, 1501001287, 1501002287, 1501003287, 1501001640, 1501002640, 1501003640,
    1501001688, 1501002688, 1501003688, 1501003051, 1501002051, 1501001051, 1502001014, 1502002014, 1502003014, 1502001439, 1502002439, 1502003439,
    1502002069, 1502001069, 1502003069, 1502001031, 1502002031, 1502003031, 1502001363, 1502002363, 1502003363, 1502001023, 1400092, 1400101,
    1400122, 1404191, 1405128, 1405129, 140224445, 1407961, 1407962, 1407963, 19080660, 1407964, 1407965, 1407966,
    1407967, 1407968, 1407969, 1407970, 1407971, 1502001508, 1502002508, 1502003508, 1411134, 1411133, 1411135, 1403771,
    1403770, 1407994, 1407993, 1101006106, 1101006098, 4151145, 1903230, 1903231, 1903232, 1908117, 1953011, 1953021,
    1953012, 1908118, 1908119, 19116002, 19116003, 19116004, 1961070, 1961071, 1961072, 1961073, 1408045, 1408038,
    1407990, 1407922, 1407704, 1400782, 1407614, 1407276, 1410356, 40605012, 401035, 1916004, 1916005, 1916006,
    1408136, 1408143, 1408150, 1400426, 1402218, 1400168, 1400165, 1410299, 1410681, 1405092, 4151160, 1101005115,
    1501003057, 1408161, 1501003042, 1501003073, 1405229, 1405482, 1105001088, 1404423, 1403627, 1404127, 1404164, 1404134,
    1404133, 1404293, 1402834, 1402582, 1402838, 1400374, 1400119, 1400098, 1400225, 1400053, 402167, 402169,
    402162, 402141, 402136, 1102008006, 1501003081, 1501003047, 1501003043, 1501003041, 1408061, 1408060, 1408016, 1407981,
    1407841, 1407825, 1407808, 1407741, 1407735, 1407734, 1407703, 1407592, 1407354, 1407285, 1407275, 1407211,
    1407160, 1407106, 1407062, 1407048, 1407049, 1407044, 1406977, 1406892, 1406798, 1406790, 1406663, 1406590,
    1406198, 1406189, 1406146, 1405372, 1405366, 1405340, 1405341, 1405279, 1405222, 1405207, 1405132, 1405127,
    1405121, 1405102, 1405090, 1405091, 1400799, 1400778, 1108004473, 1108004474, 1104003053, 1407483, 1406140, 140562030,
    140563830, 1407139, 1405953, 1407034, 1405689, 1405436, 1405608, 1405435, 1405434, 1405433, 1405375, 1404530,
    1404529, 1404456, 1404448, 1404437, 1404245, 1404244, 1404243, 1404220, 1404185, 1404153, 1404147, 1404145,
    1404146, 1404144, 1404092, 1404053, 1404047, 1400780, 1400708, 1400698, 1400697, 1400680, 1400321, 1400261,
    1400138, 1400136, 1400108, 1400096, 1400095, 1400084, 1400082, 1400054, 1400051, 1400049, 1400012, 1400008,
    1404522, 1404441, 1404425, 1404419, 1404397, 1404302, 1404292, 1404260, 1404240, 1404249, 1404230, 1404167,
    1404152, 1400115, 1400085, 1400052, 1400055, 1400050, 1404151, 1400371, 1411193, 1411068, 1411030, 1410825,
    1410758, 1410597, 1410323, 1404395, 1403691, 1403146, 1403141, 1403095, 1402708, 1402636, 140070806, 140070802,
    140070805, 140070801, 140070804, 140070803,

    -- SkinZone Trails
    4531001, 4531002, 4531003, 4531004, 4541001, 4541004, 4541005,
}

local INS_BASE = 2000000000
local PKG_SLOT = 3
local MELEE_ID = 108
local HAT_SUB = 401
local MASK_SUB = 402
local OUTFIT_SUB = 403
local PANTS_SUB = 404
local SHOES_SUB = 405
local GLASS_SUB = 407
local GLIDER_SUB = 415      
local GLOVES_SUB = 452
local GLIDER_SUBS = { [413] = true, [414] = true, [415] = true }

F.CUST_SLOT = {
    NONE = 0,
    HeadEquipemtSlot = 1,
    HairEquipemtSlot = 2,
    HatEquipemtSlot = 3,
    FaceEquipemtSlot = 4,
    ClothesEquipemtSlot = 5,
    PantsEquipemtSlot = 6,
    ShoesEquipemtSlot = 7,
    BackpackEquipemtSlot = 8,
    HelmetEquipemtSlot = 9,
    ArmorEquipemtSlot = 10,
    ParachuteEquipemtSlot = 11,
    GlassEquipemtSlot = 12,
    NightVisionEquipemtSlot = 13,
    BeardEquipemtSlot = 14,
    GlideEquipemtSlot = 15,
    HandEffectEquipemtSlot = 16,
    BackPack_PendantSlot = 17,
}
_G.CustSlotType = F.CUST_SLOT

local CHASSIS_LIGHT_SUB = 7302
local CHASSIS_LIGHT_IDS = { [7302001] = true, [7302002] = true }
local DEFAULT_CHASSIS_LIGHT = 7302002
local PARACHUTE_SUB = 701   
local DEFAULT_PARACHUTE_RES = 703001  
local TAB_SUIT = 10
local TAB_CLOTHES = 3
local PAGE_AVATAR = 1
local PAGE_VEHICLE = 6
local PAGE_PARACHUTE = 5
local HALL_THEME_TYPE = 202
local SUBTYPE_DEFAULT_TAB = {
    [401] = 1, [402] = 2, [403] = 10, [404] = 4, [405] = 5, [407] = 14,
    [501] = 15, [504] = 15, [502] = 16, [505] = 16,
}
local HAT_SUBS = { [401] = true }
local HELMET_SUBS = { [502] = true, [505] = true }
local HEAD_SUBS = { [401] = true } -- [FIX VIP] Đã xóa 502 và 505 để tách biệt hoàn toàn Mũ Bảo Hiểm khỏi Tóc/Mũ Thời Trang
local BAG_SUBS = { [501] = true, [504] = true }
local FACE_SUBS = { [402] = true, [407] = true }
local BODY_SUBS = { [404] = true, [405] = true, [501] = true, [504] = true, [502] = true, [505] = true }
local GUN_SUB = { [101]=true, [102]=true, [103]=true, [104]=true, [105]=true, [106]=true, [107]=true }
local NET_OK = NetErrorCode_NONE or "ok"

local R = { insToRes = {}, resToIns = {}, byWeapon = {} }
local _matchApplied = false

_G.AddOutfitPersist = _G.AddOutfitPersist or { path = nil, dirty = false, scheduled = false, loaded = nil, lastWritten = nil, configVehicleSlots = nil, configWeapons = nil, configSlots = nil, lobbyVehicleSubType = nil, lobbyVehicleIns = nil, lobbyVehicleResID = nil, hallThemeResID = nil, hallThemeIns = nil, configChassisLight = nil, configChassisLightMap = nil }
local PERSIST = _G.AddOutfitPersist

F.persistMarkDirty = function() end

local PERF = {
    lobbySynced     = false,
    mappingsDirty   = true,
    desiredSkins    = nil,
    skinTarget      = {},
    matchActive     = false,
    lastBootstrapAt = 0,
    wearDoneThisMatch = false,  
}
local MATCH_TICK_SEC    = 3.0
local MATCH_MAX_SEC     = 45.0
local BOOTSTRAP_COOLDOWN = 2.0
local INJECT_RETRY_MAX  = 5
local INJECT_RETRY_SEC  = 3.0

function F.lobbyState()
    _G.AddOutfitLobbyState = _G.AddOutfitLobbyState or {
        wardrobeRefreshed = false,
        reapplyScheduled  = false,
        reapplyDone       = false,
        outfitResolved    = false,
        skinResolved      = false,
        cachedOutfit      = nil,
        cachedSkin        = nil,
        injectRefreshGen  = 0,
        lobbySynced       = false,
    }
    return _G.AddOutfitLobbyState
end

local LOBBY = setmetatable({}, {
    __index = function(_, k) return F.lobbyState()[k] end,
    __newindex = function(_, k, v) F.lobbyState()[k] = v end,
})

function F.invalidateLobbyResolved()
    LOBBY.outfitResolved = false
    LOBBY.skinResolved   = false
    LOBBY.cachedOutfit   = nil
    LOBBY.cachedSkin     = nil
end

function F.perfInvalidateLobby()
    LOBBY.lobbySynced   = false
    PERF.mappingsDirty = true
    PERF.desiredSkins  = nil
    for k in pairs(PERF.skinTarget) do PERF.skinTarget[k] = nil end
    F.invalidateLobbyResolved()
end

function F.cache()
    _G.AddOutfitEquippedCache = _G.AddOutfitEquippedCache or {
        outfitRes = nil, outfitIns = nil,
        hatRes = nil, hatIns = nil,
        maskRes = nil, maskIns = nil,
        glassRes = nil, glassIns = nil,
        tshirtRes = nil, tshirtIns = nil,
        pantsRes = nil, pantsIns = nil,
        shoesRes = nil, shoesIns = nil,
        bagRes = nil, bagIns = nil,
        helmetRes = nil, helmetIns = nil,
        weapons = {},
        vehicleSlots = {},  
        hallThemeRes = nil, hallThemeIns = nil,
        parachuteRes = nil, parachuteIns = nil,
        gliderRes = nil, gliderIns = nil,
        glovesRes = nil, glovesIns = nil,
    }
    return _G.AddOutfitEquippedCache
end

function F.cfg(resID)
    if not resID or not CDataTable or not CDataTable.GetTableData then return nil end
    return CDataTable.GetTableData("Item", resID)
end

function F.subType(c)
    return c and (c.ItemSubType or c.itemSubType) or nil
end

function F.wardrobeTab(resID)
    local c = F.cfg(resID)
    return c and tonumber(c.WardrobeTab) or 0
end

function F.depotResID(v)
    return v and tonumber(v.resID or v.res_id) or nil
end

function F.resToCustSlot(resID, st)
    resID, st = tonumber(resID), tonumber(st)
    if not resID or resID <= 0 then return nil end
    st = st or F.subType(F.cfg(resID))
    if st == HAT_SUB or HAT_SUBS[st] then return F.CUST_SLOT.HatEquipemtSlot end
    if st == OUTFIT_SUB then return F.CUST_SLOT.ClothesEquipemtSlot end
    if st == PANTS_SUB then return F.CUST_SLOT.PantsEquipemtSlot end
    if st == SHOES_SUB then return F.CUST_SLOT.ShoesEquipemtSlot end
    if st == MASK_SUB then return F.CUST_SLOT.FaceEquipemtSlot end
    if st == GLASS_SUB then return F.CUST_SLOT.GlassEquipemtSlot end
    if st == GLOVES_SUB then return F.CUST_SLOT.HandEffectEquipemtSlot end
    if BAG_SUBS[st] then return F.CUST_SLOT.BackpackEquipemtSlot end
    if HELMET_SUBS[st] then return F.CUST_SLOT.HelmetEquipemtSlot end
    if F.isParachuteRes(resID) or st == PARACHUTE_SUB then return F.CUST_SLOT.ParachuteEquipemtSlot end
    if F.isGlideRes(resID) or GLIDER_SUBS[st] then return F.CUST_SLOT.GlideEquipemtSlot end
    return nil
end

function F.isSuitRes(resID)
    if F.subType(F.cfg(resID)) ~= OUTFIT_SUB then return false end
    return F.wardrobeTab(resID) ~= TAB_CLOTHES
end

function F.isTshirtRes(resID)
    return F.subType(F.cfg(resID)) == OUTFIT_SUB and F.wardrobeTab(resID) == TAB_CLOTHES
end

function F.weaponIdFromSkin(resID)
    local m = CDataTable and CDataTable.GetTableData and CDataTable.GetTableData("WeaponSkinMapping", resID)
    if not m then return nil end
    return m.WeaponID or m.WeaponId
end

function F.isValidWeaponId(weaponID)
    weaponID = tonumber(weaponID)
    if not weaponID or weaponID <= 0 then return false end
    if weaponID == MELEE_ID then return true end
    return weaponID >= 101000 and weaponID < 108000
end

function F.isValidWeaponPersistEntry(weaponID, resID)
    weaponID, resID = tonumber(weaponID), tonumber(resID)
    if not F.isValidWeaponId(weaponID) or not resID or resID <= 0 then return false end
    if weaponID == resID then return false end
    if resID >= 1800000 and resID < 1810000 then return false end
    if resID >= 1900000 and resID < 2000000 then return false end
    if F.isInjectedRes(resID) then
        local wid = tonumber(F.weaponIdFromSkin(resID))
        return wid and wid == weaponID
    end
    local wid = tonumber(F.weaponIdFromSkin(resID))
    return wid and wid == weaponID
end

function F.sanitizeConfigWeapons(wmap)
    if type(wmap) ~= "table" then return {} end
    local clean = {}
    for wid, res in pairs(wmap) do
        wid, res = tonumber(wid), tonumber(res)
        if F.isValidWeaponPersistEntry(wid, res) then clean[wid] = res end
    end
    return clean
end

function F.indexWeaponSkin(resID, insID)
    resID, insID = tonumber(resID), tonumber(insID)
    if not resID or not insID then return end
    local c = F.cfg(resID)
    local st = F.subType(c)
    if not (GUN_SUB[st] or st == MELEE_ID) then return end
    local wid = F.weaponIdFromSkin(resID)
    wid = tonumber(wid)
    if not wid or wid <= 0 then return end
    R.byWeapon[wid] = R.byWeapon[wid] or {}
    R.byWeapon[wid][resID] = insID
end

function F.isInjectedIns(ins)
    return ins and R.insToRes[tonumber(ins)] ~= nil
end

function F.isInjectedRes(res)
    return res and R.resToIns[tonumber(res)] ~= nil
end

function F.isWeaponSkinRes(resID)
    resID = tonumber(resID)
    if not resID then return false end
    local st = F.subType(F.cfg(resID))
    return GUN_SUB[st] or st == MELEE_ID
end

function F.isWeaponSkinIns(insID)
    insID = tonumber(insID)
    if not insID then return false end
    local res = R.insToRes[insID]
    return res and F.isWeaponSkinRes(res)
end

function F.cleanArmoryPollution()
    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        if not Arm.rsp_list then return end
        if Arm.rsp_list.install_list then
            for wid, entry in pairs(Arm.rsp_list.install_list) do
                local ins = tonumber(entry and entry.skin_id)
                if ins and not F.isWeaponSkinIns(ins) then
                    Arm.rsp_list.install_list[wid] = nil
                end
            end
        end
        if Arm.rsp_list.skin_list then
            for wid, skins in pairs(Arm.rsp_list.skin_list) do
                if type(skins) == "table" then
                    for resID in pairs(skins) do
                        if not F.isWeaponSkinRes(tonumber(resID)) then
                            skins[resID] = nil
                        end
                    end
                end
            end
        end
    end)
end

function F.depotSubType(insID, resID)
    resID = tonumber(resID) or tonumber(R.insToRes[insID])
    local st = F.subType(F.cfg(resID))
    if st then return st end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    return d and tonumber(d.itemSubType)
end

function F.tryLocalWearByIns(insID)
    insID = tonumber(insID)
    if not insID then return false end
    if _G.LexusConfig and _G.LexusConfig.ModSkin == false then return false end -- Bỏ qua nếu tắt Mod Skin
    local resID = R.insToRes[insID]
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not resID and d then resID = tonumber(d.resID or d.res_id) end
    if not resID or resID <= 0 then return false end
    local st = F.depotSubType(insID, resID)

    local function mapLocal()
        if not R.insToRes[insID] then
            R.insToRes[insID] = resID
            R.resToIns[resID] = insID
        end
    end

    if st == GLOVES_SUB then mapLocal(); F.putOnGloves(insID) return true end
    F.clearItemExpire(d, insID, resID)
    F.ensureDepotItemValid(insID, resID)
    if F.isParachuteRes(resID) then mapLocal(); return F.putOnParachute(insID) end
    if F.isGlideRes(resID) or GLIDER_SUBS[st] then mapLocal(); return F.putOnGlider(insID) end

    if st == OUTFIT_SUB then
        mapLocal()
        if F.isSuitRes(resID) or F.wardrobeTab(resID) == TAB_SUIT then
            F.putOnOutfit(insID)
        else
            F.putOnRoleWear(insID)
        end
        return true
    end
    if st == HAT_SUB or HEAD_SUBS[st] then mapLocal(); F.putOnHat(insID) return true end
    if FACE_SUBS[st] then mapLocal(); F.putOnFaceAccessory(insID) return true end
    if BODY_SUBS[st] or HELMET_SUBS[st] then mapLocal(); F.putOnRoleWear(insID) return true end

    if not F.isInjectedIns(insID) then return false end
    if GUN_SUB[st] then
        local wid = F.weaponIdFromSkin(resID)
        if wid then F.equipWeaponSkin(wid, insID) end
        return true
    end
    if st == MELEE_ID then F.equipWeaponSkin(MELEE_ID, insID) return true end
    if F.isHallThemeRes(resID) and (F.isInjectedIns(insID) or F.isInjectedRes(resID)) then
        mapLocal()
        return F.putOnHallTheme(insID)
    end
    if F.isVehicleRes(resID) and (F.isInjectedIns(insID) or F.isInjectedRes(resID)) then
        mapLocal()
        return F.putOnVehicle(insID)
    end
    return false
end

function F.isHallThemeRes(resID)
    local c = F.cfg(tonumber(resID))
    if not c then return false end
    local t = c.ItemType or c.itemType
    return t == HALL_THEME_TYPE
end

function F.isResourcesReady(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return false end
    if not F.isInjectedRes(resID) then return true end
    local ready = false
    pcall(function()
        local PufferConst = require("client.slua.logic.download.puffer_const")
        local mgr = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.puffer_odpak_manager)
        if mgr and mgr.GetStateByItemID then
            local st = mgr:GetStateByItemID(resID)
            ready = st == PufferConst.ENUM_DownloadState.Done
        end
    end)
    return ready
end

function F.requestResourceDownload(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 or not F.isInjectedRes(resID) then return end
    if F.isResourcesReady(resID) then return end
    _G.AddOutfitDownloadQueued = _G.AddOutfitDownloadQueued or {}
    if _G.AddOutfitDownloadQueued[resID] then return end
    _G.AddOutfitDownloadQueued[resID] = true
    pcall(function()
        local PM = require("client.slua.logic.download.puffer.puffer_manager")
        local PufferConst = require("client.slua.logic.download.puffer_const")
        PM.Download(PufferConst.ENUM_DownloadType.ODPAK, { resID }, "AddOutfit", function()
            _G.AddOutfitDownloadQueued[resID] = nil
        end)
    end)
end

function F.ensureInjectedResources()
    for res in pairs(R.resToIns) do
        F.requestResourceDownload(tonumber(res))
    end
end

function F.restorePufferHooks()
    pcall(function()
        local mgr = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.puffer_odpak_manager)
        if mgr and _G.AddOutfitPufferOrig then
            mgr.GetStateByItemID = _G.AddOutfitPufferOrig
        end
    end)
    pcall(function()
        local PM = require("client.slua.logic.download.puffer.puffer_manager")
        if PM and _G.AddOutfitPufferGetStateOrig then
            PM.GetState = _G.AddOutfitPufferGetStateOrig
        end
    end)
    pcall(function()
        local VAC = require("GameLua.GameCore.Module.Vehicle.Component.VehicleAvatarComponent")
        local vacImpl = VAC and VAC.__inner_impl
        if vacImpl and _G.AddOutfitVehOrigAssets then
            vacImpl.LuaIsAssetsAlreadyAvailable = _G.AddOutfitVehOrigAssets
        end
    end)
end

function F.invalidateSocialWearCache()
    local s = _G.AddOutfitSocialState
    if s then
        s.wearPatchKey, s.snapshotKey, s.fullSnapshot, s.lastHandSkin = nil, nil, nil, nil
    end
end

function F.clearWeaponEquippedMark(weaponID)
    _G.AddOutfitWeaponEquipped = _G.AddOutfitWeaponEquipped or {}
    if weaponID then
        _G.AddOutfitWeaponEquipped[tonumber(weaponID)] = nil
    else
        for k in pairs(_G.AddOutfitWeaponEquipped) do _G.AddOutfitWeaponEquipped[k] = nil end
    end
end

function F.isWeaponVisuallyEquipped(weaponID, insID)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not weaponID or not insID then return false end
    return _G.AddOutfitWeaponEquipped and _G.AddOutfitWeaponEquipped[weaponID] == insID
end

function F.saveWeaponToCache(weaponID, resID, insID)
    F.clearWeaponEquippedMark(weaponID)
    weaponID, resID, insID = tonumber(weaponID), tonumber(resID), tonumber(insID)
    if not F.isValidWeaponPersistEntry(weaponID, resID) then return end
    local cch = F.cache()
    cch.weapons[weaponID] = { resID = resID, insID = insID or 0 }
    PERSIST.configWeapons = PERSIST.configWeapons or {}
    PERSIST.configWeapons[weaponID] = resID
    _G.AddOutfitLastAppliedSkin = {}
    _matchApplied = false
    F.perfInvalidateLobby()
    F.invalidateSocialWearCache()
    F.persistMarkDirty()
    F.log("ذاكرة سكن", weaponID, "→", resID)
end

function F.cacheWeaponSkinFromIns(weaponID, insID)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not weaponID or not insID or insID <= 0 then return end
    if F.isInjectedIns(insID) then
        F.saveWeaponToCache(weaponID, R.insToRes[insID], insID)
        return
    end
    pcall(function()
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        if d and d.resID and tonumber(d.resID) > 0 then
            F.saveWeaponToCache(weaponID, tonumber(d.resID), insID)
        end
    end)
end

function F.saveEquip(resID, insID)
    resID, insID = tonumber(resID), tonumber(insID)
    if not resID or not insID then return end
    local c = F.cfg(resID)
    local st = F.subType(c)
    local cch = F.cache()
    if st == OUTFIT_SUB then
        if F.wardrobeTab(resID) == TAB_CLOTHES then
            cch.tshirtRes, cch.tshirtIns = resID, insID
            _G.AddOutfitLastLobbyTshirtRes = resID
            F.persistRememberSlot("tshirt", resID)
        else
            cch.outfitRes, cch.outfitIns = resID, insID
            _G.AddOutfitLastLobbyOutfitRes = resID
            F.persistRememberSlot("outfit", resID)
            F.invalidateSocialWearCache()
        end
    elseif st == HAT_SUB then
        cch.hatRes, cch.hatIns = resID, insID
        _G.AddOutfitLastLobbyHatRes = resID
        F.persistRememberSlot("hat", resID)
    elseif st == MASK_SUB then
        cch.maskRes, cch.maskIns = resID, insID
        _G.AddOutfitLastLobbyMaskRes = resID
        F.persistRememberSlot("mask", resID)
    elseif st == GLASS_SUB then
        cch.glassRes, cch.glassIns = resID, insID
        _G.AddOutfitLastLobbyGlassRes = resID
        F.persistRememberSlot("glass", resID)
    elseif st == PANTS_SUB then
        cch.pantsRes, cch.pantsIns = resID, insID
        _G.AddOutfitLastLobbyPantsRes = resID
        F.persistRememberSlot("pants", resID)
    elseif st == SHOES_SUB then
        cch.shoesRes, cch.shoesIns = resID, insID
        _G.AddOutfitLastLobbyShoesRes = resID
        F.persistRememberSlot("shoes", resID)
    elseif BAG_SUBS[st] then
        cch.bagRes, cch.bagIns = resID, insID
        _G.AddOutfitLastLobbyBagRes = resID
        F.persistRememberSlot("bag", resID)
    elseif HELMET_SUBS[st] then
        cch.helmetRes, cch.helmetIns = resID, insID
        _G.AddOutfitLastLobbyHelmetRes = resID
        F.persistRememberSlot("helmet", resID)
    elseif st == PARACHUTE_SUB then
        cch.parachuteRes, cch.parachuteIns = resID, insID
        _G.AddOutfitLastLobbyParachuteRes = resID
        F.persistRememberSlot("parachute", resID)
    elseif F.isGlideRes(resID) then
        cch.gliderRes, cch.gliderIns = resID, insID
        _G.AddOutfitLastLobbyGliderRes = resID
        F.persistRememberSlot("glider", resID)
    elseif st == GLOVES_SUB then
        cch.glovesRes, cch.glovesIns = resID, insID
        _G.AddOutfitLastLobbyGlovesRes = resID
        F.persistRememberSlot("gloves", resID)
    elseif GUN_SUB[st] then
        local wid = F.weaponIdFromSkin(resID)
        if wid then F.saveWeaponToCache(wid, resID, insID) end
    elseif st == MELEE_ID then
        F.saveWeaponToCache(MELEE_ID, resID, insID)
    end
    _matchApplied = false
    F.perfInvalidateLobby()
    F.persistMarkDirty()
end

function F.findWornInsBySubType(st, filterFn)
    st = tonumber(st)
    if not st then return nil end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local AvatarData = require("client.logic.data.AvatarData")
    for _, ins in pairs(AvatarData.GetRoleWear()) do
        ins = tonumber(ins)
        if ins and ins > 0 then
            local d = wd:GetHallDepotItemDataByInsID(ins)
            if d and tonumber(d.itemSubType) == st then
                local res = tonumber(d.resID)
                if not filterFn or filterFn(res, d) then
                    return ins, res
                end
            end
        end
    end
    return nil
end

function F.syncHatCacheFromLobby()
    local cch = F.cache()
    pcall(function()
        local ins, res = F.findWornInsBySubType(HAT_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.hatRes, cch.hatIns = tonumber(res), ins
            return
        end
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
        local headIns = tonumber(bag and bag.head_show) or 0
        if headIns <= 0 then return end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetValidHallDepotItemDataByInsID(headIns) or wd:GetHallDepotItemDataByInsID(headIns)
        if not d or not d.resID or tonumber(d.resID) <= 0 then return end
        local st = tonumber(d.itemSubType or F.subType(F.cfg(d.resID)))
        if HEAD_SUBS[st] then
            cch.hatRes, cch.hatIns = tonumber(d.resID), headIns
        end
    end)
end

function F.syncFaceCacheFromLobby()
    local cch = F.cache()
    pcall(function()
        local ins, res = F.findWornInsBySubType(MASK_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.maskRes, cch.maskIns = tonumber(res), ins
            _G.AddOutfitLastLobbyMaskRes = tonumber(res)
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(GLASS_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.glassRes, cch.glassIns = tonumber(res), ins
            _G.AddOutfitLastLobbyGlassRes = tonumber(res)
        end
    end)
end

function F.syncBodyCacheFromLobby()
    local cch = F.cache()
    pcall(function()
        local ins, res = F.findWornInsBySubType(OUTFIT_SUB, function(r) return F.wardrobeTab(r) == TAB_CLOTHES end)
        if ins and res and tonumber(res) > 0 then
            cch.tshirtRes, cch.tshirtIns = tonumber(res), ins
            _G.AddOutfitLastLobbyTshirtRes = tonumber(res)
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(PANTS_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.pantsRes, cch.pantsIns = tonumber(res), ins
            _G.AddOutfitLastLobbyPantsRes = tonumber(res)
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(SHOES_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.shoesRes, cch.shoesIns = tonumber(res), ins
            _G.AddOutfitLastLobbyShoesRes = tonumber(res)
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(GLOVES_SUB)
        if ins and res and tonumber(res) > 0 then
            cch.glovesRes, cch.glovesIns = tonumber(res), ins
            _G.AddOutfitLastLobbyGlovesRes = tonumber(res)
        end
    end)
    pcall(function()
        for st in pairs(BAG_SUBS) do
            local ins, res = F.findWornInsBySubType(st)
            if ins and res and tonumber(res) > 0 then
                cch.bagRes, cch.bagIns = tonumber(res), ins
                _G.AddOutfitLastLobbyBagRes = tonumber(res)
                break
            end
        end
    end)
    pcall(function()
        for st in pairs(HELMET_SUBS) do
            local ins, res = F.findWornInsBySubType(st)
            if ins and res and tonumber(res) > 0 then
                cch.helmetRes, cch.helmetIns = tonumber(res), ins
                _G.AddOutfitLastLobbyHelmetRes = tonumber(res)
                break
            end
        end
    end)
    pcall(function()
        local ins, res = F.findWornInsBySubType(OUTFIT_SUB, function(r) return F.isSuitRes(r) end)
        if ins and res and tonumber(res) > 0 then
            cch.outfitRes, cch.outfitIns = tonumber(res), ins
            _G.AddOutfitLastLobbyOutfitRes = tonumber(res)
        end
    end)
end

function F.syncAirborneCacheFromLobby(saveToConfig)
    local cch = F.cache()
    local cfgPara = tonumber(PERSIST.configSlots and PERSIST.configSlots.parachute)
    local cfgGlide = tonumber(PERSIST.configSlots and PERSIST.configSlots.glider)
    local changed = false

    local function maybeSave(slotName, res)
        if not saveToConfig or not res or res <= 0 then return end
        if slotName == "parachute" and res == DEFAULT_PARACHUTE_RES
            and cfgPara and cfgPara > 0 and cfgPara ~= DEFAULT_PARACHUTE_RES then
            return
        end
        F.persistRememberSlot(slotName, res)
        changed = true
    end

    local function applyPara(res, ins)
        res, ins = tonumber(res), tonumber(ins)
        if not res or not ins or not F.isParachuteRes(res) then return end
        if cfgPara and cfgPara > 0 and not saveToConfig then
            if res == cfgPara then cch.parachuteIns = ins end
            return
        end
        if res == DEFAULT_PARACHUTE_RES and not saveToConfig then return end
        if cch.parachuteRes ~= res or cch.parachuteIns ~= ins then
            cch.parachuteRes, cch.parachuteIns = res, ins
            _G.AddOutfitLastLobbyParachuteRes = res
            maybeSave("parachute", res)
        end
    end

    local function applyGlide(res, ins)
        res, ins = tonumber(res), tonumber(ins)
        if not res or not ins or not F.isGlideRes(res) then return end
        if cfgGlide and cfgGlide > 0 and not saveToConfig then
            if res == cfgGlide then cch.gliderIns = ins end
            return
        end
        if cch.gliderRes ~= res or cch.gliderIns ~= ins then
            cch.gliderRes, cch.gliderIns = res, ins
            _G.AddOutfitLastLobbyGliderRes = res
            maybeSave("glider", res)
        end
    end

    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local paraIns = tonumber(fbd.GetParachute and fbd:GetParachute()) or 0
        if paraIns > 0 then
            local d = wd:GetValidHallDepotItemDataByInsID(paraIns) or wd:GetHallDepotItemDataByInsID(paraIns)
            applyPara(d and tonumber(d.resID), paraIns)
        end
        local glideIns = tonumber(fbd.GetAircraftOrGliding and fbd:GetAircraftOrGliding()) or 0
        if glideIns > 0 then
            local d = wd:GetValidHallDepotItemDataByInsID(glideIns) or wd:GetHallDepotItemDataByInsID(glideIns)
            applyGlide(d and tonumber(d.resID), glideIns)
        end
    end)
    pcall(function()
        for st in pairs(GLIDER_SUBS) do
            local ins, res = F.findWornInsBySubType(st)
            if ins and res then applyGlide(res, ins) break end
        end
        local ins, res = F.findWornInsBySubType(PARACHUTE_SUB)
        if ins and res then applyPara(res, ins) end
    end)
    if changed then F.persistMarkDirty() end
end

function F.syncWeaponCacheFromLobby(force)
    if LOBBY.lobbySynced and not force then return end
    LOBBY.lobbySynced = true
    PERF.mappingsDirty = true
    PERF.desiredSkins = nil
    for k in pairs(PERF.skinTarget) do PERF.skinTarget[k] = nil end
    local cch = F.cache()
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
        if bag and bag.weapon_skin_list then
            for weaponID, entry in pairs(bag.weapon_skin_list) do
                weaponID = tonumber(weaponID)
                local insID = tonumber(entry and (entry.skin_id or entry.skinId)) or 0
                if weaponID and weaponID > 0 and insID > 0 then
                    local res
                    if F.isInjectedIns(insID) then
                        res = tonumber(R.insToRes[insID])
                    else
                        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                        local d = wd:GetValidHallDepotItemDataByInsID(insID)
                            or wd:GetHallDepotItemDataByInsID(insID)
                        res = d and tonumber(d.resID)
                    end
                    if res and res > 0 and F.isValidWeaponPersistEntry(weaponID, res) then
                        cch.weapons[weaponID] = { resID = res, insID = insID }
                    end
                end
            end
        end
    end)
    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        if Arm.rsp_list and Arm.rsp_list.install_list then
            for weaponID, entry in pairs(Arm.rsp_list.install_list) do
                weaponID = tonumber(weaponID)
                local insID = tonumber(entry and entry.skin_id) or 0
                if weaponID and weaponID > 0 and insID > 0 then
                    local res
                    if F.isInjectedIns(insID) then
                        res = tonumber(R.insToRes[insID])
                    else
                        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                        local d = wd:GetValidHallDepotItemDataByInsID(insID)
                            or wd:GetHallDepotItemDataByInsID(insID)
                        res = d and tonumber(d.resID)
                    end
                    if res and res > 0 and F.isValidWeaponPersistEntry(weaponID, res) then
                        cch.weapons[weaponID] = { resID = res, insID = insID }
                    end
                end
            end
        end
    end)
    F.syncHatCacheFromLobby()
    F.syncFaceCacheFromLobby()
    F.syncBodyCacheFromLobby()
end

function F.getCachedWeaponSkin(weaponID)
    weaponID = tonumber(weaponID) or 0
    if weaponID <= 0 then return nil end
    F.syncWeaponCacheFromLobby()
    local w = F.cache().weapons[weaponID]
    if w and w.resID and w.resID > 0 then return w.resID end
    return nil
end

function F.getMatchWeaponSkin(weaponID)
    weaponID = tonumber(weaponID) or 0
    local fromCache = F.getCachedWeaponSkin(weaponID)
    if fromCache then return fromCache end
    if MATCH_CONFIG.weaponSkins then
        local fixed = tonumber(MATCH_CONFIG.weaponSkins[weaponID])
        if fixed and fixed > 0 then return fixed end
    end
    return nil
end

function F.removeRoleWearBySubType(st, filterFn)
    st = tonumber(st)
    if not st then return end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local AvatarData = require("client.logic.data.AvatarData")
    for _, ins in pairs(AvatarData.GetRoleWear()) do
        ins = tonumber(ins)
        if ins and ins > 0 then
            local d = wd:GetHallDepotItemDataByInsID(ins)
            if d and tonumber(d.itemSubType) == st then
                local res = tonumber(d.resID)
                if not filterFn or filterFn(res, d) then
                    AvatarData.RemoveRoleWearDataByValue(ins)
                end
            end
        end
    end
end

function F.syncFashionBagRolewear()
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        fbd:SaveRolewearToFashionBag(fbd:GetFashionBagUseIndex())
    end)
end

local _ticker
pcall(function() _ticker = require("common.time_ticker") end)
function F.later(sec, fn)
    if _G.SetTimer then pcall(_G.SetTimer, sec, fn) return end
    if _ticker and _ticker.AddTimer then pcall(_ticker.AddTimer, sec, fn) end
end

function F.getPC()
    if slua_GameFrontendHUD then
        local pc = slua_GameFrontendHUD:GetPlayerController()
        if slua.isValid(pc) then return pc end
    end
    local ok, gd = pcall(require, "GameLua.GameCore.Data.GameplayData")
    if ok and gd then
        local pc = gd.GetPlayerController()
        if slua.isValid(pc) then return pc end
    end
    return nil
end

function F.syncVehicleSlotsToDataMgr()
    local cch = F.cache()
    DataMgr.VehicleSlotList = DataMgr.VehicleSlotList or {}
    for subType, slots in pairs(cch.vehicleSlots or {}) do
        local arr = DataMgr.VehicleSlotList[subType]
        if not arr then arr = {}; DataMgr.VehicleSlotList[subType] = arr end
        for k in pairs(arr) do arr[k] = nil end
        for idx, e in pairs(slots or {}) do
            if e and tonumber(e.insID) and tonumber(e.insID) > 0 then
                arr[tonumber(idx)] = tonumber(e.insID)
            end
        end
    end
end

function F.mergeInjectedIntoVehicleSlotList(serverList)
    serverList = serverList or {}
    local cch = F.cache()
    for subType, slots in pairs(cch.vehicleSlots or {}) do
        subType = tonumber(subType)
        if subType and type(slots) == "table" then
            local arr = serverList[subType]
            if not arr then arr = {}; serverList[subType] = arr end
            for idx, e in pairs(slots) do
                idx = tonumber(idx)
                local insID = e and tonumber(e.insID)
                if idx and insID and insID > 0 and F.isInjectedIns(insID) then
                    arr[idx] = insID
                end
            end
        end
    end
    local cfg = PERSIST.configVehicleSlots
    if cfg then
        for subType, slotMap in pairs(cfg) do
            subType = tonumber(subType)
            if subType and type(slotMap) == "table" then
                local arr = serverList[subType]
                if not arr then arr = {}; serverList[subType] = arr end
                for idx, res in pairs(slotMap) do
                    idx, res = tonumber(idx), tonumber(res)
                    local ins = res and R.resToIns[res]
                    if idx and ins and F.isInjectedIns(ins) then
                        arr[idx] = ins
                    end
                end
            end
        end
    end
    return serverList
end

function F.applyVehicleSlotsFromConfigMap(slotMap)
    if not slotMap or not next(slotMap) then return false end
    local cch = F.cache()
    cch.vehicleSlots = cch.vehicleSlots or {}
    local any = false
    for subType, slots in pairs(slotMap) do
        subType = tonumber(subType)
        if subType then
            cch.vehicleSlots[subType] = cch.vehicleSlots[subType] or {}
            for idx, res in pairs(slots) do
                idx, res = tonumber(idx), tonumber(res)
                local ins = res and R.resToIns[res]
                if idx and ins then
                    cch.vehicleSlots[subType][idx] = { resID = res, insID = ins }
                    any = true
                end
            end
        end
    end
    return any
end

function F.notifyVehicleSlotUI()
    pcall(function()
        local WRH = require("client.network.Protocol.WardrobeNewHandler")
        WRH.on_depot_modify_combat_vehicle_rsp(0, DataMgr.VehicleSlotList or {})
    end)
end

function F.mergeInjectedVehicleSkinTable(serverTable)
    serverTable = serverTable or {}
    local cfg = PERSIST.configVehicleSlots
    if not cfg then return serverTable end
    for subType, slotMap in pairs(cfg) do
        subType = tonumber(subType)
        if subType and type(slotMap) == "table" then
            local res = tonumber(slotMap[1] or slotMap["1"])
            local ins = res and R.resToIns[res]
            if ins and F.isInjectedIns(ins) then
                serverTable[subType] = ins
            end
        end
    end
    local cch = F.cache()
    for subType, slots in pairs(cch.vehicleSlots or {}) do
        subType = tonumber(subType)
        local e = slots and (slots[1] or slots["1"])
        local insID = e and tonumber(e.insID)
        if subType and insID and insID > 0 and F.isInjectedIns(insID) then
            serverTable[subType] = insID
        end
    end
    return serverTable
end

function F.equipVehicleTypesFromConfig(slotMap)
    slotMap = slotMap or PERSIST.configVehicleSlots
    if not slotMap or not next(slotMap) then return false end
    DataMgr.vehicleSkinInsIDTable = DataMgr.vehicleSkinInsIDTable or {}
    local subTypes = {}
    for st in pairs(slotMap) do
        local n = tonumber(st)
        if n then subTypes[#subTypes + 1] = n end
    end
    table.sort(subTypes)
    local any, lobbyRes, lobbyIns = false, nil, nil
    for _, subType in ipairs(subTypes) do
        local slots = slotMap[subType] or slotMap[tostring(subType)]
        if type(slots) == "table" then
            local res = tonumber(slots[1] or slots["1"])
            local ins = res and R.resToIns[res]
            if ins and F.isInjectedIns(ins) then
                DataMgr.vehicleSkinInsIDTable[subType] = ins
                any = true
                if not lobbyIns then
                    lobbyRes, lobbyIns = res, ins
                end
            end
        end
    end
    if any then
        pcall(function()
            local TabSurveillance = require("client.slua.logic.wardrobe.tab_surveillance")
            TabSurveillance.VehicleChange()
        end)
    end
    return any, lobbyRes, lobbyIns
end

function F.applyLobbyVehicleDisplay(resID, insID, showVehicle)
    insID = tonumber(insID)
    resID = tonumber(resID)
    if not insID or insID <= 0 then return end
    _G.AddOutfitApplyingConfig = true
    pcall(function() DataMgr.vst_skin = insID end)
    pcall(function()
        local HallThemeUtils = require("client.logic.lobby.hall_theme_utils")
        HallThemeUtils.ProcPutOnVehicle({ res_id = resID, instid = insID }, showVehicle ~= false)
    end)
    pcall(F.applyVehicleSkinsToPC)
    _G.AddOutfitApplyingConfig = false
end

function F.setLobbyVehicleManual(subType, resID, insID)
    insID = tonumber(insID)
    resID = tonumber(resID)
    subType = tonumber(subType)
    if not insID then return end
    if F.isChassisLightId(resID) or subType == CHASSIS_LIGHT_SUB then return end
    if resID and not F.isVehicleRes(resID) then return end
    if not F.isInjectedIns(insID) and not F.isVehicleRes(resID) then return end
    if not resID then resID = R.insToRes[insID] end
    if not subType and resID then subType = tonumber(F.vehicleSubType(resID)) end
    _G.AddOutfitLobbyVeh = _G.AddOutfitLobbyVeh or {}
    _G.AddOutfitLobbyVeh.manual = true
    _G.AddOutfitLobbyVeh.subType = subType
    _G.AddOutfitLobbyVeh.resID = resID
    _G.AddOutfitLobbyVeh.insID = insID
    PERSIST.lobbyVehicleSubType = subType
    PERSIST.lobbyVehicleIns = insID
    PERSIST.lobbyVehicleResID = resID
    F.persistMarkDirty()
end

function F.resolveLobbyVehicle(slotMap)
    slotMap = slotMap or PERSIST.configVehicleSlots
    local L = _G.AddOutfitLobbyVeh or {}
    local st = tonumber(PERSIST.lobbyVehicleSubType) or tonumber(L.subType)
    local res = tonumber(PERSIST.lobbyVehicleResID) or tonumber(L.resID)
    if res and res > 0 then
        local ins = R.resToIns[res]
        if ins then
            if not st then st = tonumber(F.vehicleSubType(res)) end
            return res, ins, st
        end
    end
    local ins = tonumber(PERSIST.lobbyVehicleIns) or tonumber(L.insID)
    if ins and F.isInjectedIns(ins) then
        res = R.insToRes[ins] or res
        if not st and res then st = tonumber(F.vehicleSubType(res)) end
        return res, ins, st
    end
    if st and slotMap then
        local slots = slotMap[st] or slotMap[tostring(st)]
        local res = slots and tonumber(slots[1] or slots["1"])
        ins = res and R.resToIns[res]
        if ins then return res, ins, st end
    end
    local subTypes = {}
    for s in pairs(slotMap or {}) do
        local n = tonumber(s)
        if n then subTypes[#subTypes + 1] = n end
    end
    table.sort(subTypes)
    if subTypes[1] then
        st = subTypes[1]
        local slots = slotMap[st] or slotMap[tostring(st)]
        local res = slots and tonumber(slots[1] or slots["1"])
        ins = res and R.resToIns[res]
        if ins then return res, ins, st end
    end
    return nil, nil, nil
end

function F.syncLobbyVehicleResFromIns()
    if PERSIST.lobbyVehicleResID and PERSIST.lobbyVehicleResID > 0 then return end
    local ins = tonumber(PERSIST.lobbyVehicleIns)
    if ins and R.insToRes[ins] then
        PERSIST.lobbyVehicleResID = R.insToRes[ins]
        F.persistMarkDirty()
    end
end

function F.hasExplicitLobbyVehicle()
    local res = tonumber(PERSIST.lobbyVehicleResID)
    local st = tonumber(PERSIST.lobbyVehicleSubType)
    if F.isChassisLightId(res) or st == CHASSIS_LIGHT_SUB then return false end
    if res and res > 0 and not F.isVehicleRes(res) then return false end
    if res and res > 0 then return true end
    if (tonumber(PERSIST.lobbyVehicleIns) or 0) > 0 then return true end
    local L = _G.AddOutfitLobbyVeh
    if L and L.manual and ((tonumber(L.resID) or 0) > 0 or (tonumber(L.insID) or 0) > 0) then return true end
    return false
end

function F.shouldApplyLobbyFromConfig(silent)
    if not F.hasExplicitLobbyVehicle() then return false end
    local _, lobbyIns = F.resolveLobbyVehicle(PERSIST.configVehicleSlots)
    if not lobbyIns then return false end
    local cur = tonumber(DataMgr.vst_skin)
    if cur == lobbyIns then return false end
    return true
end

function F.reapplyVehicleSlotsFromConfig(silent)
    local slotMap = PERSIST.configVehicleSlots
    if not slotMap or not next(slotMap) then return false end
    if not F.applyVehicleSlotsFromConfigMap(slotMap) then return false end
    F.syncVehicleSlotsToDataMgr()
    F.notifyVehicleSlotUI()
    F.equipVehicleTypesFromConfig(slotMap)
    if F.shouldApplyLobbyFromConfig(silent) then
        local lobbyRes, lobbyIns = F.resolveLobbyVehicle(slotMap)
        if lobbyIns then
            F.applyLobbyVehicleDisplay(lobbyRes, lobbyIns, not silent)
        elseif not silent then
            pcall(F.applyVehicleSkinsToPC)
            F.perfInvalidateLobby()
        end
    end
    return true
end

function F.applyHallThemeDisplay(resID, insID)
    insID = tonumber(insID)
    resID = tonumber(resID)
    if not insID or not resID then return false end
    if not F.isInjectedIns(insID) then return false end
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return false
    end
    _G.AddOutfitApplyingTheme = true
    pcall(function()
        local HT = require("client.logic.lobby.hall_theme_utils")
        HT.ProcPutOnHallTheme({ res_id = resID, instid = insID }, nil)
    end)
    _G.AddOutfitApplyingTheme = false
    local cch = F.cache()
    cch.hallThemeRes, cch.hallThemeIns = resID, insID
    return true
end

function F.setHallThemeManual(resID, insID)
    insID = tonumber(insID)
    resID = tonumber(resID)
    if not insID or not F.isInjectedIns(insID) then return end
    if not resID then resID = R.insToRes[insID] end
    _G.AddOutfitLobbyTheme = _G.AddOutfitLobbyTheme or {}
    _G.AddOutfitLobbyTheme.manual = true
    _G.AddOutfitLobbyTheme.resID = resID
    _G.AddOutfitLobbyTheme.insID = insID
    PERSIST.hallThemeResID = resID
    PERSIST.hallThemeIns = insID
    local cch = F.cache()
    cch.hallThemeRes, cch.hallThemeIns = resID, insID
    F.persistMarkDirty()
end

function F.resolveHallTheme()
    local L = _G.AddOutfitLobbyTheme or {}
    local res = tonumber(PERSIST.hallThemeResID) or tonumber(L.resID)
    if res and R.resToIns[res] then return res, R.resToIns[res] end
    local ins = tonumber(PERSIST.hallThemeIns) or tonumber(L.insID)
    if ins and F.isInjectedIns(ins) then return R.insToRes[ins], ins end
    return nil, nil
end

function F.shouldApplyHallThemeFromConfig(silent)
    local _, ins = F.resolveHallTheme()
    if not ins then return false end
    local cur = nil
    pcall(function()
        local HT = require("client.logic.lobby.hall_theme_utils")
        cur = tonumber(HT.GetThemeInstId())
    end)
    if cur == ins then return false end
    if _G.AddOutfitLobbyTheme and _G.AddOutfitLobbyTheme.manual then return true end
    if silent and cur and cur > 0 and F.isInjectedIns(cur) then return false end
    return true
end

function F.putOnHallTheme(insID)
    insID = tonumber(insID)
    if not insID or not F.isInjectedIns(insID) then return false end
    local resID = R.insToRes[insID]
    if F.applyHallThemeDisplay(resID, insID) then
        F.setHallThemeManual(resID, insID)
        return true
    end
    return false
end

function F.reapplyHallThemeFromConfig(silent)
    if not F.shouldApplyHallThemeFromConfig(silent) then return false end
    local res, ins = F.resolveHallTheme()
    if not res or not ins then return false end
    return F.applyHallThemeDisplay(res, ins)
end

function F.syncVehicleCacheFromDataMgr()
    local cch = F.cache()
    cch.vehicleSlots = cch.vehicleSlots or {}
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    for subType, slots in pairs(DataMgr.VehicleSlotList or {}) do
        subType = tonumber(subType)
        if subType and type(slots) == "table" then
            cch.vehicleSlots[subType] = cch.vehicleSlots[subType] or {}
            for idx, insID in pairs(slots) do
                idx, insID = tonumber(idx), tonumber(insID)
                if idx and insID and insID > 0 then
                    local res = R.insToRes[insID]
                    if not res then
                        pcall(function()
                            local d = wd:GetHallDepotItemDataByInsID(insID)
                            res = d and tonumber(d.resID)
                        end)
                    end
                    if res and res > 0 then
                        cch.vehicleSlots[subType][idx] = { resID = res, insID = insID }
                    end
                end
            end
        end
    end
end

function F.vehicleSubType(resID)
    local c = F.cfg(resID)
    return c and (c.ItemSubType or c.itemSubType)
end

function F.modifyInjectedVehicleSlot(insID, slotIndex, equip)
    insID = tonumber(insID)
    slotIndex = tonumber(slotIndex)
    if not insID or not slotIndex then return false end
    local resID = R.insToRes[insID]
    if not resID and insID >= INS_BASE then
        pcall(function()
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            local d = wd:GetHallDepotItemDataByInsID(insID)
            resID = d and tonumber(d.resID or d.res_id)
        end)
    end
    if not resID then return false end
    local st = F.vehicleSubType(resID)
    if not st or tonumber(st) < 900 then return false end
    local cch = F.cache()
    cch.vehicleSlots = cch.vehicleSlots or {}
    cch.vehicleSlots[st] = cch.vehicleSlots[st] or {}
    if equip then
        for _, slots in pairs(cch.vehicleSlots) do
            for i, e in pairs(slots) do
                if e and tonumber(e.insID) == insID then slots[i] = nil end
            end
        end
        cch.vehicleSlots[st][slotIndex] = { resID = resID, insID = insID }
        PERSIST.configVehicleSlots = PERSIST.configVehicleSlots or {}
        PERSIST.configVehicleSlots[st] = PERSIST.configVehicleSlots[st] or {}
        PERSIST.configVehicleSlots[st][slotIndex] = resID
    else
        local e = cch.vehicleSlots[st][slotIndex]
        if e and tonumber(e.insID) == insID then
            cch.vehicleSlots[st][slotIndex] = nil
            if PERSIST.configVehicleSlots and PERSIST.configVehicleSlots[st] then
                PERSIST.configVehicleSlots[st][slotIndex] = nil
            end
        end
    end
    F.syncVehicleSlotsToDataMgr()
    if equip and slotIndex == 1 then
        DataMgr.vehicleSkinInsIDTable = DataMgr.vehicleSkinInsIDTable or {}
        DataMgr.vehicleSkinInsIDTable[st] = insID
        pcall(function()
            local TabSurveillance = require("client.slua.logic.wardrobe.tab_surveillance")
            TabSurveillance.VehicleChange()
        end)
    end
    F.persistMarkDirty()
    F.notifyVehicleSlotUI()
    return true
end

function F.buildVstInBattleFromSlots()
    local vst = {}
    local function insToRes(insID)
        insID = tonumber(insID)
        if not insID or insID <= 0 then return nil end
        local res = R.insToRes[insID]
        if res and res > 0 then return res end
        pcall(function()
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            local d = wd:GetHallDepotItemDataByInsID(insID)
            res = d and tonumber(d.resID)
        end)
        if res and res > 0 then return res end
        if insID >= 1000000 and F.cfg(insID) then return insID end
        return nil
    end
    local function fillFromSlots(subType, slots)
        subType = tonumber(subType)
        if not subType or type(slots) ~= "table" then return end
        local resList = {}
        for idx = 1, 8 do
            local val = slots[idx] or slots[tostring(idx)]
            local res = insToRes(val)
            if not res and type(val) == "table" then
                res = tonumber(val.resID or val.res_id)
            end
            if res and res > 0 then resList[#resList + 1] = res end
        end
        if #resList > 0 then vst[subType] = resList end
    end
    for subType, slots in pairs(DataMgr.VehicleSlotList or {}) do
        fillFromSlots(subType, slots)
    end
    if not next(vst) then
        local cch = F.cache()
        for subType, slots in pairs(cch.vehicleSlots or {}) do
            local resList = {}
            for idx = 1, 8 do
                local e = slots[idx]
                local res = e and tonumber(e.resID)
                if res and res > 0 then resList[#resList + 1] = res end
            end
            if #resList > 0 then vst[tonumber(subType)] = resList end
        end
    end
    if not next(vst) then
        local bySub = {}
        for res, _ in pairs(R.resToIns) do
            res = tonumber(res)
            local c = F.cfg(res)
            local st = c and tonumber(F.subType(c))
            if res and st and st >= 900 then
                bySub[st] = bySub[st] or {}
                bySub[st][#bySub[st] + 1] = res
            end
        end
        for st, list in pairs(bySub) do
            table.sort(list)
            vst[st] = list
        end
    end
    return vst
end

function F.isVehicleSkinAllowed(skinId)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    if F.isInjectedRes(skinId) then return true end
    for _, list in pairs(F.buildVstInBattleFromSlots()) do
        for _, res in ipairs(list) do
            if tonumber(res) == skinId then return true end
        end
    end
    if R.resToIns[skinId] then
        local c = F.cfg(skinId)
        local st = F.subType(c)
        if st and tonumber(st) >= 900 then return true end
    end
    return false
end

function F.isSkinInVehiclePCList(skinId)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    local pc = F.getPC()
    if not slua.isValid(pc) or not pc.VehicleAvatarSkinList then return false end
    local UAvatarUtils = import("AvatarUtils")
    local shape = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
    if shape and shape >= 0 then
        local entry = pc.VehicleAvatarSkinList:Get(shape)
        if entry and entry.SkinList then
            for _, id in pairs(entry.SkinList) do
                if tonumber(id) == skinId then return true end
            end
        end
    end
    return false
end

function F.shouldHandleVehicleSkinClick(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return false end
    return F.isVehicleSkinAllowed(resID) or F.isSkinInVehiclePCList(resID)
end

function F.getMatchVehicle()
    local found = nil
    pcall(function()
        local subs = SubsystemMgr:Get("VehicleControlUISubSystem")
        if subs and subs.GetVehicleUserComponent then
            local uuc = subs:GetVehicleUserComponent()
            if slua.isValid(uuc) and slua.isValid(uuc.Vehicle) then found = uuc.Vehicle end
        end
    end)
    if slua.isValid(found) then return found end
    local pc = F.getPC()
    if slua.isValid(pc) and pc.GetPlayerCharacterSafety then
        local char = pc:GetPlayerCharacterSafety()
        if slua.isValid(char) then
            if char.GetCurrentVehicle then
                local v = char:GetCurrentVehicle()
                if slua.isValid(v) then return v end
            end
            if char.CurrentVehicle and slua.isValid(char.CurrentVehicle) then
                return char.CurrentVehicle
            end
        end
    end
    return nil
end

function F.applyClientVehicleSkin(skinId, vehicle, pc)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    pc = pc or F.getPC()
    vehicle = vehicle or F.getMatchVehicle()
    if not slua.isValid(vehicle) then return false end

    local UAvatarUtils = import("AvatarUtils")
    pcall(function()
        if slua.isValid(pc) then
            pc.ShowVehicleSkin = skinId
            local shapeType = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
            if shapeType and shapeType >= 0 and pc.VehicleAvatarList then
                pc.VehicleAvatarList:Add(shapeType, skinId)
            end
        end
    end)

    local applied = false
    local av = nil
    pcall(function()
        if vehicle.GetAvatarComponent then av = vehicle:GetAvatarComponent() end
        if not slua.isValid(av) then av = vehicle.VehicleAvatarComponent_BP end
    end)

    if slua.isValid(av) then
        pcall(function() if av.bIsLobbyAvatar ~= nil then av.bIsLobbyAvatar = false end end)
        pcall(function() if av.CanChangeAvatar ~= nil then av.CanChangeAvatar = true end end)
        pcall(function()
            if slua.isValid(pc) and av.SetVehicleNetAvatarData then
                av:SetVehicleNetAvatarData(pc)
            end
        end)
        pcall(function()
            if av.ChangeItemAvatar then
                av:ChangeItemAvatar(skinId, false)
                applied = true
            elseif av.PreChangeVehicleAvatar then
                av:PreChangeVehicleAvatar(skinId)
                applied = true
            end
        end)
        pcall(function()
            if av.PostChangeItemAvatar then av:PostChangeItemAvatar(false) end
        end)
    end

    pcall(function()
        local battleCls = import("VehicleAvatarComponentBattleBase")
        local battleAv = vehicle:GetComponentByClass(battleCls)
        if slua.isValid(battleAv) then
            if battleAv.ChangeVehicleAvatar then
                battleAv:ChangeVehicleAvatar(skinId, false)
                applied = true
            end
            pcall(function()
                local VehiclePlateLicenseUtil = require("GameLua.Activity.Commercialize.GamePlay.Vehicle.VehiclePlateLicenseUtil")
                local uid = pc and pc.PlayerUID or 0
                local bTire = VehiclePlateLicenseUtil.NeedOpenHighTire(tonumber(uid), skinId)
                if battleAv.PreChangeHighTireLight then
                    battleAv:PreChangeHighTireLight(skinId, bTire)
                end
            end)
        end
    end)

    pcall(function()
        if vehicle.ChangeVehicleAvatar and slua.isValid(pc) then
            vehicle:ChangeVehicleAvatar(pc)
            applied = true
        end
    end)

    pcall(function() if vehicle.ForceNetUpdate then vehicle:ForceNetUpdate() end end)
    pcall(function() if slua.isValid(pc) and pc.ForceNetUpdate then pc:ForceNetUpdate() end end)
    return applied
end

function F.getVehicleSkinIds()
    local out, seen = {}, {}
    local function add(res)
        res = tonumber(res)
        if res and res > 0 and not seen[res] then
            seen[res] = true
            out[#out + 1] = res
        end
    end
    for _, list in pairs(F.buildVstInBattleFromSlots()) do
        for _, res in ipairs(list) do add(res) end
    end
    for res in pairs(R.resToIns) do
        local c = F.cfg(tonumber(res))
        local st = c and tonumber(F.subType(c))
        if st and st >= 900 then add(res) end
    end
    return out
end

function F.buildVehVst(skinIds)
    local bySub = {}
    for _, skinId in ipairs(skinIds or {}) do
        local subType = 961
        local ok, c = pcall(function() return CDataTable.GetTableData("Item", skinId) end)
        if ok and c and c.ItemSubType then subType = c.ItemSubType end
        bySub[subType] = bySub[subType] or {}
        bySub[subType][#bySub[subType] + 1] = skinId
    end
    return bySub
end

function F.directInjectVehicleSkinList(pc, skinIds)
    if not slua.isValid(pc) or not pc.VehicleAvatarSkinList then return end
    local UAvatarUtils = import("AvatarUtils")
    for _, skinId in ipairs(skinIds or {}) do
        local shapeType = nil
        pcall(function() shapeType = UAvatarUtils.GetVehicleShapeBySkinID(skinId) end)
        if shapeType and shapeType >= 0 then
            pcall(function() pc.VehicleAvatarList:Add(shapeType, skinId) end)
            local entry = pc.VehicleAvatarSkinList:Get(shapeType)
            if entry and entry.SkinList then
                pcall(function() entry.SkinList:Add(skinId) end)
            end
        end
    end
end

function F.mergeVstIntoPlayerInfo(playerInfo)
    if not playerInfo then return end
    F.syncVehicleCacheFromDataMgr()
    local vst = F.buildVehVst(F.getVehicleSkinIds())
    if not next(vst) then return end
    playerInfo.vst_in_battle = playerInfo.vst_in_battle or {}
    for subType, list in pairs(vst) do
        playerInfo.vst_in_battle[subType] = list
    end
    local first
    for _, list in pairs(vst) do first = list[1]; break end
    if first and first > 0 then playerInfo.vst_skin = first end
end

function F.applyVehicleSkinsToPC(pc)
    -- [BẢO VỆ XE ĐỒNG ĐỘI] Từ chối ghi đè ID xe ảo vào bộ nhớ nhân vật nếu công tắc tắt!
    if not _G.LexusConfig.ModSkin then return false end
    
    pc = pc or F.getPC()
    if not slua.isValid(pc) then return false end
    local skinIds = F.getVehicleSkinIds()
    if #skinIds == 0 then return false end
    local vst = F.buildVehVst(skinIds)
    local avatarList, avatarSkinList = {}, {}
    for _, skinList in pairs(vst) do
        local itemArray = {}
        for _, resid in ipairs(skinList) do
            if resid and resid > 0 then
                itemArray[#itemArray + 1] = { ItemTableID = resid, Count = 1 }
                avatarList[#avatarList + 1] = { ItemTableID = resid, Count = 1 }
            end
        end
        if #itemArray > 0 then
            avatarSkinList[#avatarSkinList + 1] = { Items = itemArray }
        end
    end
    pcall(function() pc.bEnableFuzzyAvatarOnClient = false end)
    pcall(function() pc.ShowVehicleSkin = skinIds[1] end)
    if #avatarList > 0 then
        pcall(function()
            pc.InitialVehicleAvatarList = avatarList
            pc:InitVehicleAvatarList()
        end)
    end
    if #avatarSkinList > 0 then
        pcall(function()
            pc.InitialVehicleAvatarSkinList = avatarSkinList
            pc:InitVehicleAvatarSkinList()
        end)
    end
    F.directInjectVehicleSkinList(pc, skinIds)
    return true
end

function F.serverChangeVehicleAvatar(skinId, pc)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    pc = pc or F.getPC()
    if not slua.isValid(pc) then return false end

    F.applyVehicleSkinsToPC(pc)

    pcall(function()
        pc.ShowVehicleSkin = skinId
        local UAvatarUtils = import("AvatarUtils")
        local shapeType = UAvatarUtils.GetVehicleShapeBySkinID(skinId)
        if shapeType and shapeType >= 0 and pc.VehicleAvatarList then
            pc.VehicleAvatarList:Add(shapeType, skinId)
        end
        F.directInjectVehicleSkinList(pc, { skinId })
    end)

    local ok = false
    pcall(function()
        if pc.ServerChangeVehicleAvatar then
            pc:ServerChangeVehicleAvatar(skinId)
            ok = true
        end
    end)

    pcall(function()
        if pc.PlayerState and slua.isValid(pc.PlayerState) then
            pc.PlayerState.nVst_skin = skinId
        end
    end)

    pcall(function() pc:ForceNetUpdate() end)
    return ok
end

_G.AddOutfitVehSel = _G.AddOutfitVehSel or { override = nil, overrideVehicle = nil, byShape = {} }
local VEHSEL = _G.AddOutfitVehSel
_G.AddOutfitLobbyVeh = _G.AddOutfitLobbyVeh or { manual = false, subType = nil, resID = nil, insID = nil }
local _vehTickLastApply = 0
local VEH_SWITCH_EFFECT_ID = 7303001

function F.prepVehicleSwitchEffect(av, vehicle)
    if not slua.isValid(av) then return end
    if not F.isInRealMatch() then
        pcall(function() av.curSwitchEffectId = 0 end)
        return
    end
    pcall(function()
        av.curSwitchEffectId = VEH_SWITCH_EFFECT_ID
        local defaultId = 0
        pcall(function() defaultId = tonumber(av:GetDefaultAvatarID()) or 0 end)
        local curId = 0
        if slua.isValid(vehicle) then
            pcall(function() curId = tonumber(vehicle.GetAvatarId and vehicle:GetAvatarId()) or 0 end)
            if curId <= 0 then
                pcall(function() curId = tonumber(vehicle.ClientUsedAvatarID) or 0 end)
            end
        end
        if curId <= 0 then curId = defaultId end
        if not av.lastEquipedAvatarId or av.lastEquipedAvatarId <= 0 then
            av.lastEquipedAvatarId = curId > 0 and curId or defaultId
        end
    end)
end

function F.isParachuteRes(resID)
    return F.subType(F.cfg(tonumber(resID))) == PARACHUTE_SUB
end

function F.isGlideRes(resID)
    resID = tonumber(resID)
    if not resID then return false end
    local st = F.subType(F.cfg(resID))
    if GLIDER_SUBS[st] then return true end
    local ok, r = pcall(function()
        local MDH = require("client.logic.avatar.ModelDisplayTypeHelper")
        if MDH.IsGlideByItemID and MDH.IsGlideByItemID(resID) then return true end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        return wd.IsGlideType(st)
    end)
    return ok and r == true
end

function F.isVehicleRes(resID)
    resID = tonumber(resID)
    if not resID or F.isChassisLightId(resID) then return false end
    local st = tonumber(F.subType(F.cfg(resID)))
    return st and st >= 900 and st < 7000 and st ~= CHASSIS_LIGHT_SUB
end

function F.ensureInjectedItemAlive(entity, resID, insID)
    entity = entity or F.getEntity()
    insID = tonumber(insID) or (resID and R.resToIns[tonumber(resID)])
    resID = tonumber(resID) or (insID and R.insToRes[insID])
    if not entity or not insID then return end
    pcall(function()
        local d = entity:GetDataByInsID(insID)
        if d then
            d.expire_ts = 0
            d.expireTS = 0
            d.valid_hours = 0
        end
    end)
end

function F.sanitizeAllInjectedExpire()
    local entity = F.getEntity()
    if not entity then return end
    for res, ins in pairs(R.resToIns) do
        F.ensureInjectedItemAlive(entity, res, ins)
    end
end

function F.putOnVehicle(insID)
    insID = tonumber(insID)
    if not insID then return false end
    local resID = R.insToRes[insID]
    if not resID or not F.isVehicleRes(resID) then return false end
    F.ensureInjectedItemAlive(nil, resID, insID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return false
    end
    local item = {
        res_id = resID, resID = resID,
        instid = insID, ins_id = insID, insID = insID,
        expire_ts = 0, expireTS = 0, count = 1,
    }
    local WRH = require("client.network.Protocol.WardRobeHandler")
    WRH.on_depot_put_on_rsp(NET_OK, item, nil, 1, insID, 0)
    F.setLobbyVehicleManual(F.vehicleSubType(resID), resID, insID)
    pcall(function()
        local TabSurveillance = require("client.slua.logic.wardrobe.tab_surveillance")
        TabSurveillance.VehicleChange()
    end)
    pcall(function()
        if EventSystem and EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_ITEM_LIST then
            EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST)
        end
    end)
    return true
end

function F.isChassisLightId(id)
    return CHASSIS_LIGHT_IDS[tonumber(id)] == true
end

function F.getDesiredChassisLight(vehicleSkinId)
    vehicleSkinId = tonumber(vehicleSkinId)
    local map = PERSIST.configChassisLightMap
    if vehicleSkinId and map and map[vehicleSkinId] then
        local v = tonumber(map[vehicleSkinId])
        if F.isChassisLightId(v) then return v end
    end
    local def = tonumber(PERSIST.configChassisLight) or DEFAULT_CHASSIS_LIGHT
    return F.isChassisLightId(def) and def or DEFAULT_CHASSIS_LIGHT
end

function F.saveChassisLight(vehicleSkinId, lightId)
    vehicleSkinId = tonumber(vehicleSkinId)
    lightId = tonumber(lightId)
    if not F.isChassisLightId(lightId) then return end
    PERSIST.configChassisLightMap = PERSIST.configChassisLightMap or {}
    if vehicleSkinId and vehicleSkinId > 0 then
        PERSIST.configChassisLightMap[vehicleSkinId] = lightId
    else
        PERSIST.configChassisLight = lightId
    end
    F.requestResourceDownload(lightId)
    F.persistMarkDirty()
end

function F.getVehicleLicenseComp(vehicle)
    if not slua.isValid(vehicle) then return nil end
    local lic = nil
    pcall(function()
        if vehicle.GetLicenseComponent then lic = vehicle:GetLicenseComponent() end
    end)
    if slua.isValid(lic) then return lic end
    pcall(function() lic = vehicle.BP_Lobby_VehicleLicenseComponent end)
    if slua.isValid(lic) then return lic end
    pcall(function()
        local cls = import("VehicleLicenseNumberComponent")
        lic = vehicle:GetComponentByClass(cls)
    end)
    return slua.isValid(lic) and lic or nil
end

function F.applyVehicleChassisLight(vehicle, skinId, lightId)
    -- [FIX VIP] Nếu tắt Mod Skin thì bỏ qua không load đèn gầm
    if _G.LexusConfig and _G.LexusConfig.ModSkin == false then return false end 
    
    skinId = tonumber(skinId)
    lightId = tonumber(lightId) or F.getDesiredChassisLight(skinId)
    if not F.isChassisLightId(lightId) then return false end
    if not slua.isValid(vehicle) then return false end
    if skinId and skinId > 0 then
        F.requestResourceDownload(skinId)
    end
    F.requestResourceDownload(lightId)
    local applied = false
    pcall(function()
        if vehicle.SetChassisLightShowData then
            vehicle:SetChassisLightShowData(lightId)
            applied = true
        end
    end)
    local lic = F.getVehicleLicenseComp(vehicle)
    if not slua.isValid(lic) then return applied end
    pcall(function()
        local vid = skinId
        if not vid or vid <= 0 then
            pcall(function()
                if vehicle.GetAvatarId then vid = tonumber(vehicle:GetAvatarId()) end
            end)
        end
        if not vid or vid <= 0 then
            pcall(function() vid = tonumber(lic.LicensePlate and lic.LicensePlate.ItemID) end)
        end
        if vid and vid > 0 then
            lic.curVehicleAvatarId = vid
            if lic.ChangeNetData_ItemID then
                lic:ChangeNetData_ItemID(vid)
            elseif lic.LicensePlate then
                lic.LicensePlate.ItemID = vid
            end
        end
        if lic.LicensePlate then
            lic.LicensePlate.ChassisLightId = lightId
        end
        if lic.SetChassisLightData and vid and vid > 0 then
            lic:SetChassisLightData(vid, lightId)
        elseif lic.PreChangeChassisLight then
            lic:PreChangeChassisLight()
        end
        applied = true
    end)
    return applied
end

function F.scheduleChassisLightApply(vehicle, skinId)
    skinId = tonumber(skinId)
    local vref = slua.isValid(vehicle) and vehicle or nil
    local function try()
        local v = slua.isValid(vref) and vref or F.getCurrentVehicleForSkin()
        if slua.isValid(v) then
            F.applyVehicleChassisLight(v, skinId)
        end
    end
    F.later(0.4, try)
    F.later(1.1, try)
end

function F.getVehicleShape(vehicle)
    if not slua.isValid(vehicle) then return nil end
    local shape = vehicle.VehicleShapeType
    if shape and tonumber(shape) >= 0 then return tonumber(shape) end
    pcall(function()
        local UAvatarUtils = import("AvatarUtils")
        local defId = vehicle.AvatarDefaultCfg and vehicle.AvatarDefaultCfg.TypeSpecificID
        if defId and tonumber(defId) > 0 then
            shape = UAvatarUtils.GetVehicleShapeBySkinID(tonumber(defId))
        end
    end)
    return shape and tonumber(shape) >= 0 and tonumber(shape) or nil
end

function F.getDesiredVehicleSkinForShape(shape)
    shape = tonumber(shape)
    if not shape or shape < 0 then return nil end
    F.syncVehicleCacheFromDataMgr()
    local UAvatarUtils = import("AvatarUtils")
    local vst = F.buildVstInBattleFromSlots()
    for _, list in pairs(vst) do
        local skin = list and tonumber(list[1])
        if skin and skin > 0 then
            local s = UAvatarUtils.GetVehicleShapeBySkinID(skin)
            if s == shape then return skin end
        end
    end
    local pc = F.getPC()
    if slua.isValid(pc) and pc.VehicleAvatarList then
        local skin = tonumber(pc.VehicleAvatarList:Get(shape))
        if skin and skin > 0 then return skin end
    end
    return nil
end

function F.getVehicleAvatarComp(vehicle)
    if not slua.isValid(vehicle) then return nil end
    local av = nil
    pcall(function() av = vehicle.VehicleAvatar end)
    if slua.isValid(av) then return av end
    pcall(function() if vehicle.GetAvatarComponent then av = vehicle:GetAvatarComponent() end end)
    if slua.isValid(av) then return av end
    pcall(function() av = vehicle.VehicleAvatarComponent_BP end)
    if slua.isValid(av) then return av end
    return nil
end

function F.getCurrentVehicleForSkin()
    local char = F.getLocalChar()
    if char and slua.isValid(char) then
        local v = nil
        pcall(function() v = char.CurrentVehicle end)
        if slua.isValid(v) then return v end
    end
    return F.getMatchVehicle()
end

function F.forceVehicleAvatar(skinId, vehicle)
    -- [CHỐT CHẶN 100%] Từ chối mọi lệnh load Skin Xe nếu công tắc tắt
    if not _G.LexusConfig.ModSkin then return false end
    
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end
    if not F.isResourcesReady(skinId) then
        F.requestResourceDownload(skinId)
        return false
    end
    vehicle = slua.isValid(vehicle) and vehicle or F.getCurrentVehicleForSkin()
    if not slua.isValid(vehicle) then return false end
    local av = F.getVehicleAvatarComp(vehicle)
    if not slua.isValid(av) then return false end
    local applied = false
    F.prepVehicleSwitchEffect(av, vehicle)
    pcall(function() if av.CanChangeAvatar ~= nil then av.CanChangeAvatar = true end end)
    pcall(function()
        av:ChangeItemAvatar(skinId, true)
        applied = true
        _G.CurrentEquipVehicleID = skinId
    end)
    if applied then F.scheduleChassisLightApply(vehicle, skinId) end
    return applied
end

function F.vehicleAvatarTemper()
    local vehicle = F.getCurrentVehicleForSkin()
    if not slua.isValid(vehicle) then return end
    local av = F.getVehicleAvatarComp(vehicle)
    if not slua.isValid(av) then return end

    local defaultId = 0
    pcall(function() defaultId = tonumber(av:GetDefaultAvatarID()) or 0 end)
    if defaultId <= 0 then return end

    local shape = nil
    pcall(function() shape = tonumber(import("AvatarUtils").GetVehicleShapeBySkinID(defaultId)) end)

    local skinId = nil
    if VEHSEL.override and slua.isValid(VEHSEL.overrideVehicle) and VEHSEL.overrideVehicle == vehicle then
        skinId = VEHSEL.override
    end
    if not skinId and shape then skinId = VEHSEL.byShape[shape] end
    if not skinId then skinId = F.getDesiredVehicleSkinForShape(shape) end
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 or skinId == defaultId then return end

    local cur = 0
    pcall(function() cur = tonumber(vehicle.GetAvatarId and vehicle:GetAvatarId()) or 0 end)
    if cur <= 0 then
        pcall(function() cur = tonumber(vehicle.GetVehicleSkinItemID and vehicle:GetVehicleSkinItemID()) or 0 end)
    end
    if cur == skinId then return end

    F.forceVehicleAvatar(skinId, vehicle)
end

function F.vehicleSkinTick()
    -- [FIX VIP] Nếu đã tắt Mod Skin thì chặn luôn vòng lặp ép xe và mặt nạ
    if not _G.LexusConfig.ModSkin then return end

    F.vehicleAvatarTemper()
    
    -- [FIX VIP] Ép hiển thị Kính & Mặt Nạ liên tục mỗi 1 giây (Bất chấp việc nhặt mũ bảo hiểm)
    pcall(function()
        local char = F.getLocalChar()
        if char then F.matchApplyFaceWear(char) end
    end)

    local now = os.clock()
    if now - _vehTickLastApply < 5.0 then return end
    _vehTickLastApply = now
    F.applyVehicleSkinsToPC()
end

function F.startVehicleSkinTicker()
    pcall(function()
        if not _ticker then return end
        if _G.AddOutfitVehTickerId then return end
        if _ticker.AddTimerLoop then
            _G.AddOutfitVehTickerId = _ticker.AddTimerLoop(2.5, function()
                local fn = _G.AddOutfit and _G.AddOutfit.vehicleSkinTick
                if fn then pcall(fn) end
            end, -1, 2.5)
        end
    end)
end

function F.matchApplyVehicleSkin(skinId)
    skinId = tonumber(skinId)
    if not skinId or skinId <= 0 then return false end

    local vehicle = F.getCurrentVehicleForSkin()

    VEHSEL.override = skinId
    VEHSEL.overrideVehicle = slua.isValid(vehicle) and vehicle or nil

    pcall(function()
        local UAvatarUtils = import("AvatarUtils")
        local shape = tonumber(UAvatarUtils.GetVehicleShapeBySkinID(skinId))
        if shape and shape >= 0 then VEHSEL.byShape[shape] = skinId end
        local av = F.getVehicleAvatarComp(vehicle)
        if slua.isValid(av) then
            local defaultId = tonumber(av:GetDefaultAvatarID()) or 0
            if defaultId > 0 then
                local defShape = tonumber(UAvatarUtils.GetVehicleShapeBySkinID(defaultId))
                if defShape and defShape >= 0 then VEHSEL.byShape[defShape] = skinId end
            end
        end
    end)

    F.applyVehicleSkinsToPC(F.getPC())
    local ok = F.forceVehicleAvatar(skinId, vehicle)
    F.startVehicleSkinTicker()
    return ok
end

function F.autoApplyVehicleSkinOnEnter(vehicle)
    -- [FIX VIP] Chặn không cho tự đổi skin khi bấm nút "Lái xe / Lên xe"
    if not _G.LexusConfig.ModSkin then return end
    
    if not slua.isValid(vehicle) then return end
    F.syncVehicleCacheFromDataMgr()
    F.applyVehicleSkinsToPC(F.getPC())
    F.startVehicleSkinTicker()
    F.later(0.35, function() pcall(F.vehicleAvatarTemper) end)
    F.later(0.9, function() pcall(F.vehicleAvatarTemper) end)
    F.later(0.5, function()
        local skinId = nil
        pcall(function() skinId = tonumber(vehicle.GetAvatarId and vehicle:GetAvatarId()) end)
        F.scheduleChassisLightApply(vehicle, skinId)
    end)
end

local function GetOutfitConfigPaths(fileName)
    local paths = {
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Paks/puffer_temp/" .. fileName,
        "ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "../../ShadowTrackerExtra/Saved/Paks/" .. fileName
    }
    pcall(function()
        if os and os.getenv then
            local homeDir = os.getenv("HOME")
            if homeDir and homeDir ~= "" then
                table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName)
            end
        end
    end)
    return paths
end

local CONFIG_PATHS = GetOutfitConfigPaths("RLFLYv13_outfit.json")

local PERSIST_SLOTS = {
    { "outfit", "outfitRes", "outfitIns", "AddOutfitLastLobbyOutfitRes" },
    { "tshirt", "tshirtRes", "tshirtIns", "AddOutfitLastLobbyTshirtRes" },
    { "pants",  "pantsRes",  "pantsIns",  "AddOutfitLastLobbyPantsRes"  },
    { "shoes",  "shoesRes",  "shoesIns",  "AddOutfitLastLobbyShoesRes"  },
    { "hat",    "hatRes",    "hatIns",    "AddOutfitLastLobbyHatRes"    },
    { "mask",   "maskRes",   "maskIns",   "AddOutfitLastLobbyMaskRes"   },
    { "glass",  "glassRes",  "glassIns",  "AddOutfitLastLobbyGlassRes"  },
    { "bag",    "bagRes",    "bagIns",    "AddOutfitLastLobbyBagRes"    },
    { "helmet", "helmetRes", "helmetIns", "AddOutfitLastLobbyHelmetRes" },
    { "parachute", "parachuteRes", "parachuteIns", "AddOutfitLastLobbyParachuteRes" },
    { "glider", "gliderRes", "gliderIns", "AddOutfitLastLobbyGliderRes" },
    { "gloves", "glovesRes", "glovesIns", "AddOutfitLastLobbyGlovesRes" },
}

function F.isPersistableWearRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return false end
    if F.isInjectedRes(resID) then return true end
    if F.isParachuteRes(resID) or F.isGlideRes(resID) then return true end
    if PERSIST.configSlots then
        for _, v in pairs(PERSIST.configSlots) do
            if tonumber(v) == resID then return true end
        end
    end
    return false
end

function F.persistRememberSlot(slotName, resID)
    slotName = slotName and tostring(slotName)
    resID = tonumber(resID)
    if not slotName or not resID or resID <= 0 then return end
    PERSIST.configSlots = PERSIST.configSlots or {}
    PERSIST.configSlots[slotName] = resID
end

function F.persistForgetSlot(slotName)
    if PERSIST.configSlots and slotName then
        PERSIST.configSlots[tostring(slotName)] = nil
    end
end

function F.persistLoadSlotsFromSaved(saved)
    if type(saved) ~= "table" then return end
    PERSIST.configSlots = PERSIST.configSlots or {}
    for _, s in ipairs(PERSIST_SLOTS) do
        local res = tonumber(saved[s[1]])
        if res and res > 0 then PERSIST.configSlots[s[1]] = res end
    end
    F.applyPersistSlotsToCache()
end

function F.resolveInsForRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return nil end
    if R.resToIns[resID] then return R.resToIns[resID] end
    local ins
    pcall(function()
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local list = wd.GetHallDepotItemListByResID and wd:GetHallDepotItemListByResID(resID)
        if list then
            for _, v in pairs(list) do
                local id = tonumber(v.insID or v.instid or v.ins_id)
                if id and id > 0 then ins = id break end
            end
        end
        if not ins then
            local d = wd.GetValidHallDepotItemDataByInsID and wd:GetValidHallDepotItemDataByInsID(resID)
            if not d and wd.GetHallDepotItemDataByResID then
                d = wd:GetHallDepotItemDataByResID(resID)
            end
            if d then ins = tonumber(d.insID or d.instid or d.ins_id) end
        end
    end)
    return ins
end

function F.applyPersistSlotsToCache()
    if not PERSIST.configSlots then return end
    local cch = F.cache()
    for _, s in ipairs(PERSIST_SLOTS) do
        local slotName, cacheResKey, cacheInsKey, globalKey = s[1], s[2], s[3], s[4]
        local res = tonumber(PERSIST.configSlots[slotName])
        if res and res > 0 then
            cch[cacheResKey] = res
            _G[globalKey] = res
            local ins = F.resolveInsForRes(res)
            if ins and ins > 0 then cch[cacheInsKey] = ins end
        end
    end
end

function F.getDesiredGliderRes()
    F.applyPersistSlotsToCache()
    local r = tonumber(PERSIST.configSlots and PERSIST.configSlots.glider)
    if r and r > 0 then return r end
    F.syncAirborneCacheFromLobby()
    return F.getDesiredWear("gliderRes", "gliderRes", "AddOutfitLastLobbyGliderRes")
end

function F.getDesiredParachuteRes()
    F.applyPersistSlotsToCache()
    local r = tonumber(PERSIST.configSlots and PERSIST.configSlots.parachute)
    if r and r > 0 then return r end
    F.syncAirborneCacheFromLobby()
    return F.getDesiredWear("parachuteRes", "parachuteRes", "AddOutfitLastLobbyParachuteRes")
end

function F.getAvatarComp2(char)
    if not char or not slua.isValid(char) then return nil end
    local comp
    pcall(function()
        if char.getAvatarComponent2 then
            comp = char:getAvatarComponent2()
        end
        if (not comp or not slua.isValid(comp)) and char.AvatarComponent2 then
            comp = char.AvatarComponent2
        end
        if (not comp or not slua.isValid(comp)) and char.CharacterAvatarComp2_BP then
            comp = char.CharacterAvatarComp2_BP
        end
    end)
    return comp
end

function F.isCharacterAirborne(char)
    if not char or not slua.isValid(char) then return false end
    local ok, r = pcall(function()
        local EParachuteState = import("EParachuteState")
        local st = char.ParachuteState
        return st and st ~= EParachuteState.PS_None
    end)
    return ok and r == true
end

function F.reapplyWeaponsFromConfig()
    local wmap = F.sanitizeConfigWeapons(PERSIST.configWeapons)
    local dropped = false
    for k in pairs(PERSIST.configWeapons or {}) do
        if not wmap[tonumber(k) or k] then dropped = true break end
    end
    PERSIST.configWeapons = wmap
    if dropped then F.persistMarkDirty() end
    if not next(wmap) then return false end
    local cch = F.cache()
    local any = false
    for wid, res in pairs(wmap) do
        wid, res = tonumber(wid), tonumber(res)
        local ins = res and R.resToIns[res]
        if wid and ins and F.isInjectedIns(ins) then
            cch.weapons[wid] = { resID = res, insID = ins }
            if F.equipWeaponSkin(wid, ins) then
                any = true
            else
                F.syncWeaponArmorySilent(wid, ins)
            end
        end
    end
    return any
end

function F.persistEncode()
    local cch = F.cache()
    local parts = {}
    for _, s in ipairs(PERSIST_SLOTS) do
        local res = tonumber(PERSIST.configSlots and PERSIST.configSlots[s[1]])
            or tonumber(cch[s[2]])
        if res and res > 0 and F.isPersistableWearRes(res) then
            parts[#parts + 1] = string.format('  "%s": %d', s[1], res)
        end
    end
    local wparts = {}
    local wmap = {}
    for wid, res in pairs(F.sanitizeConfigWeapons(PERSIST.configWeapons)) do
        wmap[wid] = res
    end
    for wid, w in pairs(cch.weapons or {}) do
        local res = w and tonumber(w.resID)
        wid = tonumber(wid)
        if F.isValidWeaponPersistEntry(wid, res) then wmap[wid] = res end
    end
    for wid, res in pairs(wmap) do
        wparts[#wparts + 1] = string.format('    "%d": %d', wid, res)
    end
    table.sort(wparts)
    parts[#parts + 1] = '  "weapons": {\n' .. table.concat(wparts, ",\n") .. "\n  }"
    local vparts = {}
    local function appendVehicleSlots(src)
        for subType, slots in pairs(src or {}) do
            local sparts = {}
            if type(slots) == "table" then
                for idx, val in pairs(slots) do
                    local res = type(val) == "table" and tonumber(val.resID) or tonumber(val)
                    if res and res > 0 then
                        sparts[#sparts + 1] = string.format('      "%d": %d', tonumber(idx), res)
                    end
                end
            end
            table.sort(sparts)
            if #sparts > 0 then
                vparts[#vparts + 1] = string.format('    "%d": {\n%s\n    }', tonumber(subType), table.concat(sparts, ",\n"))
            end
        end
    end
    local hasCacheSlots = false
    for _ in pairs(cch.vehicleSlots or {}) do hasCacheSlots = true; break end
    if hasCacheSlots then
        appendVehicleSlots(cch.vehicleSlots)
    elseif PERSIST.configVehicleSlots then
        appendVehicleSlots(PERSIST.configVehicleSlots)
    end
    local mparts = {}
    if DataMgr and DataMgr.MotionSlotList then
        for i, ins in ipairs(DataMgr.MotionSlotList) do
            ins = tonumber(ins)
            if ins and ins > 0 and F.isInjectedIns(ins) then
                local res = R.insToRes[ins]
                if res then mparts[#mparts+1] = string.format('      "%d": %d', i, res) end
            end
        end
    end
    if #mparts > 0 then
        parts[#parts + 1] = '  "motions": {\n' .. table.concat(mparts, ",\n") .. "\n  }"
    end
    if PERSIST.lobbyVehicleSubType and PERSIST.lobbyVehicleSubType > 0
        and PERSIST.lobbyVehicleSubType ~= CHASSIS_LIGHT_SUB
        and not F.isChassisLightId(PERSIST.lobbyVehicleResID)
        and F.isVehicleRes(PERSIST.lobbyVehicleResID) then
        parts[#parts + 1] = string.format('  "lobbyVehicleSubType": %d', PERSIST.lobbyVehicleSubType)
    end
    if PERSIST.lobbyVehicleResID and PERSIST.lobbyVehicleResID > 0
        and F.isVehicleRes(PERSIST.lobbyVehicleResID) then
        parts[#parts + 1] = string.format('  "lobbyVehicleResID": %d', PERSIST.lobbyVehicleResID)
    end
    if PERSIST.lobbyVehicleIns and PERSIST.lobbyVehicleIns > 0
        and F.isVehicleRes(PERSIST.lobbyVehicleResID or R.insToRes[PERSIST.lobbyVehicleIns]) then
        parts[#parts + 1] = string.format('  "lobbyVehicleIns": %d', PERSIST.lobbyVehicleIns)
    end
    local hres = tonumber(cch.hallThemeRes) or tonumber(PERSIST.hallThemeResID)
    if hres and hres > 0 and F.isInjectedRes(hres) then
        parts[#parts + 1] = string.format('  "hallTheme": %d', hres)
    end
    local cl = tonumber(PERSIST.configChassisLight)
    if F.isChassisLightId(cl) then
        parts[#parts + 1] = string.format('  "chassisLight": %d', cl)
    end
    local cmap = PERSIST.configChassisLightMap
    if cmap and next(cmap) then
        local cparts = {}
        for vid, lid in pairs(cmap) do
            vid, lid = tonumber(vid), tonumber(lid)
            if vid and vid > 0 and F.isChassisLightId(lid) then
                cparts[#cparts + 1] = string.format('    "%d": %d', vid, lid)
            end
        end
        table.sort(cparts)
        if #cparts > 0 then
            parts[#parts + 1] = '  "chassisLightMap": {\n' .. table.concat(cparts, ",\n") .. "\n  }"
        end
    end
    return "{\n" .. table.concat(parts, ",\n") .. "\n}\n"
end

function F.persistWrite(txt)
    if not (io and io.open) then return false end
    if PERSIST.path then
        local f
        pcall(function() f = io.open(PERSIST.path, "w") end)
        if f then f:write(txt) f:close() return true end
        PERSIST.path = nil
    end
    for _, p in ipairs(CONFIG_PATHS) do
        local f
        pcall(function() f = io.open(p, "w") end)
        if not f then
            pcall(function()
                local dir = p:match("^(.*)/[^/]+$")
                if dir and os and os.execute then os.execute('mkdir -p "' .. dir .. '"') end
            end)
            pcall(function() f = io.open(p, "w") end)
        end
        if f then
            f:write(txt) f:close()
            PERSIST.path = p
            return true
        end
    end
    return false
end

function F.persistFlush()
    if not PERSIST.dirty then return end
    PERSIST.dirty = false
    pcall(function()
        local txt = F.persistEncode()
        if txt == PERSIST.lastWritten then return end
        if F.persistWrite(txt) then
            PERSIST.lastWritten = txt
        end
    end)
end

F.persistMarkDirty = function()
    PERSIST.dirty = true
    if PERSIST.scheduled then return end
    PERSIST.scheduled = true
    F.later(2.0, function()
        PERSIST.scheduled = false
        F.persistFlush()
    end)
end

function F.persistParse(txt)
    if not txt or #txt == 0 then return nil end
    local out = { weapons = {}, vehicleSlots = {} }
    local parsed = false
    pcall(function()
        local t = json and json.decode and json.decode(txt)
        if type(t) == "table" then
            for k, v in pairs(t) do
                if k == "weapons" and type(v) == "table" then
                    for wk, wv in pairs(v) do
                        local wid, res = tonumber(wk), tonumber(wv)
                        if F.isValidWeaponPersistEntry(wid, res) then out.weapons[wid] = res end
                    end
                elseif k == "vehicleSlots" and type(v) == "table" then
                    for stk, slotMap in pairs(v) do
                        local st = tonumber(stk)
                        if st then
                            out.vehicleSlots[st] = out.vehicleSlots[st] or {}
                            for idxStr, res in pairs(slotMap) do
                                local idx, r = tonumber(idxStr), tonumber(res)
                                if idx and r and r > 0 then out.vehicleSlots[st][idx] = r end
                            end
                        end
                    end
                elseif k == "motions" and type(v) == "table" then
                    out.motions = {}
                    for mk, mv in pairs(v) do
                        local slot = tonumber(mk)
                        local res = tonumber(mv)
                        if slot and res and res > 0 then out.motions[slot] = res end
                    end
                else
                    local n = tonumber(v)
                    if n and n > 0 then out[k] = n end
                end
            end
            parsed = true
        end
    end)
    if not parsed then
        for k, v in txt:gmatch('"([%w_]+)"%s*:%s*(%d+)') do
            local n = tonumber(v)
            if n and n > 0 then
                local wid = tonumber(k)
                if wid and F.isValidWeaponPersistEntry(wid, n) then
                    out.weapons[wid] = n
                elseif not wid then
                    out[k] = n
                end
            end
        end
    end
    return out
end

function F.persistLoadFromDisk()
    if not (io and io.open) then return end
    pcall(function()
        for _, p in ipairs(CONFIG_PATHS) do
            local f
            pcall(function() f = io.open(p, "r") end)
            if f then
                local txt = f:read("*a")
                f:close()
                PERSIST.path = p
                PERSIST.lastWritten = txt
                PERSIST.loaded = F.persistParse(txt)
                F.persistLoadSlotsFromSaved(PERSIST.loaded)
                if PERSIST.loaded and PERSIST.loaded.vehicleSlots then
                    PERSIST.configVehicleSlots = PERSIST.loaded.vehicleSlots
                end
                if PERSIST.loaded and PERSIST.loaded.weapons then
                    local raw = PERSIST.loaded.weapons
                    PERSIST.configWeapons = F.sanitizeConfigWeapons(raw)
                    if next(raw) and not next(PERSIST.configWeapons) then
                        F.persistMarkDirty()
                    elseif next(raw) then
                        for wid, res in pairs(raw) do
                            if not F.isValidWeaponPersistEntry(tonumber(wid), tonumber(res)) then
                                F.persistMarkDirty()
                                break
                            end
                        end
                    end
                end
                PERSIST.lobbyVehicleSubType = tonumber(PERSIST.loaded and PERSIST.loaded.lobbyVehicleSubType)
                PERSIST.lobbyVehicleResID = tonumber(PERSIST.loaded and PERSIST.loaded.lobbyVehicleResID)
                PERSIST.lobbyVehicleIns = tonumber(PERSIST.loaded and PERSIST.loaded.lobbyVehicleIns)
                if PERSIST.lobbyVehicleSubType or PERSIST.lobbyVehicleIns or PERSIST.lobbyVehicleResID then
                    if F.isChassisLightId(PERSIST.lobbyVehicleResID)
                        or PERSIST.lobbyVehicleSubType == CHASSIS_LIGHT_SUB
                        or not F.isVehicleRes(PERSIST.lobbyVehicleResID) then
                        PERSIST.lobbyVehicleSubType = nil
                        PERSIST.lobbyVehicleResID = nil
                        PERSIST.lobbyVehicleIns = nil
                    else
                        _G.AddOutfitLobbyVeh = _G.AddOutfitLobbyVeh or {}
                        _G.AddOutfitLobbyVeh.manual = true
                        _G.AddOutfitLobbyVeh.subType = PERSIST.lobbyVehicleSubType
                        _G.AddOutfitLobbyVeh.resID = PERSIST.lobbyVehicleResID
                        _G.AddOutfitLobbyVeh.insID = PERSIST.lobbyVehicleIns
                    end
                end
                PERSIST.hallThemeResID = tonumber(PERSIST.loaded and PERSIST.loaded.hallTheme)
                PERSIST.hallThemeIns = nil
                if PERSIST.hallThemeResID then
                    _G.AddOutfitLobbyTheme = _G.AddOutfitLobbyTheme or {}
                    _G.AddOutfitLobbyTheme.manual = true
                    _G.AddOutfitLobbyTheme.resID = PERSIST.hallThemeResID
                end
                PERSIST.configChassisLight = tonumber(PERSIST.loaded and PERSIST.loaded.chassisLight)
                if PERSIST.loaded and PERSIST.loaded.chassisLightMap then
                    PERSIST.configChassisLightMap = PERSIST.loaded.chassisLightMap
                end
                return
            end
        end
    end)
end

function F.persistApplyLoaded()
    local saved = PERSIST.loaded
    if not saved then return end
    PERSIST.loaded = nil
    local cch = F.cache()
    local any = false
    for _, s in ipairs(PERSIST_SLOTS) do
        local res = tonumber(saved[s[1]]) or tonumber(PERSIST.configSlots and PERSIST.configSlots[s[1]])
        if res and res > 0 and not cch[s[2]] then
            local ins = R.resToIns[res]
            if ins then
                cch[s[2]], cch[s[3]] = res, ins
                _G[s[4]] = res
                any = true
            end
        end
    end
    PERSIST.configWeapons = F.sanitizeConfigWeapons(saved.weapons or PERSIST.configWeapons)
    if saved.weapons and F.reapplyWeaponsFromConfig() then
        any = true
    end
    if saved.vehicleSlots then
        PERSIST.configVehicleSlots = saved.vehicleSlots
        if F.reapplyVehicleSlotsFromConfig(true) then
            any = true
        end
    end
    if saved.hallTheme then
        PERSIST.hallThemeResID = tonumber(saved.hallTheme)
        if PERSIST.hallThemeResID and F.reapplyHallThemeFromConfig(true) then
            any = true
        end
    end
    if saved.chassisLight then
        PERSIST.configChassisLight = tonumber(saved.chassisLight)
    end
    if saved.chassisLightMap then
        PERSIST.configChassisLightMap = saved.chassisLightMap
    end
    
    if saved.motions then
        PERSIST.configMotions = saved.motions
        DataMgr.MotionSlotList = DataMgr.MotionSlotList or {}
        for slot, res in pairs(saved.motions) do
            local ins = R.resToIns[res]
            if ins then DataMgr.MotionSlotList[slot] = ins end
        end
        if EventSystem and EVENTTYPE_MOTION and EVENTID_MOTION_UPDATE_SLOT_LIST then
            EventSystem:postEvent(EVENTTYPE_MOTION, EVENTID_MOTION_UPDATE_SLOT_LIST)
        end
    end
    if any then
        _matchApplied = false
        F.perfInvalidateLobby()
    end
end

function F.getEntity()
    local ok, dc = pcall(require, "client.slua.logic.wardrobe.logic_wardrobe_data_center")
    if not ok or not dc then return nil end
    local ok2, e = pcall(dc.GetWardrobeData)
    return ok2 and e or nil
end

function F.firstInsForRes(entity, resID)
    local arr = entity.ResIDToIndexArrayMap and entity.ResIDToIndexArrayMap[resID]
    if not arr then return nil end
    for _, idx in pairs(arr) do
        local d = entity._data[idx]
        if d and d.count and d.count > 0 then return d.insID end
    end
    return nil
end

function F.injectOne(entity, resID, insID)
    local ownedIns = F.firstInsForRes(entity, resID)
    if ownedIns then
        F.ensureInjectedItemAlive(entity, resID, ownedIns)
        R.resToIns[resID] = ownedIns
        R.insToRes[ownedIns] = resID
        F.indexWeaponSkin(resID, ownedIns)
        return true
    end
    local row = {
        instid = insID,
        res_id = resID,
        count = 1,
        lock_cnt = 0,
        isnew = 0,
        valid_hours = 0,
        expire_ts = 0,
    }
    entity:AddData(row)
    pcall(function()
        if entity.LoadConfigForData and CDataTable and CDataTable.GetTableData then
            local idx = entity._DataCount
            if idx and entity._data[idx] then
                entity:LoadConfigForData(entity._data[idx], CDataTable.GetTableData)
            end
        end
    end)
    R.insToRes[insID] = resID
    R.resToIns[resID] = insID
    F.indexWeaponSkin(resID, insID)
    return true
end

function F.reviveExpiredOwned(entity)
    entity = entity or F.getEntity()
    if not entity or not entity.bInit or not entity._data then return end
    local now = 0
    pcall(function()
        local TimeUtil = require("client.common.time_util")
        now = tonumber(TimeUtil.GetServerTimeInSec()) or 0
    end)
    if now <= 0 then return end
    _G.AddOutfitRevived = _G.AddOutfitRevived or {}
    local n = 0
    for i = 1, (entity._DataCount or #entity._data) do
        local d = entity._data[i]
        if d then
            local exp = tonumber(d.expire_ts or d.expireTS) or 0
            local res = tonumber(d.res_id or d.resID)
            local ins = tonumber(d.instid or d.insID)
            if exp > 0 and exp <= now and res and ins and (tonumber(d.count) or 0) > 0 then
                d.expire_ts = 0
                if d.expireTS ~= nil then d.expireTS = 0 end
                if d.valid_hours ~= nil then d.valid_hours = 0 end
                _G.AddOutfitRevived[res] = ins
                n = n + 1
            end
        end
    end
end

function F.mergeRevivedIntoMaps()
    for res, ins in pairs(_G.AddOutfitRevived or {}) do
        if not R.resToIns[res] then
            R.resToIns[res] = ins
            R.insToRes[ins] = res
            F.indexWeaponSkin(res, ins)
        end
    end
end

function F.injectArmory(resID, insID)
    local wid = F.weaponIdFromSkin(resID)
    if not wid then return end
    local Arm = require("client.logic.armory.logic_armory")
    Arm.rsp_list = Arm.rsp_list or { skin_list = {}, install_list = {} }
    Arm.rsp_list.skin_list = Arm.rsp_list.skin_list or {}
    Arm.rsp_list.install_list = Arm.rsp_list.install_list or {}
    if not Arm.rsp_list.skin_list[wid] then Arm.rsp_list.skin_list[wid] = {} end
    Arm.rsp_list.skin_list[wid][resID] = { is_open = 1 }
    Arm.WardrobeInsList = Arm.WardrobeInsList or {}
    Arm.WardrobeInsList[resID] = insID
end

function F.mergeInjectedArmorySkins()
    for _, skins in pairs(R.byWeapon) do
        for resID, insID in pairs(skins) do
            F.injectArmory(resID, insID)
        end
    end
end

function F.injectAll(entity)
     -- Bỏ qua nếu tắt Mod Skin
    entity = entity or F.getEntity()
    if not entity or not entity.bInit then return false end
    local n, nNew = 0, 0
    
    -- [FIX VIP] TỰ ĐỘNG TẠO THÊM ID MŨ/BALO CẤP 2 VÀ CẤP 3 ĐỂ CHỮA LỖI UI NỐT NHẠC
    local expandedItems = {}
    for _, resID in ipairs(ITEMS) do
        table.insert(expandedItems, resID)
        local resNum = tonumber(resID)
        if resNum then
            -- Nhận diện dải ID của Balo (1501...) và Mũ (1502..., 1505...)
            local isBag = (resNum >= 1501000000 and resNum <= 1501999999)
            local isHelmet = (resNum >= 1502000000 and resNum <= 1502999999) or (resNum >= 1505000000 and resNum <= 1505999999)
            
            if isBag or isHelmet then
                table.insert(expandedItems, resNum + 1000) -- Bơm thêm Cấp 2 vào tủ đồ
                table.insert(expandedItems, resNum + 2000) -- Bơm thêm Cấp 3 vào tủ đồ
            end
        end
    end

    -- Đọc danh sách đã được nhân bản
    for i, resID in ipairs(expandedItems) do
        local insID = INS_BASE + i
        local had = R.resToIns[resID] ~= nil
        if F.injectOne(entity, resID, insID) then
            n = n + 1
            if not had then nNew = nNew + 1 end
            local c = F.cfg(resID)
            if GUN_SUB[F.subType(c)] or F.subType(c) == MELEE_ID then
                F.injectArmory(resID, insID)
            end
        end
    end

    if not _G.AddOutfitUnexpireDone then
        _G.AddOutfitUnexpireDone = true
        pcall(F.reviveExpiredOwned, entity)
    end
    F.mergeRevivedIntoMaps()
    F.sanitizeAllInjectedExpire()
    F.ensureInjectedResources()
    return n > 0
end

function F.refreshWardrobe()
    pcall(function()
        if EventSystem and EVENTTYPE_WARDROBE then
            if EVENTID_WARDROBE_UPDATE_ITEM_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST)
            end
            if EVENTID_WARDROBE_UPDATE_AVATAR_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_AVATAR_LIST)
            end
            if EVENTID_WARDROBE_UPDATE_GUN_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_GUN_LIST, -1)
            end
        end
    end)
end

function F.refreshWardrobeOnce()
    if LOBBY.wardrobeRefreshed then return end
    LOBBY.wardrobeRefreshed = true
    F.refreshWardrobe()
end

function F.scheduleInjectRefresh()
    LOBBY.injectRefreshGen = (LOBBY.injectRefreshGen or 0) + 1
    local gen = LOBBY.injectRefreshGen
    F.later(0.4, function()
        if gen ~= LOBBY.injectRefreshGen then return end
        F.refreshWardrobe()
    end)
end

function F.putOnOutfit(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    if not F.isSuitRes(resID) then
        if F.isTshirtRes(resID) then return F.putOnRoleWear(insID) end
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end

    local suitFilter = function(r) return F.isSuitRes(r) end
    local oldIns, oldRes = F.findWornInsBySubType(OUTFIT_SUB, suitFilter)
    F.removeRoleWearBySubType(OUTFIT_SUB, suitFilter)
    F.saveEquip(resID, insID)

    local slot = PKG_SLOT
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(OUTFIT_SUB)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, count = 1, instid = insID }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    pcall(function()
        local av = require("client.slua.logic.wardrobe.logic_wardrobe_avatar")
        av:AddToWearInfo(OUTFIT_SUB, insID, resID, 0, 0)
        F.syncFashionBagRolewear()
    end)
end

function F.putOnHat(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end
    local st = F.subType(F.cfg(resID)) or HAT_SUB

    local oldIns, oldRes = F.findWornInsBySubType(st)
    if not oldIns and st ~= HAT_SUB then
        oldIns, oldRes = F.findWornInsBySubType(HAT_SUB)
    end
    F.removeRoleWearBySubType(st)
    if st ~= HAT_SUB then F.removeRoleWearBySubType(HAT_SUB) end
    F.saveEquip(resID, insID)

    local slot = 1
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(st)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, count = 1, instid = insID, color = d.color, pattern = d.pattern }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        fbd:SetHeadShow(insID)
        F.syncFashionBagRolewear()
    end)
    F.invalidateSocialWearCache()
end

function F.putOnFaceAccessory(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end
    local st = F.subType(F.cfg(resID)) or tonumber(d.itemSubType)
    if not FACE_SUBS[st] then return end

    local oldIns, oldRes = F.findWornInsBySubType(st)
    F.removeRoleWearBySubType(st)
    F.saveEquip(resID, insID)

    local slot = (st == MASK_SUB) and 2 or 6
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(st)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, count = 1, instid = insID, color = d.color, pattern = d.pattern }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    pcall(function() F.syncFashionBagRolewear() end)
    F.invalidateSocialWearCache()
end

function F.canRoleWear(resID, st)
    st = st or F.subType(F.cfg(resID))
    if FACE_SUBS[st] or BODY_SUBS[st] then return true end
    if st == GLOVES_SUB then return true end
    if st == OUTFIT_SUB and F.wardrobeTab(resID) == TAB_CLOTHES then return true end
    return false
end

F.putOnRoleWear = function(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end
    local st = F.subType(F.cfg(resID)) or tonumber(d.itemSubType)
    if not F.canRoleWear(resID, st) then return end

    local filterFn
    if st == OUTFIT_SUB then
        filterFn = function(r) return F.wardrobeTab(r) == TAB_CLOTHES end
    end
    local oldIns, oldRes = F.findWornInsBySubType(st, filterFn)
    F.removeRoleWearBySubType(st, filterFn)
    F.saveEquip(resID, insID)

    local slot = PKG_SLOT
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(st)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, count = 1, instid = insID, color = d.color, pattern = d.pattern }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    if BAG_SUBS[st] or HELMET_SUBS[st] then
        pcall(function()
            DataMgr.equipmentSkinInsIDTable = DataMgr.equipmentSkinInsIDTable or {}
            DataMgr.equipmentSkinInsIDTable[st] = insID
            local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
            local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
            if bag then
                if st == 504 or st == 501 then
                    DataMgr.equipmentSkinInsIDTable[504] = insID
                    bag.bag_skin = insID
                    -- [FIX VIP] Ép hiển thị Balo 3D ngoài sảnh
                    local HT = require("client.logic.lobby.hall_theme_utils")
                    if HT and HT.PutOnBag then HT.PutOnBag(fbd:GetFashionBagUseIndex()) end
                elseif st == 505 or st == 502 then
                    DataMgr.equipmentSkinInsIDTable[505] = insID
                    bag.helmet_skin = insID
                    -- [FIX VIP] Ép hiển thị Mũ 3D ngoài sảnh
                    fbd:SetHeadShow(insID)
                    local WRH = require("client.network.Protocol.WardRobeHandler")
                    if WRH and WRH.send_depot_set_head_show_req then 
                        WRH.send_depot_set_head_show_req(insID) 
                    end
                end
            end
            
            -- [FIX VIP] Ép Load Mô hình 3D lên nhân vật
            local lav = require("client.slua.logic.wardrobe.logic_wardrobe_avatar")
            if lav and lav.AvatarChange then
                lav:AvatarChange(resID, true, 0, 0)
            end
        end)
    end

    pcall(function() F.syncFashionBagRolewear() end)
    F.invalidateSocialWearCache()
end

function F.putOnGloves(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d0 = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d0 and tonumber(d0.resID or d0.res_id)
    end
    if not resID or resID <= 0 then return end
    if not R.insToRes[insID] then R.insToRes[insID] = resID; R.resToIns[resID] = insID end
    F.ensureDepotItemValid(insID, resID)
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
    local d = wd:GetHallDepotItemDataByInsID(insID)
    if not d then return end

    local oldIns, oldRes = F.findWornInsBySubType(GLOVES_SUB)
    F.removeRoleWearBySubType(GLOVES_SUB)
    F.saveEquip(resID, insID)

    local slot = 8
    pcall(function()
        local wfu = require("client.slua.logic.wardrobe.fashionbag.wardrobe_fashion_utils")
        local idx = wfu.GetRoleWearIndexBySubType and wfu:GetRoleWearIndexBySubType(GLOVES_SUB)
        if idx then slot = idx end
    end)

    local olditem
    if oldIns and oldIns ~= insID then
        olditem = { res_id = oldRes or R.insToRes[oldIns], count = 1, instid = oldIns }
    end

    local WRH = require("client.network.Protocol.WardRobeHandler")
    local item = { res_id = resID, count = 1, instid = insID, color = d.color, pattern = d.pattern, expire_ts = 0 }
    WRH.on_depot_put_on_rsp(NET_OK, item, olditem, slot, insID, oldIns or 0)

    pcall(function()
        local logic_wardrobe_avatar = require("client.slua.logic.wardrobe.logic_wardrobe_avatar")
        logic_wardrobe_avatar:AddToWearInfo(GLOVES_SUB, insID, resID, d.color or 0, d.pattern or 0)
        DataMgr.UpdateRoleWearData(insID, oldIns or 0)
        logic_wardrobe_avatar:AvatarChange(resID, true, d.color, d.pattern)
    end)
    pcall(function()
        local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
        if wl.SetClickItemInsId then wl:SetClickItemInsId(insID) end
    end)
    pcall(function()
        if EventSystem and EVENTTYPE_WARDROBE then
            if EVENTID_WARDROBE_UPDATE_ITEM_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST)
            end
            if EVENTID_WARDROBE_UPDATE_AVATAR_LIST then
                EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_AVATAR_LIST)
            end
        end
    end)
    F.invalidateSocialWearCache()
end

function F.ensureDepotItemValid(insID, resID)
    insID = tonumber(insID)
    if not insID then return end
    pcall(function()
        local entity = F.getEntity()
        if entity and entity.GetDataByInsID then
            local d = entity:GetDataByInsID(insID)
            if d then
                d.expire_ts = 0
                if d.expireTS ~= nil then d.expireTS = 0 end
                if d.valid_hours ~= nil then d.valid_hours = 0 end
            end
        end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local hd = wd:GetHallDepotItemDataByInsID(insID)
        if hd then
            hd.expire_ts = 0
            if hd.expireTS ~= nil then hd.expireTS = 0 end
            if hd.valid_hours ~= nil then hd.valid_hours = 0 end
        end
    end)
end

function F.clearItemExpire(itemData, insID, resID)
    if not itemData then return end
    pcall(function()
        itemData.expireTS = 0
        itemData.expire_ts = 0
        itemData.expireTs = 0
        itemData.ExpireTS = 0
        itemData.ExpireTime = 0
        itemData.expireTime = 0
        itemData.valid_time = 0
        itemData.validTime = 0
        itemData.ValidTime = 0
        itemData.time_limit = 0
        itemData.TimeLimit = 0
        itemData.limited_time = 0
        itemData.end_time = 0
        itemData.EndTime = 0
        itemData.ttl = 0
        itemData.is_expire = false
        itemData.IsExpire = false
        itemData.expired = false
        itemData.bExpire = false
        itemData.bExpired = false
        itemData.exclusive_expire = 0
        itemData.ExclusiveExpire = 0
        if itemData.extra then
            itemData.extra.expire_ts = 0
            itemData.extra.expireTS = 0
        end
    end)
    insID = tonumber(insID)
    resID = tonumber(resID)
    pcall(function()
        if not insID and not resID then return end
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        if not wd then return end
        local d = nil
        if insID and wd.GetHallDepotItemDataByInsID then
            d = wd:GetHallDepotItemDataByInsID(insID)
        end
        if d then
            d.expire_ts = 0; d.expireTS = 0; d.expireTs = 0
            d.valid_time = 0; d.ValidTime = 0
            d.is_expire = false; d.expired = false; d.bExpire = false
        end
    end)
end


function F.onGlideClick(self, itemData)
    if not itemData then return end
    local insID = tonumber(itemData.ins_id)
    local resID = tonumber(itemData.res_id)
    F.clearItemExpire(itemData, insID, resID)
    local isGlide = resID and F.isGlideRes(resID)
    if not isGlide and itemData.itemSubType then
        isGlide = GLIDER_SUBS[tonumber(itemData.itemSubType)] == true
    end
    if insID and resID and isGlide then
        F.saveEquip(resID, insID)
        if F.putOnGlider(insID) then
            pcall(function()
                if self.ShowGlide then self:ShowGlide(resID) end
                if self.ChangeItemStatus then self:ChangeItemStatus(insID, true) end
            end)
            return
        end
    end
    if _G.AddOutfitGlideClickOrig then
        F.clearItemExpire(itemData, insID, resID)
        return _G.AddOutfitGlideClickOrig(self, itemData)
    end
end

function F.onParachuteClick(self, itemData)
    if not itemData then return end
    local insID = tonumber(itemData.ins_id)
    local resID = tonumber(itemData.res_id)
    F.clearItemExpire(itemData, insID, resID)
    if insID and resID and F.isParachuteRes(resID) then
        F.saveEquip(resID, insID)
        if F.putOnParachute(insID) then
            pcall(function()
                if self.ChangeItemStatus then self:ChangeItemStatus(insID, true) end
            end)
            return
        end
    end
    if _G.AddOutfitParaClickOrig then
        return _G.AddOutfitParaClickOrig(self, itemData)
    end
end

function F.hookAirborneClick()
    pcall(function()
        local WG = require("client.slua.umg.Wardrobe.subtab_gliding")
        if WG then
            if not WG._AddOutfitGlideWrapped then
                WG._AddOutfitGlideWrapped = true
                _G.AddOutfitGlideClickOrig = WG.ClickItem
            end
            WG.ClickItem = function(self, itemData)
                return F.onGlideClick(self, itemData)
            end
        end
        local WP = require("client.slua.umg.Wardrobe.subtab_parachute")
        if WP then
            if not WP._AddOutfitParaWrapped then
                WP._AddOutfitParaWrapped = true
                _G.AddOutfitParaClickOrig = WP.ClickItem
            end
            WP.ClickItem = function(self, itemData)
                return F.onParachuteClick(self, itemData)
            end
        end
    end)
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if fbd and not fbd._AddOutfitAirborneFBHooked then
            fbd._AddOutfitAirborneFBHooked = true
            local oG = fbd.UpdateAircraftOrGliding
            fbd.UpdateAircraftOrGliding = function(self, putOnID, bAircraft)
                local r = oG(self, putOnID, bAircraft)
                local ins = tonumber(putOnID)
                if ins and ins > 0 then
                    local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                    local d = wd:GetValidHallDepotItemDataByInsID(ins) or wd:GetHallDepotItemDataByInsID(ins)
                    local res = d and tonumber(d.resID)
                    if res and F.isGlideRes(res) then F.saveEquip(res, ins) end
                end
                return r
            end
            local oP = fbd.UpdateParachute
            if oP then
                fbd.UpdateParachute = function(self, insID)
                    local r = oP(self, insID)
                    local ins = tonumber(insID)
                    if ins and ins > 0 then
                        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                        local d = wd:GetValidHallDepotItemDataByInsID(ins) or wd:GetHallDepotItemDataByInsID(ins)
                        local res = d and tonumber(d.resID)
                        if res and F.isParachuteRes(res) then F.saveEquip(res, ins) end
                    end
                    return r
                end
            end
        end
    end)
    pcall(function()
        if not ModuleManager or not ModuleManager.GetModule then return end
        local FB = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.FashionBagEditUtils)
        if FB and not FB._AddOutfitFBBagHooked then
            FB._AddOutfitFBBagHooked = true
            local o = FB.PutOnFashionBagItem
            FB.PutOnFashionBagItem = function(self, itemData)
                if itemData then
                    F.clearItemExpire(itemData, itemData.ins_id, itemData.res_id)
                end
                local r = o(self, itemData)
                if itemData then
                    local res = tonumber(itemData.res_id)
                    local ins = tonumber(itemData.ins_id)
                    if res and ins and (F.isGlideRes(res) or F.isParachuteRes(res)) then
                        F.saveEquip(res, ins)
                    end
                end
                return r
            end
        end
    end)
end

function F.putOnParachute(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d and tonumber(d.resID)
    end
    if not resID or not F.isParachuteRes(resID) then return false end
    if not R.insToRes[insID] then R.insToRes[insID] = resID end
    F.ensureDepotItemValid(insID, resID)
    F.saveEquip(resID, insID)
    F.ensureInjectedItemAlive(nil, resID, insID)
    local ready = F.isResourcesReady(resID)
    if not ready then F.requestResourceDownload(resID) end
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if fbd.SetParachute then fbd:SetParachute(insID) end
        if fbd.UpdateParachute then fbd:UpdateParachute(insID) end
    end)
    if ready then
        local item = {
            res_id = resID, resID = resID,
            instid = insID, ins_id = insID, insID = insID,
            expire_ts = 0, expireTS = 0, count = 1,
        }
        local WRH = require("client.network.Protocol.WardRobeHandler")
        WRH.on_depot_put_on_rsp(NET_OK, item, nil, 1, insID, 0)
    end
    return true
end

function F.putOnGlider(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local d = wd:GetValidHallDepotItemDataByInsID(insID) or wd:GetHallDepotItemDataByInsID(insID)
        resID = d and tonumber(d.resID)
    end
    if not resID or resID <= 0 then return false end
    local st = F.depotSubType(insID, resID)
    if not F.isGlideRes(resID) and not GLIDER_SUBS[st] then return false end
    if not R.insToRes[insID] then R.insToRes[insID] = resID end
    F.ensureDepotItemValid(insID, resID)
    F.saveEquip(resID, insID)
    F.ensureInjectedItemAlive(nil, resID, insID)
    local ready = F.isResourcesReady(resID)
    if not ready then F.requestResourceDownload(resID) end
    local bAircraft = false
    pcall(function()
        local ModelDisplayTypeHelper = require("client.logic.avatar.ModelDisplayTypeHelper")
        local st = F.subType(F.cfg(resID))
        bAircraft = ModelDisplayTypeHelper.IsGlideSmoke(st)
    end)
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if fbd.UpdateAircraftOrGliding then
            fbd:UpdateAircraftOrGliding(insID, bAircraft)
        elseif fbd.SetGliding then
            fbd:SetGliding(insID)
            if DataMgr.UpdateEffect then DataMgr.UpdateEffect(insID) end
        end
    end)
    if ready then
        local item = {
            res_id = resID, resID = resID,
            instid = insID, ins_id = insID, insID = insID,
            expire_ts = 0, expireTS = 0, count = 1,
        }
        local WRH = require("client.network.Protocol.WardRobeHandler")
        WRH.on_depot_put_on_rsp(NET_OK, item, nil, 1, insID, 0)
    end
    return true
end

function F.syncAirborneToDataMgr()
    F.applyPersistSlotsToCache()
    local cch = F.cache()
    local paraRes = F.getDesiredParachuteRes()
    local gliderRes = F.getDesiredGliderRes()
    if paraRes and paraRes > 0 and not cch.parachuteIns then
        cch.parachuteIns = F.resolveInsForRes(paraRes)
        cch.parachuteRes = paraRes
    end
    if gliderRes and gliderRes > 0 and not cch.gliderIns then
        cch.gliderIns = F.resolveInsForRes(gliderRes)
        cch.gliderRes = gliderRes
    end
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if cch.parachuteIns and tonumber(cch.parachuteIns) > 0 then
            if fbd.SetParachute then fbd:SetParachute(cch.parachuteIns) end
            if DataMgr.roleData then DataMgr.roleData.parachute = tostring(cch.parachuteIns) end
        end
        if cch.gliderIns and tonumber(cch.gliderIns) > 0 then
            local bAircraft = false
            if cch.gliderRes then
                pcall(function()
                    local MDH = require("client.logic.avatar.ModelDisplayTypeHelper")
                    bAircraft = not MDH.IsGlideSmoke(F.subType(F.cfg(cch.gliderRes)))
                end)
            end
            if fbd.UpdateAircraftOrGliding then
                fbd:UpdateAircraftOrGliding(cch.gliderIns, bAircraft)
            elseif fbd.SetGliding then
                fbd:SetGliding(cch.gliderIns)
                if DataMgr.UpdateEffect then DataMgr.UpdateEffect(cch.gliderIns) end
            end
            if DataMgr.roleData then
                if bAircraft then
                    DataMgr.roleData.aircraft_put_id = tostring(cch.gliderIns)
                    DataMgr.gliding = cch.gliderIns
                else
                    DataMgr.roleData.gliding = tostring(cch.gliderIns)
                end
            end
        end
    end)
end

function F.putOnGenericInjected(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then return end
    if not F.isResourcesReady(resID) then
        F.requestResourceDownload(resID)
        return
    end
    F.saveEquip(resID, insID)
    local WRH = require("client.network.Protocol.WardRobeHandler")
    WRH.on_depot_put_on_rsp(NET_OK, { res_id = resID, count = 1, instid = insID }, nil, 1, insID, 0)
end

function F.clearEquipCache(resID)
    local st = F.subType(F.cfg(resID))
    local cch = F.cache()
    if st == OUTFIT_SUB then
        if F.wardrobeTab(resID) == TAB_CLOTHES then
            cch.tshirtRes, cch.tshirtIns = nil, nil
            _G.AddOutfitLastLobbyTshirtRes = nil
            F.persistForgetSlot("tshirt")
        else
            cch.outfitRes, cch.outfitIns = nil, nil
            _G.AddOutfitLastLobbyOutfitRes = nil
            F.persistForgetSlot("outfit")
        end
    elseif st == HAT_SUB or HEAD_SUBS[st] then
        cch.hatRes, cch.hatIns = nil, nil
        _G.AddOutfitLastLobbyHatRes = nil
        F.persistForgetSlot("hat")
    elseif st == MASK_SUB then
        cch.maskRes, cch.maskIns = nil, nil
        _G.AddOutfitLastLobbyMaskRes = nil
        F.persistForgetSlot("mask")
    elseif st == GLASS_SUB then
        cch.glassRes, cch.glassIns = nil, nil
        _G.AddOutfitLastLobbyGlassRes = nil
        F.persistForgetSlot("glass")
    elseif st == PANTS_SUB then
        cch.pantsRes, cch.pantsIns = nil, nil
        _G.AddOutfitLastLobbyPantsRes = nil
        F.persistForgetSlot("pants")
    elseif st == SHOES_SUB then
        cch.shoesRes, cch.shoesIns = nil, nil
        _G.AddOutfitLastLobbyShoesRes = nil
        F.persistForgetSlot("shoes")
    elseif BAG_SUBS[st] then
        cch.bagRes, cch.bagIns = nil, nil
        _G.AddOutfitLastLobbyBagRes = nil
        F.persistForgetSlot("bag")
    elseif HELMET_SUBS[st] then
        cch.helmetRes, cch.helmetIns = nil, nil
        _G.AddOutfitLastLobbyHelmetRes = nil
        F.persistForgetSlot("helmet")
    elseif st == PARACHUTE_SUB then
        cch.parachuteRes, cch.parachuteIns = nil, nil
        _G.AddOutfitLastLobbyParachuteRes = nil
        F.persistForgetSlot("parachute")
    elseif F.isGlideRes(resID) then
        cch.gliderRes, cch.gliderIns = nil, nil
        _G.AddOutfitLastLobbyGliderRes = nil
        F.persistForgetSlot("glider")
    elseif st == GLOVES_SUB then
        cch.glovesRes, cch.glovesIns = nil, nil
        _G.AddOutfitLastLobbyGlovesRes = nil
        F.persistForgetSlot("gloves")
    end
    _matchApplied = false
    F.invalidateSocialWearCache()
    F.perfInvalidateLobby()
    F.persistMarkDirty()
end

function F.takeOffInjected(insID)
    insID = tonumber(insID)
    local resID = R.insToRes[insID]
    if not resID then return end
    local st = F.subType(F.cfg(resID))

    pcall(function()
        local WRH = require("client.network.Protocol.WardRobeHandler")
        WRH.on_depot_put_down_rsp(NET_OK, { res_id = resID, count = 1 }, insID)
    end)

    pcall(function()
        local AvatarData = require("client.logic.data.AvatarData")
        AvatarData.RemoveRoleWearDataByValue(insID)
    end)
    if st == HAT_SUB or HEAD_SUBS[st] then
        pcall(function()
            local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
            local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
            if bag and tonumber(bag.head_show) == insID then fbd:SetHeadShow(0) end
        end)
    end
    if BAG_SUBS[st] or HELMET_SUBS[st] then
        pcall(function()
            local t = DataMgr.equipmentSkinInsIDTable
            if t then
                for _, k in ipairs({ st, 504, 505 }) do
                    if tonumber(t[k]) == insID then t[k] = 0 end
                end
            end
            local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
            local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
            if bag then
                if tonumber(bag.bag_skin) == insID then bag.bag_skin = 0 end
                if tonumber(bag.helmet_skin) == insID then bag.helmet_skin = 0 end
            end
        end)
    end

    F.clearEquipCache(resID)
    pcall(function() F.syncFashionBagRolewear() end)
end

function F.syncWeaponArmorySilent(weaponID, insID)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not weaponID or not insID or not F.isInjectedIns(insID) then return end
    local resID = R.insToRes[insID]
    if not resID then return end
    local Arm = require("client.logic.armory.logic_armory")
    Arm.rsp_list = Arm.rsp_list or { skin_list = {}, install_list = {} }
    Arm.rsp_list.install_list = Arm.rsp_list.install_list or {}
    F.injectArmory(resID, insID)
    Arm.rsp_list.install_list[weaponID] = { skin_id = insID }
    pcall(function()
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        if fbd.UpdateCurrentFashionBagWeaponSkin then
            fbd:UpdateCurrentFashionBagWeaponSkin(weaponID, insID)
        end
    end)
end

function F.equipWeaponSkin(weaponID, insID, forceVisual)
    weaponID, insID = tonumber(weaponID), tonumber(insID)
    if not weaponID or not insID or not F.isInjectedIns(insID) then return false end
    local resID = R.insToRes[insID]
    if not resID then return false end

    _G.AddOutfitWeaponEquipped = _G.AddOutfitWeaponEquipped or {}
    if not forceVisual and F.isWeaponVisuallyEquipped(weaponID, insID) then
        F.syncWeaponArmorySilent(weaponID, insID)
        return false
    end
    F.saveEquip(resID, insID)

    local Arm = require("client.logic.armory.logic_armory")
    local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
    local HT = require("client.logic.lobby.hall_theme_utils")
    local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")

    F.injectArmory(resID, insID)
    Arm.rsp_list.install_list[weaponID] = { skin_id = insID }
    if fbd.UpdateCurrentFashionBagWeaponSkin then
        fbd:UpdateCurrentFashionBagWeaponSkin(weaponID, insID)
    end

    local bagIdx = fbd:GetFashionBagUseIndex()
    HT.proc_skin_list_chg("weapon_skin", weaponID, insID, bagIdx, {})

    wgl:SetGunID(weaponID)
    wgl:UpdateCurrentGunAvatar(weaponID, insID)

    if EventSystem and EVENTTYPE_ARMORY and EVENTID_ARMORY_EQUIP_STAT_CHANGE then
        EventSystem:postEvent(EVENTTYPE_ARMORY, EVENTID_ARMORY_EQUIP_STAT_CHANGE, resID)
    end
    if EventSystem and EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN then
        EventSystem:postEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN, resID)
    end
    _G.AddOutfitWeaponEquipped[weaponID] = insID
    return true
end

local SOCIAL = _G.AddOutfitSocialState or {}
_G.AddOutfitSocialState = SOCIAL
SOCIAL.debGen = SOCIAL.debGen or 0
SOCIAL.wearPatchKey = SOCIAL.wearPatchKey or nil
SOCIAL.snapshotKey = SOCIAL.snapshotKey or nil
SOCIAL.fullSnapshot = SOCIAL.fullSnapshot or nil

function F.socialDebounce(sec, fn)
    SOCIAL.debGen = (SOCIAL.debGen or 0) + 1
    local gen = SOCIAL.debGen
    F.later(sec, function()
        if gen ~= SOCIAL.debGen then return end
        pcall(fn)
    end)
end

function F.getLobbyCurPage()
    local p = nil
    pcall(function()
        local LMC = require("client.slua.logic.lobby.Main.Lobby_Main_Control")
        if LMC.GetCurPage then p = LMC.GetCurPage() end
    end)
    return p
end

function F.isLobbyLeftPage()
    return ENUM_LobbyPageType and F.getLobbyCurPage() == ENUM_LobbyPageType.Left
end

function F.getWeaponSkinResFast()
    local cch = F.cache()
    local wid = tonumber(DataMgr.Weapon_ID) or 0
    local w = wid > 0 and cch.weapons[wid] or nil
    if w and w.resID and w.resID > 0 then return w.resID end
    for _, ww in pairs(cch.weapons) do
        if ww.resID and ww.resID > 0 then return ww.resID end
    end
    return nil
end

function F.resolveLobbyWeaponSkinRes()
    if LOBBY.skinResolved then return LOBBY.cachedSkin end
    local wid = tonumber(DataMgr.Weapon_ID) or 0
    local skin = F.getWeaponSkinResFast()
    if skin and skin > 0 then return skin end

    if wid > 0 then
        local fromMatch = F.getMatchWeaponSkin(wid)
        if fromMatch and fromMatch > 0 then return fromMatch end
    end
    if MATCH_CONFIG.weaponSkins then
        for _, s in pairs(MATCH_CONFIG.weaponSkins) do
            s = tonumber(s)
            if s and s > 0 then return s end
        end
    end

    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        local entry = Arm.rsp_list and Arm.rsp_list.install_list
            and Arm.rsp_list.install_list[wid > 0 and wid or 101004]
        local insID = tonumber(entry and entry.skin_id) or 0
        if insID > 0 and F.isInjectedIns(insID) then
            skin = tonumber(R.insToRes[insID])
        elseif insID > 0 then
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            local d = wd:GetHallDepotItemDataByInsID(insID)
            if d and d.resID then skin = tonumber(d.resID) end
        end
    end)
    if skin and skin > 0 then return skin end

    pcall(function()
        local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
        if wgl.GetSkinIdByWeaponID and wid > 0 then
            local insID = tonumber(wgl:GetSkinIdByWeaponID(wid)) or 0
            if insID > 0 and F.isInjectedIns(insID) then
                skin = tonumber(R.insToRes[insID])
            end
        end
    end)
    LOBBY.skinResolved = true
    LOBBY.cachedSkin = (skin and skin > 0) and skin or nil
    return LOBBY.cachedSkin
end

function F.resolveLobbyOutfitRes()
    if LOBBY.outfitResolved then return LOBBY.cachedOutfit end
    local cch = F.cache()
    local outfitRes = tonumber(cch.outfitRes) or 0
    if outfitRes > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = outfitRes
        return outfitRes
    end
    outfitRes = tonumber(_G.AddOutfitLastLobbyOutfitRes) or 0
    if outfitRes > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = outfitRes
        return outfitRes
    end
    if MATCH_CONFIG.outfitRes and tonumber(MATCH_CONFIG.outfitRes) > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = tonumber(MATCH_CONFIG.outfitRes)
        return LOBBY.cachedOutfit
    end

    local injectedRes, anyRes
    pcall(function()
        local AvatarData = require("client.logic.data.AvatarData")
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        local function resFromIns(ins)
            ins = tonumber(ins)
            if not ins or ins <= 0 then return nil end
            if F.isInjectedIns(ins) then return tonumber(R.insToRes[ins]) end
            local d = wd:GetHallDepotItemDataByInsID(ins)
            return d and tonumber(d.resID) or nil
        end
        for _, ins in pairs(AvatarData.GetRoleWear()) do
            local res = resFromIns(ins)
            if res and F.isSuitRes(res) then
                if F.isInjectedRes(res) then injectedRes = res end
                anyRes = anyRes or res
            end
        end
        local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
        local bag = fbd.GetCurrentFashionBag and fbd:GetCurrentFashionBag()
        if bag and bag.rolewear_list then
            for _, ins in pairs(bag.rolewear_list) do
                local res = resFromIns(ins)
                if res and F.isSuitRes(res) then
                    if F.isInjectedRes(res) then injectedRes = res end
                    anyRes = anyRes or res
                end
            end
        end
    end)
    if injectedRes and injectedRes > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = injectedRes
        return injectedRes
    end
    if anyRes and anyRes > 0 then
        LOBBY.outfitResolved = true
        LOBBY.cachedOutfit = anyRes
        return anyRes
    end
    LOBBY.outfitResolved = true
    LOBBY.cachedOutfit = nil
    return nil
end

function F.rememberLobbyOutfitRes(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 or not F.isSuitRes(resID) then return end
    _G.AddOutfitLastLobbyOutfitRes = resID
    F.invalidateLobbyResolved()
    local cch = F.cache()
    if not cch.outfitRes or cch.outfitRes <= 0 then
        cch.outfitRes = resID
        if F.isInjectedRes(resID) then cch.outfitIns = R.resToIns[resID] end
    end
end

function F.wearPatchKey()
    local outfit = F.resolveLobbyOutfitRes() or 0
    local skin = F.resolveLobbyWeaponSkinRes() or 0
    local openGun = 1
    pcall(function()
        local lds = require("client.slua.logic.wardrobe.logic_display_setting")
        if lds.data and lds.data.OpenGun ~= nil then openGun = lds.data.OpenGun and 1 or 0 end
    end)
    return outfit .. "_" .. skin .. "_" .. openGun
end

function F.syncDepotShowWeaponFlags(depot)
    depot = depot or {}
    pcall(function()
        local lds = require("client.slua.logic.wardrobe.logic_display_setting")
        if lds.data then
            if lds.data.OpenGun ~= nil then depot.weapon = lds.data.OpenGun end
            if lds.data.OpenSocialWeapon ~= nil then depot.social_weapon = lds.data.OpenSocialWeapon end
        end
    end)
    return depot
end

function F.applyInjectedPspace(roleData)
    if not roleData then return end
    roleData.bshow = true
    roleData.pspace_wear_ext = roleData.pspace_wear_ext or {}
    local outfitRes = F.resolveLobbyOutfitRes()
    if outfitRes and outfitRes > 0 then
        roleData.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH] = { outfitRes, 0, 0 }
    end
    local skinRes = F.resolveLobbyWeaponSkinRes()
    if skinRes and skinRes > 0 then
        roleData.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPON] = { 0, 0, 0 }
        roleData.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN] = { skinRes, 0, 0 }
        roleData.depot_show_info = roleData.depot_show_info or {}
        if roleData.depot_show_info.weapon == nil then
            roleData.depot_show_info.weapon = true
        end
    end
    roleData.depot_show_info = F.syncDepotShowWeaponFlags(roleData.depot_show_info)
end

function F.patchSelfWearCache(force)
    local key = F.wearPatchKey()
    if not force and SOCIAL.wearPatchKey == key then return false end
    SOCIAL.wearPatchKey = key
    SOCIAL.snapshotKey = nil
    SOCIAL.fullSnapshot = nil

    local myUid = tonumber(DataMgr.roleData.uid)
    if not myUid then return false end

    local changed = false
    pcall(function()
        local BD = ModuleManager.GetModule(ModuleManager.DataModuleConfig.BasicDataAvatarWearInfo)
        local d = BD:GetCacheData(myUid)
        if not d then
            BD:OnHandleMsgDataAndCallback(myUid, F.buildLocalRoleDataForCoupleAvatar())
            return true
        end
        local oldCloth = d.pspace_wear_ext and d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH]
        local oldSkin = d.pspace_wear_ext and d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN]
        F.applyInjectedPspace(d)
        local nc = d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH]
        local ns = d.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN]
        if oldCloth ~= nc or oldSkin ~= ns or not d.bshow then changed = true end
    end)
    return force or changed
end

function F.requestSocialAvatarRefresh()
    pcall(function()
        if EventSystem and EVENTTYPE_LOBBY_SOCIAL and EVENTID_SOCIAL_LOBBY_REFRESH_AVATAR then
            EventSystem:postEvent(EVENTTYPE_LOBBY_SOCIAL, EVENTID_SOCIAL_LOBBY_REFRESH_AVATAR)
        end
    end)
end

function F.onSocialWearDirty(forceRefresh)
    SOCIAL.lastHandSkin = nil
    if F.patchSelfWearCache(forceRefresh) then
        F.requestSocialAvatarRefresh()
    end
end

function F.buildLocalRoleDataForCoupleAvatar()
    local key = F.wearPatchKey()
    if SOCIAL.fullSnapshot and SOCIAL.snapshotKey == key then
        return SOCIAL.fullSnapshot
    end
    F.syncWeaponCacheFromLobby()
    local cch = F.cache()
    local ad = DataMgr.avatarData or {}
    local gender = tonumber(ad.gamegender) or 2
    if gender < 1 then gender = 2 end

    local data = {
        uid = DataMgr.roleData.uid,
        gender = gender,
        bshow = true,
        pspace_wear_ext = {
            [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_HEAD] = { tonumber(ad.headid) or 401993, 0, 0 },
            [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_HAIR] = { tonumber(ad.hairid) or 40601001, 0, 0 },
            [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPON] = { 0, 0, 0 },
            [ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN] = { 0, 0, 0 },
        },
        depot_show_info = {
            weapon = true, social_weapon = true, idle = true,
            helmet = true, bag = true, vehicle = true, hand = true,
        },
    }

    local outfitRes = F.resolveLobbyOutfitRes()
    if outfitRes and outfitRes > 0 then
        data.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_CLOTH] = { outfitRes, 0, 0 }
    end

    local skinRes = F.resolveLobbyWeaponSkinRes()
    if skinRes and skinRes > 0 then
        data.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPON][1] = 0
        data.pspace_wear_ext[ENUM_AVATAR_SHOW_TYPE.SHOW_POS_WEAPONSKIN][1] = skinRes
    end
    data.depot_show_info = F.syncDepotShowWeaponFlags(data.depot_show_info)
    SOCIAL.fullSnapshot = data
    SOCIAL.snapshotKey = F.wearPatchKey()
    return data
end

local _myUidCached
function F.isMyWearData(wearData)
    if not wearData then return false end
    if not _myUidCached then
        pcall(function() _myUidCached = tonumber(DataMgr.roleData.uid) end)
    end
    return _myUidCached and tonumber(wearData.uid) == _myUidCached
end

function F.mergeInjectedWeaponIntoWearData(wearData)
    if not F.isMyWearData(wearData) then return end
    local skinRes = F.resolveLobbyWeaponSkinRes()
    wearData.depot_show_info = F.syncDepotShowWeaponFlags(wearData.depot_show_info)
    if not skinRes or skinRes <= 0 then return end
    wearData.mainWeaponInfo = wearData.mainWeaponInfo or {
        weaponResId = 0, weaponSkinId = 0,
        diyInfo = { diyWeaponId = 0, diyDefaultScheme = false, diyScheme = nil },
    }
    if wearData.mainWeaponInfo.weaponSkinId == skinRes
        and (tonumber(wearData.mainWeaponInfo.weaponResId) or 0) == 0 then
        return
    end
    wearData.mainWeaponInfo.weaponSkinId = skinRes
    wearData.mainWeaponInfo.weaponResId = 0
end

function F.equipSocialHandWeapon(avatar, skinRes)
    if not avatar or not skinRes or skinRes <= 0 then return end
    if SOCIAL.lastHandSkin == skinRes then return end
    SOCIAL.lastHandSkin = skinRes
    pcall(function()
        avatar:PutonEquipment(skinRes, nil, { bIsUse = true })
    end)
end

function F.shouldShowHandWeapon()
    local show = true
    pcall(function()
        local lds = require("client.slua.logic.wardrobe.logic_display_setting")
        if lds.data and lds.data.OpenGun ~= nil then
            show = lds.data.OpenGun ~= false
        end
    end)
    return show
end

function F.mergeInjectedOutfitIntoWearData(wearData)
    if not F.isMyWearData(wearData) then return end
    local outfitRes = F.resolveLobbyOutfitRes()
    if not outfitRes or outfitRes <= 0 then return end
    F.rememberLobbyOutfitRes(outfitRes)
    local AvatarData = require("client.logic.data.AvatarData")
    local converted = AvatarData.ConvertToAvatarCustom({ outfitRes, 0, 0 })
    if not converted then return end
    wearData.WearInfoList = wearData.WearInfoList or {}
    local replaced = false
    for i, e in ipairs(wearData.WearInfoList) do
        if e and e.ItemID and F.isSuitRes(e.ItemID) then
            wearData.WearInfoList[i] = converted
            replaced = true
            break
        end
    end
    if not replaced then
        table.insert(wearData.WearInfoList, converted)
    end
end

function F.mergeInjectedIntoWearData(wearData)
    if not wearData then return end
    F.mergeInjectedWeaponIntoWearData(wearData)
    F.mergeInjectedOutfitIntoWearData(wearData)
end

function F.reapplyLobbyEquipped()
    -- [FIX VIP] Chặn không cho sảnh đắp lại skin ảo khi bạn đã tắt công tắc
    if not _G.LexusConfig.ModSkin then return end
    
    if not GameStatus or not GameStatus.IsInLobbyOrMainCity or not GameStatus.IsInLobbyOrMainCity() then
        return
    end
    F.syncWeaponCacheFromLobby()
    F.applyPersistSlotsToCache()
    local curPage = F.getLobbyCurPage()

    if ENUM_LobbyPageType and curPage == ENUM_LobbyPageType.Left then
        F.onSocialWearDirty(true)
        return
    end

    local cch = F.cache()
    if cch.outfitIns and F.isInjectedIns(cch.outfitIns) then
        F.putOnOutfit(cch.outfitIns)
    end
    if cch.hatIns and F.isInjectedIns(cch.hatIns) then
        F.putOnHat(cch.hatIns)
    end
    if cch.maskIns and F.isInjectedIns(cch.maskIns) then
        F.putOnRoleWear(cch.maskIns)
    end
    if cch.glassIns and F.isInjectedIns(cch.glassIns) then
        F.putOnRoleWear(cch.glassIns)
    end
    if cch.tshirtIns and F.isInjectedIns(cch.tshirtIns) then
        F.putOnRoleWear(cch.tshirtIns)
    end
    if cch.pantsIns and F.isInjectedIns(cch.pantsIns) then
        F.putOnRoleWear(cch.pantsIns)
    end
    if cch.shoesIns and F.isInjectedIns(cch.shoesIns) then
        F.putOnRoleWear(cch.shoesIns)
    end
    if cch.bagIns and F.isInjectedIns(cch.bagIns) then
        F.putOnRoleWear(cch.bagIns)
    end
    if cch.helmetIns and F.isInjectedIns(cch.helmetIns) then
        F.putOnRoleWear(cch.helmetIns)
    end
    if cch.parachuteIns then
        F.putOnParachute(cch.parachuteIns)
    end
    if cch.gliderIns then
        F.putOnGlider(cch.gliderIns)
    end
    if cch.glovesIns and F.isInjectedIns(cch.glovesIns) then
        F.putOnGloves(cch.glovesIns)
    end

    local mainWid = tonumber(DataMgr.Weapon_ID) or 0
    local w = mainWid > 0 and cch.weapons[mainWid] or nil
    if w and w.resID and w.resID > 0 then
        if w.insID and F.isInjectedIns(w.insID) then
            F.equipWeaponSkin(mainWid, w.insID)
        else
            pcall(function() DataMgr.InitWeaponData(mainWid, w.resID, w.insID or 0) end)
        end
    end

    pcall(function()
        local uid = tostring(DataMgr.roleData.uid)
        local LAM = require("client.logic.avatar.LobbyAvatarManager")
        local TAM = require("client.logic.avatar.logic_team_avatar_manager")
        if w and w.resID and w.resID > 0 and TAM.GetAvatarByUid(uid) then
            LAM.EquipWeapon(uid, { weaponId = mainWid, skinId = w.resID }, nil, true)
        end
    end)

    F.reapplyVehicleSlotsFromConfig(true)
    F.reapplyHallThemeFromConfig(true)
    F.reapplyWeaponsFromConfig()
    pcall(F.applyVehicleSkinsToPC)
end

F.scheduleLobbyReapplyOnce = function()
    if LOBBY.reapplyDone or LOBBY.reapplyScheduled then return end
    LOBBY.reapplyScheduled = true
    F.later(2.0, function()
        LOBBY.reapplyScheduled = false
        if LOBBY.reapplyDone then return end
        LOBBY.reapplyDone = true
        F.reapplyLobbyEquipped()
    end)
end

function F.hookLobbySwipePersistence()
    if _G.AddOutfitLobbySwipeHooked then return end
    _G.AddOutfitLobbySwipeHooked = true
    pcall(function()
        local BD = ModuleManager.GetModule(ModuleManager.DataModuleConfig.BasicDataAvatarWearInfo)
        local oRsp = BD.on_get_avatar_show_rsp
        BD.on_get_avatar_show_rsp = function(self, res, target_uid, data)
            oRsp(self, res, target_uid, data)
                if tonumber(target_uid) == tonumber(DataMgr.roleData.uid) then
                F.patchSelfWearCache(true)
                SOCIAL.forceAvatarRedraw = true
                SOCIAL.lastHandSkin = nil
                if ENUM_LobbyPageType and F.getLobbyCurPage() == ENUM_LobbyPageType.Left then
                    F.requestSocialAvatarRefresh()
                end
            end
        end
    end)

    pcall(function()
        local AC = require("client.slua.logic.avatar.avatar_common")
        local oGetWear = AC.GetWearDataFromRoleData
        AC.GetWearDataFromRoleData = function(roleData)
            local wearData = oGetWear(roleData)
            if wearData and roleData and tonumber(roleData.uid) == tonumber(DataMgr.roleData.uid)
                and F.isLobbyLeftPage() then
                F.mergeInjectedIntoWearData(wearData)
            end
            return wearData
        end
        local oUp = AC.UpdateAvatar
        AC.UpdateAvatar = function(avatar, wearData, isShowWeapon, isShowHelmet, isShowBag)
            if F.isMyWearData(wearData) and F.isLobbyLeftPage() then
                F.mergeInjectedIntoWearData(wearData)
            end
            local showGun = isShowWeapon and F.shouldShowHandWeapon()
            if wearData and wearData.depot_show_info then
                showGun = showGun and wearData.depot_show_info.weapon ~= false
            end
            if F.isMyWearData(wearData) and F.isLobbyLeftPage() then
                for _, e in ipairs(wearData.WearInfoList or {}) do
                    if e and e.ItemID and F.isInjectedRes(e.ItemID) and F.isSuitRes(e.ItemID) then
                        F.rememberLobbyOutfitRes(e.ItemID)
                        break
                    end
                end
            end
            local ret = oUp(avatar, wearData, showGun, isShowHelmet, isShowBag)
            if showGun and F.isMyWearData(wearData) and avatar and F.isLobbyLeftPage() then
                local skin = tonumber(wearData.mainWeaponInfo and wearData.mainWeaponInfo.weaponSkinId) or 0
                if skin <= 0 then skin = F.resolveLobbyWeaponSkinRes() or 0 end
                if skin > 0 then F.equipSocialHandWeapon(avatar, skin) end
            end
            return ret
        end
    end)

    pcall(function()
        local CA = require("client.logic.avatar.CoupleAvatar")
        local Cfg = require("client.slua.logic.lobby.Left.CoupleAvatarConfig")
        local oMulti = CA._UpdateMultiAvatar
        if oMulti then
            CA._UpdateMultiAvatar = function(self, avatar, avatarType)
                local isSelf = avatarType == Cfg.AvatarType.Self
                    and self.SelfUID and tostring(self.SelfUID) == tostring(DataMgr.roleData.uid)
                if isSelf and F.isLobbyLeftPage() then
                    pcall(function()
                        local BD = ModuleManager.GetModule(ModuleManager.DataModuleConfig.BasicDataAvatarWearInfo)
                        local d = BD:GetCacheData(tonumber(self.SelfUID))
                        if d then F.applyInjectedPspace(d) end
                    end)
                    if SOCIAL.forceAvatarRedraw then
                        self.CompareDataCache[avatarType] = nil
                        SOCIAL.forceAvatarRedraw = nil
                    end
                end
                oMulti(self, avatar, avatarType)
                if isSelf and F.isLobbyLeftPage() and self.isShowWeapon ~= false and F.shouldShowHandWeapon() then
                    local skin = F.resolveLobbyWeaponSkinRes()
                    if skin and skin > 0 then F.equipSocialHandWeapon(avatar, skin) end
                end
            end
        end
        local oHideCheck = CA.CheckSelfIsHideAvatar
        CA.CheckSelfIsHideAvatar = function(self, nSelfUId, tRoleData)
            if F.isLobbyLeftPage() and tostring(nSelfUId) == tostring(DataMgr.roleData.uid) then
                return false
            end
            return oHideCheck(self, nSelfUId, tRoleData)
        end

        local oUpdate = CA.Update
        CA.Update = function(self)
            if not F.isLobbyLeftPage() then
                return oUpdate(self)
            end
            local isSelf = self.SelfUID and tostring(self.SelfUID) == tostring(DataMgr.roleData.uid)
            local oHide = CA.HideAvatars
            if isSelf then
                CA.HideAvatars = function() end
            end
            local ok, err = pcall(oUpdate, self)
            CA.HideAvatars = oHide
        end

        local oRecv = CA.OnReceiveData
        CA.OnReceiveData = function(self, uid, data)
            if F.isLobbyLeftPage() and uid == self.SelfUID and tostring(uid) == tostring(DataMgr.roleData.uid) then
                if data then
                    F.applyInjectedPspace(data)
                else
                    data = F.buildLocalRoleDataForCoupleAvatar()
                end
            end
            return oRecv(self, uid, data)
        end
    end)

    pcall(function()
        if not EventSystem or not EventSystem.registEvent then return end
        if EVENTTYPE_LOBBY and EVENTID_SWITCHTO_PAGE_START then
            EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_SWITCHTO_PAGE_START, function(_, _, toPage)
                if ENUM_LobbyPageType and toPage == ENUM_LobbyPageType.Left then
                    F.syncWeaponCacheFromLobby()
                    SOCIAL.lastHandSkin = nil
                    local o = F.resolveLobbyOutfitRes()
                    if o then F.rememberLobbyOutfitRes(o) end
                    F.patchSelfWearCache(true)
                    SOCIAL.forceAvatarRedraw = true
                end
            end)
        end
        if EVENTTYPE_LOBBY and EVENTID_SWITCHTO_PAGE_END then
            EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_SWITCHTO_PAGE_END, function(_, _, _, toPage)
                if ENUM_LobbyPageType and toPage == ENUM_LobbyPageType.Left then
                    F.syncWeaponCacheFromLobby()
                    SOCIAL.lastHandSkin = nil
                    F.socialDebounce(0.45, function()
                        F.onSocialWearDirty(true)
                    end)
                elseif ENUM_LobbyPageType and toPage == ENUM_LobbyPageType.Mid then
                    SOCIAL.wearPatchKey = nil
                    F.invalidateLobbyResolved()
                    if not LOBBY.reapplyDone then
                        F.socialDebounce(0.5, F.scheduleLobbyReapplyOnce)
                    end
                end
            end)
        end
        if EVENTTYPE_LOBBY_SOCIAL and EVENTID_GOT_SOCIAL_LOBBY_SHOW_DATA then
            EventSystem:registEvent(EVENTTYPE_LOBBY_SOCIAL, EVENTID_GOT_SOCIAL_LOBBY_SHOW_DATA, function(_, _, nUId)
                if tonumber(nUId) == tonumber(DataMgr.roleData.uid) then
                    F.socialDebounce(0.2, function() F.patchSelfWearCache(false) end)
                end
            end)
        end
        if EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN then
            EventSystem:registEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN, function()
                SOCIAL.wearPatchKey = nil
                SOCIAL.snapshotKey = nil
                F.syncWeaponCacheFromLobby()
                
                local curPage = ENUM_LobbyPageType and F.getLobbyCurPage()
                if curPage == ENUM_LobbyPageType.Left then
                    F.socialDebounce(0.25, function() F.onSocialWearDirty(true) end)
                end
                
                -- [FIX LỖI VIP] Tự động đắp lại Skin Mod khi game có dấu hiệu update súng ở sảnh
                F.socialDebounce(0.3, function()
                    if F.reapplyLobbyEquipped then F.reapplyLobbyEquipped() end
                end)
            end)
        end
    end)

    pcall(function()
        local lds = require("client.slua.logic.wardrobe.logic_display_setting")
        local oSwitch = lds.SwitchGun
        lds.SwitchGun = function(...)
            local r = oSwitch(...)
            SOCIAL.wearPatchKey = nil
            
            local curPage = ENUM_LobbyPageType and F.getLobbyCurPage()
            if curPage == ENUM_LobbyPageType.Left then
                F.socialDebounce(0.2, function() F.onSocialWearDirty(true) end)
            end
            
            -- [FIX LỖI VIP] Khi Click vào ô vũ khí ở Sảnh, đợi game đổi súng gốc xong thì 0.3s sau đắp skin Mod lên lại
            F.socialDebounce(0.3, function()
                if F.reapplyLobbyEquipped then F.reapplyLobbyEquipped() end
            end)
            
            return r
        end
    end)
end

function F.hookDepotInit()
    pcall(function()
        local WDE = require("client.slua.logic.wardrobe.WardrobeDataEntity")
        if WDE._AddOutfitInitHooked then return end
        WDE._AddOutfitInitHooked = true
        local orig = WDE.InitData
        WDE.InitData = function(self, pkg)
            orig(self, pkg)
            _G.AddOutfitUnexpireDone = false
            pcall(function()
                if F.injectAll(self) then
                    F.scheduleInjectRefresh()
                    LOBBY.reapplyDone = false
                    LOBBY.reapplyScheduled = false
                    F.scheduleLobbyReapplyOnce()
                end
            end)
        end
    end)
end

function F.hookWardrobeData()
    pcall(function()
        local wd = require("client.slua.logic.wardrobe.wardrobe_data")
        if wd._AddOutfitDataHooked then return end
        wd._AddOutfitDataHooked = true
        local function wrapGet(name)
            local o = wd[name]
            if not o then return end
            wd[name] = function(self, insID, ...)
                insID = tonumber(insID)
                local r
                if F.isInjectedIns(insID) then
                    local e = F.getEntity()
                    if e then r = e:GetDataByInsID(insID) end
                else
                    r = o(self, insID, ...)
                end
                if r and (F.isInjectedIns(insID) or F.isInjectedRes(r.resID or r.res_id)) then
                    r.expire_ts = 0
                    r.expireTS = 0
                    r.valid_hours = 0
                end
                return r
            end
        end
        wrapGet("GetHallDepotItemDataByInsID")
        wrapGet("GetValidHallDepotItemDataByInsID")
        local function wrapBool(name)
            local o = wd[name]
            if not o then return end
            wd[name] = function(self, id, ...)
                if F.isInjectedRes(tonumber(id)) or F.isInjectedIns(tonumber(id)) then return true end
                return o(self, id, ...)
            end
        end
        wrapBool("HasItem")
        wrapBool("HasValidItem")
        wrapBool("CheckHasPermanentItem")
    end)
end

function F.hookPageFilter()
    pcall(function()
        local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
        if wl._AddOutfitPageFilterHooked then return end
        wl._AddOutfitPageFilterHooked = true
        local o1 = wl.IsValidCurrentPageItem
        wl.IsValidCurrentPageItem = function(self, mainTab, subTab, v, t)
            if v and F.isInjectedRes(v.resID) then
                local itemTab = tonumber(v.subTabType) or F.wardrobeTab(v.resID)
                if itemTab and itemTab == subTab then
                    if mainTab == PAGE_AVATAR or mainTab == PAGE_VEHICLE then return true end
                    if mainTab == PAGE_PARACHUTE and F.isHallThemeRes(v.resID) then return true end
                end
            end
            return o1(self, mainTab, subTab, v, t)
        end
        local o2 = wl.IsCanUse
        wl.IsCanUse = function(self, resId)
            if F.isInjectedRes(resId) then return true end
            return o2(self, resId)
        end
        local o3 = wl.IsCharacterUse
        wl.IsCharacterUse = function(self, resId)
            if F.isInjectedRes(resId) then return true end
            return o3(self, resId)
        end
        local o4 = wl.GetWardrobeInsIdByResId
        wl.GetWardrobeInsIdByResId = function(self, resid)
            resid = tonumber(resid)
            if F.isInjectedRes(resid) then return R.resToIns[resid] end
            return o4(self, resid)
        end
    end)
end

function F.hookArmory()
    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        if Arm._AddOutfitArmoryHooked then return end
        Arm._AddOutfitArmoryHooked = true
        local oa = Arm.get_weapon_skin_list_rsp
        Arm.get_weapon_skin_list_rsp = function(a, b, c, d)
            oa(a, b, c, d)
            F.mergeInjectedArmorySkins()
        end
        local oi = Arm.install_weapon_skin
        Arm.install_weapon_skin = function(cd, wid, ins)
            ins = tonumber(ins)
            if F.isWeaponSkinIns(ins) then
                wid = tonumber(F.weaponIdFromSkin(R.insToRes[ins]) or wid)
                F.equipWeaponSkin(wid, ins)
                return
            end
            return oi(cd, wid, ins)
        end
    end)
    pcall(function()
        local AH = require("client.network.Protocol.ArmoryHandler")
        if AH._AddOutfitArmorySendHooked then return end
        AH._AddOutfitArmorySendHooked = true
        local o = AH.send_install_weapon_skin
        AH.send_install_weapon_skin = function(cd, wid, ins)
            ins = tonumber(ins)
            if F.isWeaponSkinIns(ins) then
                wid = tonumber(F.weaponIdFromSkin(R.insToRes[ins]) or wid)
                F.equipWeaponSkin(wid, ins)
                return
            end
            return o(cd, wid, ins)
        end
    end)
end

function F.hookGunSkinId()
    pcall(function()
        local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
        if wgl._AddOutfitGunSkinHooked then return end
        wgl._AddOutfitGunSkinHooked = true
        local o = wgl.GetSkinIdByWeaponID
        wgl.GetSkinIdByWeaponID = function(self, wid)
            local c = F.cache()
            local w = c.weapons[wid]
            if w and F.isWeaponSkinIns(w.insID) then return w.insID end
            local Arm = require("client.logic.armory.logic_armory")
            if Arm.rsp_list and Arm.rsp_list.install_list and Arm.rsp_list.install_list[wid] then
                local sid = Arm.rsp_list.install_list[wid].skin_id
                if sid and F.isWeaponSkinIns(sid) then return sid end
            end
            return o(self, wid)
        end
    end)
end

function F.hookPutOn()
    pcall(function()
        local WRH = require("client.network.Protocol.WardRobeHandler")
        if WRH._AddOutfitPutOnHooked then return end
        WRH._AddOutfitPutOnHooked = true
        local o = WRH.send_depot_put_on_req
        WRH.send_depot_put_on_req = function(insID, extra)
            insID = tonumber(insID)
            if F.tryLocalWearByIns(insID) then return end
            return o(insID, extra)
        end
    end)
end

function F.hookPutDown()
    pcall(function()
        local WRH = require("client.network.Protocol.WardRobeHandler")
        if WRH._AddOutfitPutDownHooked then return end
        WRH._AddOutfitPutDownHooked = true
        local o = WRH.send_depot_put_down_req
        WRH.send_depot_put_down_req = function(insID)
            if F.isInjectedIns(tonumber(insID)) then
                F.takeOffInjected(insID)
                return
            end
            return o(insID)
        end
        local ob = WRH.send_depot_batch_put_down_req
        WRH.send_depot_batch_put_down_req = function(instid_list)
            local rest = {}
            for _, id in ipairs(instid_list or {}) do
                if F.isInjectedIns(tonumber(id)) then
                    F.takeOffInjected(id)
                else
                    rest[#rest + 1] = id
                end
            end
            if #rest > 0 then return ob(rest) end
        end
    end)
end

function F.hookVehicleSwitchEffect()
    if _G.AddOutfitVehSwitchHooked then return end
    pcall(function()
        local VAC = require("GameLua.GameCore.Module.Vehicle.Component.VehicleAvatarComponent")
        local impl = VAC and VAC.__inner_impl
        if not impl or impl._AddOutfitVehSwitchHooked then return end
        impl._AddOutfitVehSwitchHooked = true

        if not _G.AddOutfitVehOrigCanSwitch then
            _G.AddOutfitVehOrigCanSwitch = impl.CheckCanPlaySkinSwitchEffect
        end
        impl.CheckCanPlaySkinSwitchEffect = function(self, curVehicleId, lastVehicleId)
            -- [BẢO VỆ XE ĐỒNG ĐỘI] Trả lại lệnh check hiệu ứng cho game gốc khi tắt công tắc
            if not _G.LexusConfig.ModSkin then 
                if _G.AddOutfitVehOrigCanSwitch then return _G.AddOutfitVehOrigCanSwitch(self, curVehicleId, lastVehicleId) end
                return false
            end
            if self.IsLobbyActor and self:IsLobbyActor() then return false end
            if not F.isInRealMatch() then return false end
            return true
        end

        if not _G.AddOutfitVehOrigShowSwitch then
            _G.AddOutfitVehOrigShowSwitch = impl.ShowVehicleSwitchEffect
        end
        impl.ShowVehicleSwitchEffect = function(self)
            -- [BẢO VỆ XE ĐỒNG ĐỘI] Trả lại hiệu ứng đổi xe cho game gốc khi tắt công tắc
            if not _G.LexusConfig.ModSkin then 
                if _G.AddOutfitVehOrigShowSwitch then return _G.AddOutfitVehOrigShowSwitch(self) end
                return false
            end
            if self.IsLobbyActor and self:IsLobbyActor() then return false end
            if not F.isInRealMatch() then return false end
            if not self.curSwitchEffectId or self.curSwitchEffectId <= 0 then
                self.curSwitchEffectId = VEH_SWITCH_EFFECT_ID
            end
            local vehicleActor = self:GetOwner()
            if not slua.isValid(vehicleActor) then return false end
            if self.uSwitchEffectActor then
                self:StopSkinSwitchEffect()
                pcall(function() self.uSwitchEffectActor:K2_DestroyActor() end)
                self.uSwitchEffectActor = nil
            end
            if not self.lastEquipedAvatarId or self.lastEquipedAvatarId <= 0 then
                local defId = 0
                pcall(function() defId = self:GetDefaultAvatarID() or 0 end)
                self.lastEquipedAvatarId = vehicleActor.ClientUsedAvatarID or defId or 0
            end
            local currentAvatarID = vehicleActor.ClientUsedAvatarID or self.lastEquipedAvatarId or 0
            local bIsLobbyActor = self:IsLobbyActor()
            local world = slua_GameFrontendHUD:GetWorld()
            local VehiclePlateLicenseUtil = require("GameLua.Activity.Commercialize.GamePlay.Vehicle.VehiclePlateLicenseUtil")
            local SkinSwitchEffectActorPath = VehiclePlateLicenseUtil.GetSwitchEffectActorPath()
            local BP_DissolveVehicleClass = import(SkinSwitchEffectActorPath)
            self.uSwitchEffectActor = world:SpawnActor(BP_DissolveVehicleClass, nil, nil, nil)
            if not slua.isValid(self.uSwitchEffectActor) then
                self.uSwitchEffectActor = nil
                return false
            end
            self.uSwitchEffectActor:K2_AttachToActor(vehicleActor, "None", 1, 1, 1, false)
            self.uSwitchEffectActor:K2_SetActorRelativeLocation(FVector(0, 0, 0), false, nil, false)
            self.uSwitchEffectActor:K2_SetActorRelativeRotation(FRotator(0, 0, 0), false, nil, false)
            pcall(function() self:HideParticles() end)
            self:ChangeFakeSwitchVehicleAvatar(self.uSwitchEffectActor.Mesh, self.lastEquipedAvatarId)
            self.uSwitchEffectActor:SetAnimInsAndAnimState(self.uOldVehicleMeshAnimClass, vehicleActor)
            self.uSwitchEffectActor:StartVehicleSwitchEffect(
                vehicleActor, self.curSwitchEffectId, self.lastEquipedAvatarId, currentAvatarID, bIsLobbyActor)
            self.uOldVehicleMeshAnimClass = nil
            return true
        end

        if not _G.AddOutfitVehOrigBeginPlay then
            _G.AddOutfitVehOrigBeginPlay = impl.ReceiveBeginPlay
        end
        local oBegin = _G.AddOutfitVehOrigBeginPlay
        impl.ReceiveBeginPlay = function(self)
            oBegin(self)
            pcall(function()
                if self.uSwitchEffectActor then
                    self:StopSkinSwitchEffect()
                    pcall(function() self.uSwitchEffectActor:K2_DestroyActor() end)
                    self.uSwitchEffectActor = nil
                end
                self.lastEquipedAvatarId = 0
                if self.IsLobbyActor and self:IsLobbyActor() then
                    self.curSwitchEffectId = 0
                elseif F.isInRealMatch() then
                    self.curSwitchEffectId = VEH_SWITCH_EFFECT_ID
                else
                    self.curSwitchEffectId = 0
                end
            end)
        end

        if impl.LuaIsAssetsAlreadyAvailable and not _G.AddOutfitVehOrigAssets then
            _G.AddOutfitVehOrigAssets = impl.LuaIsAssetsAlreadyAvailable
            impl.LuaIsAssetsAlreadyAvailable = function(self, avatarId)
                if _G.LexusConfig.ModSkin and F.isVehicleSkinAllowed(tonumber(avatarId)) then return true end
                return _G.AddOutfitVehOrigAssets(self, avatarId)
            end
        end

        _G.AddOutfitVehSwitchHooked = true
    end)
end

function F.hookVehicleChassisLight()
    if _G.AddOutfitVehChassisHooked then return end
    pcall(function()
        local LIC = require("GameLua.Activity.Commercialize.Actor.ActorComponent.BP_VehicleLicenseComponentBase")
        if LIC and LIC.CheckHasVehicleDownloaded and not _G.AddOutfitVehOrigLicDownload then
            _G.AddOutfitVehOrigLicDownload = LIC.CheckHasVehicleDownloaded
            LIC.CheckHasVehicleDownloaded = function(self, itemID)
                local id = tonumber(itemID)
                if F.isVehicleSkinAllowed(id) or F.isChassisLightId(id) then return true end
                return _G.AddOutfitVehOrigLicDownload(self, itemID)
            end
        end
    end)
    pcall(function()
        local LVF = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.LogicVehicleExtendedFeature)
        if not LVF or LVF._AddOutfitChassisHooked then return end
        LVF._AddOutfitChassisHooked = true

        if not _G.AddOutfitVehOrigGetFeature then
            _G.AddOutfitVehOrigGetFeature = LVF.CheckHasGetFeatureItem
        end
        LVF.CheckHasGetFeatureItem = function(self, featureId)
            if F.isChassisLightId(featureId) then return true end
            return _G.AddOutfitVehOrigGetFeature(self, featureId)
        end

        if not _G.AddOutfitVehOrigEquippedFeature then
            _G.AddOutfitVehOrigEquippedFeature = LVF.CheckHasEquippedItem
        end
        LVF.CheckHasEquippedItem = function(self, featureId, vehicleId)
            -- [FIX VIP] Bổ sung check điều kiện ModSkin
            if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false then
                if F.isChassisLightId(featureId) then
                    return F.getDesiredChassisLight(vehicleId) == tonumber(featureId)
                end
            end
            return _G.AddOutfitVehOrigEquippedFeature(self, featureId, vehicleId)
        end

        if not _G.AddOutfitVehOrigEquipChassisData then
            _G.AddOutfitVehOrigEquipChassisData = LVF.GetEquipedChassisLightData
        end
        LVF.GetEquipedChassisLightData = function(self, vehicleId, source)
            -- [FIX VIP] Bổ sung check điều kiện ModSkin
            if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false then
                local our = F.getDesiredChassisLight(vehicleId)
                if our then return our end
            end
            return _G.AddOutfitVehOrigEquipChassisData(self, vehicleId, source)
        end

        if not _G.AddOutfitVehOrigChassisLightData then
            _G.AddOutfitVehOrigChassisLightData = LVF.GetVehicleChassisLightData
        end
        LVF.GetVehicleChassisLightData = function(self, uid, vehicleId, position, source)
            -- [FIX VIP] Bổ sung check điều kiện ModSkin
            if _G.LexusConfig and _G.LexusConfig.ModSkin ~= false then
                if uid and DataMgr and DataMgr.roleData and tonumber(uid) == tonumber(DataMgr.roleData.uid) then
                    local our = F.getDesiredChassisLight(vehicleId)
                    if our then return our end
                end
            end
            return _G.AddOutfitVehOrigChassisLightData(self, uid, vehicleId, position, source)
        end

        if not _G.AddOutfitVehOrigPutOnFeature then
            _G.AddOutfitVehOrigPutOnFeature = LVF.PutOnVehicleFeature
        end
        LVF.PutOnVehicleFeature = function(self, featureId, vehicleId)
            featureId = tonumber(featureId)
            vehicleId = tonumber(vehicleId)
            if F.isChassisLightId(featureId) then
                F.saveChassisLight(vehicleId, featureId)
                self.equip_chassis_light = self.equip_chassis_light or {}
                if vehicleId and vehicleId > 0 then
                    self.equip_chassis_light[vehicleId] = featureId
                end
                return
            end
            return _G.AddOutfitVehOrigPutOnFeature(self, featureId, vehicleId)
        end

        if not _G.AddOutfitVehOrigPutOffFeature then
            _G.AddOutfitVehOrigPutOffFeature = LVF.PutOffVehicleFeature
        end
        LVF.PutOffVehicleFeature = function(self, featureId, vehicleId)
            featureId = tonumber(featureId)
            vehicleId = tonumber(vehicleId)
            if F.isChassisLightId(featureId) then
                PERSIST.configChassisLightMap = PERSIST.configChassisLightMap or {}
                if vehicleId and vehicleId > 0 then
                    PERSIST.configChassisLightMap[vehicleId] = nil
                end
                if self.equip_chassis_light and vehicleId then
                    self.equip_chassis_light[vehicleId] = nil
                end
                F.persistMarkDirty()
                return
            end
            return _G.AddOutfitVehOrigPutOffFeature(self, featureId, vehicleId)
        end
    end)
    _G.AddOutfitVehChassisHooked = true
end

function F.hookVehicles()
    F.hookVehicleSwitchEffect()
    F.hookVehicleChassisLight()
    pcall(function()
        local WV = require("client.slua.umg.Wardrobe.subtab_vehicles")
        if not WV or WV._AddOutfitVehClickHooked then return end
        WV._AddOutfitVehClickHooked = true
        local oClick = WV.ClickItem
        WV.ClickItem = function(self, vehicleSkin, bForceUsing)
            if vehicleSkin and F.isInjectedRes(vehicleSkin.res_id) then
                vehicleSkin.expireTS = 0
                vehicleSkin.expire_ts = 0
            end
            return oClick(self, vehicleSkin, bForceUsing)
        end
        local oDrop = WV.OnVehicleSlotDrop
        if oDrop then
            WV.OnVehicleSlotDrop = function(self, DragWidget, Index, DragDropData)
                pcall(function()
                    local ins = DragDropData and DragDropData.ins_id
                    if F.isInjectedIns(tonumber(ins)) then
                        F.ensureInjectedItemAlive(nil, nil, ins)
                    end
                end)
                return oDrop(self, DragWidget, Index, DragDropData)
            end
        end
    end)
    pcall(function()
        local WNH = require("client.network.Protocol.WardrobeNewHandler")
        if WNH._AddOutfitVehicleHooked then return end
        WNH._AddOutfitVehicleHooked = true
        local oMod = WNH.send_depot_modify_combat_vehicle_req
        WNH.send_depot_modify_combat_vehicle_req = function(instid, slot_index, ope_type)
            if F.modifyInjectedVehicleSlot(instid, slot_index, ope_type == true) then return end
            return oMod(instid, slot_index, ope_type)
        end
        local oRsp = WNH.on_depot_modify_combat_vehicle_rsp
        WNH.on_depot_modify_combat_vehicle_rsp = function(err_code, knapsack_vst)
            if err_code == 0 or err_code == NET_OK then
                knapsack_vst = F.mergeInjectedIntoVehicleSlotList(knapsack_vst)
            end
            oRsp(err_code, knapsack_vst)
            if err_code == 0 or err_code == NET_OK then
                F.syncVehicleSlotsToDataMgr()
                F.equipVehicleTypesFromConfig(PERSIST.configVehicleSlots)
                if not (_G.AddOutfitLobbyVeh and _G.AddOutfitLobbyVeh.manual) then
                    pcall(F.applyVehicleSkinsToPC)
                end
                F.persistMarkDirty()
            end
        end
    end)
    pcall(function()
        local gsm = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.golden_suit_module)
        if gsm and gsm.VehicleNeedClothes and not gsm._AddOutfitVehClothesHooked then
            gsm._AddOutfitVehClothesHooked = true
            local o = gsm.VehicleNeedClothes
            gsm.VehicleNeedClothes = function(self, vehicleId)
                vehicleId = tonumber(vehicleId)
                if vehicleId and F.isInjectedRes(vehicleId) then return 0 end
                return o(self, vehicleId)
            end
        end
    end)
    pcall(function()
        local mod = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil")
        if mod._FillVehicleSkinList then
            if not _G.AddOutfitVehFillOrig then
                _G.AddOutfitVehFillOrig = mod._FillVehicleSkinList
            end
            local o = _G.AddOutfitVehFillOrig
            mod._FillVehicleSkinList = function(self, playerInfo, uPlayerController)
                F.mergeVstIntoPlayerInfo(playerInfo)
                return o(self, playerInfo, uPlayerController)
            end
            mod._AddOutfitFillVehHooked = true
        end
    end)
    pcall(function()
        local classMod = require("GameLua.Mod.BaseMod.Client.InGameUI.VehicleControl.VehicleSkinItem")
        if not classMod or not classMod.__inner_impl then return end
        local impl = classMod.__inner_impl
        if not _G.AddOutfitVehOrigClick then
            _G.AddOutfitVehOrigClick = impl.OnClickSkinButton
        end
        local oClick = _G.AddOutfitVehOrigClick
        impl.OnClickSkinButton = function(self)
            -- [SỬA LỖI SKIN REAL] Nếu công tắc Mod đang TẮT, bỏ qua xử lý của Mod và trả thẳng về Nút bấm gốc của Game!
            if not _G.LexusConfig.ModSkin then
                if oClick then return oClick(self) end
                return
            end

            local resID = tonumber(self.resID)
            if resID and resID > 0 then
                if F.matchApplyVehicleSkin(resID) then
                    pcall(function()
                        if EVENTYPE_INGAME_VEHICLE_CONTROL_PANEL and EVENTID_CHANGE_VEHICLESKIN_BUTTON_CLICK then
                            EventSystem:postEvent(EVENTYPE_INGAME_VEHICLE_CONTROL_PANEL, EVENTID_CHANGE_VEHICLESKIN_BUTTON_CLICK)
                        end
                    end)
                end
                return
            end
            return oClick(self)
        end
        if not _G.AddOutfitVehOrigRefresh then
            _G.AddOutfitVehOrigRefresh = impl.OnRefresh
        end
        local oRefresh = _G.AddOutfitVehOrigRefresh
        impl.OnRefresh = function(self, resID, selectIndex)
            oRefresh(self, resID, selectIndex)
            if self.resID and tonumber(self.resID) and tonumber(self.resID) > 0 then
                if F.isResourcesReady(self.resID) then
                    pcall(function()
                        local PufferConst = require("client.slua.logic.download.puffer_const")
                        self.dowloadState = PufferConst.ENUM_DownloadState.Done
                        self.UIRoot.Image_Download:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                        self:SetWidgetVisible(self.UIRoot.Image_Mask, false)
                    end)
                else
                    F.requestResourceDownload(self.resID)
                end
            end
        end
        classMod._AddOutfitSkinClickHooked = true
    end)
    pcall(function()
        local utilMod = require("GameLua.Activity.Commercialize.GamePlay.Vehicle.VehiclePlateLicenseUtil")
        if utilMod.CheckHasUnLockFeature and not utilMod._AddOutfitVehPlateHooked then
            utilMod._AddOutfitVehPlateHooked = true
            local orig = utilMod.CheckHasUnLockFeature
            utilMod.CheckHasUnLockFeature = function(ft, uid, itemId)
                local id = tonumber(itemId)
                if F.isVehicleSkinAllowed(id) or F.isChassisLightId(id) then return true end
                return orig(ft, uid, itemId)
            end
        end
    end)
    pcall(function()
        local panelMod = require("GameLua.Mod.BaseMod.Client.InGameUI.VehicleControl.VehicleSkinAndMusicPanel")
        if panelMod and panelMod.__inner_impl and not panelMod._AddOutfitInitSkinHooked then
            panelMod._AddOutfitInitSkinHooked = true
            local o = panelMod.__inner_impl.InitSkinList
            panelMod.__inner_impl.InitSkinList = function(self)
                F.applyVehicleSkinsToPC(F.getPC())
                return o(self)
            end
        end
    end)
    pcall(function()
        local VUC = require("GameLua.GameCore.Module.Vehicle.Component.VehicleUserComponent")
        if not VUC then return end
        if not _G.AddOutfitVehOrigEnter then
            _G.AddOutfitVehOrigEnter = VUC.SendUIMsgWhenEnterVehicleCompleted
        end
        local oEnter = _G.AddOutfitVehOrigEnter
        VUC.SendUIMsgWhenEnterVehicleCompleted = function(self)
            oEnter(self)
            pcall(function()
                if slua.isValid(self.Vehicle) then
                    F.autoApplyVehicleSkinOnEnter(self.Vehicle)
                end
            end)
        end
        VUC._AddOutfitEnterVehHooked = true
    end)
end

function F.hookWeaponWear()
    pcall(function()
        local HT = require("client.logic.lobby.hall_theme_utils")
        local o = HT.IsWeaponWear
        HT.IsWeaponWear = function(insId)
            insId = tonumber(insId)
            if F.isInjectedIns(insId) then
                local c = F.cache()
                local Arm = require("client.logic.armory.logic_armory")
                for wid, w in pairs(c.weapons) do
                    if tonumber(w.insID) == insId then
                        if Arm.rsp_list and Arm.rsp_list.install_list and Arm.rsp_list.install_list[wid] then
                            return tonumber(Arm.rsp_list.install_list[wid].skin_id) == insId
                        end
                        return true
                    end
                end
            end
            return o(insId)
        end
    end)
end

function F.hookNotice()
    pcall(function()
        if DataMgr and not DataMgr._AddOutfitExpireHooked then
            DataMgr._AddOutfitExpireHooked = true
            local oValid = DataMgr.IsValidTime
            -- دايماً صالح للمود: منع رسالة "انتهت صلاحية العنصر الحصري"
            DataMgr.IsValidTime = function(expireTS)
                return true
            end
        end
        -- حقول انتهاء إضافية شائعة
        pcall(function()
            if DataMgr.IsItemExpire ~= nil then
                DataMgr.IsItemExpire = function(...) return false end
            end
            if DataMgr.CheckItemExpire ~= nil then
                DataMgr.CheckItemExpire = function(...) return false end
            end
            if DataMgr.IsExclusiveExpire ~= nil then
                DataMgr.IsExclusiveExpire = function(...) return false end
            end
        end)
    end)
end

function F.wrapWardrobeClick(classMod, key)
    if not classMod or not classMod[key] or classMod["_AddOutfitWrap_" .. key] then return end
    classMod["_AddOutfitWrap_" .. key] = true
    local orig = classMod[key]
    classMod[key] = function(self, widget, index)
        local itemData = self.LoopScrollGrid_Normal and self.LoopScrollGrid_Normal:GetItemData(index)
        if itemData then
            F.clearItemExpire(itemData, itemData.ins_id, itemData.res_id)
            F.ensureDepotItemValid(itemData.ins_id, itemData.res_id)
        end
        return orig(self, widget, index)
    end
end

function F.hookWardrobeWearClicks()
    if _G.AddOutfitWearClickHooked then return end
    _G.AddOutfitWearClickHooked = true
    F.hookNotice()
    pcall(function()
        local avatarClass = require("client.slua.umg.Wardrobe.subtab_avatar")
        F.wrapWardrobeClick(avatarClass, "OnClickItem")
        F.wrapWardrobeClick(avatarClass, "ClickAvatarItem")
    end)
    pcall(function()
        local suitClass = require("client.slua.umg.Wardrobe.subtab_suit")
        F.wrapWardrobeClick(suitClass, "OnClickItem")
    end)
    pcall(function()
        local bagClass = require("client.slua.umg.Wardrobe.subtab_bag")
        F.wrapWardrobeClick(bagClass, "OnClickItem")
    end)
end

function F.hookAvatarValid()
    pcall(function()
        local path = "GameLua.Mod.Library.GamePlay.Avatar.Component.CharacterAvatarComponent"
        local comp = require(path)
        if comp and comp.CheckItemValid then
            local o = comp.CheckItemValid
            comp.CheckItemValid = function(self, resID)
                if F.isInjectedRes(resID) then return true end
                return o(self, resID)
            end
        end
    end)
end

function F.isInRealMatch()
    local ok, r = pcall(function()
        return GameStatus and GameStatus.IsInFightingStatus and GameStatus.IsInFightingStatus()
    end)
    return ok and r == true
end

function F.getLocalChar()
    local ok, GD = pcall(require, "GameLua.GameCore.Data.GameplayData")
    if not ok or not GD then return nil end
    local char = GD.GetPlayerCharacter()
    if char and slua.isValid(char) then return char end
    return nil
end

function F.getWAC(char)
    local w = char and char.GetCurrentWeapon and char:GetCurrentWeapon()
    if slua.isValid(w) and slua.isValid(w.WeaponAvatarComponent) then
        return w.WeaponAvatarComponent
    end
    return nil
end

function F.notify(msg)
    if not DEBUG then return end
    pcall(function() if ShowNotice then ShowNotice("[AddOutfit] " .. tostring(msg)) end end)
end

function F.getDesiredOutfit()
    if MATCH_CONFIG.outfitRes and MATCH_CONFIG.outfitRes > 0 then
        return MATCH_CONFIG.outfitRes
    end
    local wornSuitRes
    pcall(function()
        local _, res = F.findWornInsBySubType(OUTFIT_SUB, function(r) return F.isSuitRes(r) end)
        wornSuitRes = tonumber(res)
    end)
    if wornSuitRes and wornSuitRes > 0 then return wornSuitRes end
    local tshirtWorn = false
    pcall(function()
        local ins = F.findWornInsBySubType(OUTFIT_SUB, function(r) return F.isTshirtRes(r) end)
        tshirtWorn = ins ~= nil
    end)
    if tshirtWorn then return nil end
    F.syncBodyCacheFromLobby()
    local c = F.cache()
    return c.outfitRes
end

function F.matchApplyOutfit(char)
    local outfitRes = F.getDesiredOutfit()
    if not outfitRes then return true end
    if not F.isResourcesReady(outfitRes) then
        F.requestResourceDownload(outfitRes)
        return false
    end
    local comp = F.getAvatarComp2(char)
    if not comp then return false end
    local ok = F.setMakeSkin(comp, outfitRes, F.CUST_SLOT.ClothesEquipemtSlot, { allowPutOn = true })
    return ok
end

function F.getDesiredHat()
    if MATCH_CONFIG.hatRes and tonumber(MATCH_CONFIG.hatRes) > 0 then
        return tonumber(MATCH_CONFIG.hatRes)
    end
    F.syncHatCacheFromLobby()
    local h = F.cache().hatRes
    if h and tonumber(h) > 0 then return tonumber(h) end
    return tonumber(_G.AddOutfitLastLobbyHatRes) or nil
end

function F.ensureSkinDownload(resID)
    resID = tonumber(resID)
    if not resID or resID <= 0 then return end
    _G.skinIdCache = _G.skinIdCache or {}
    if not _G.skinIdCache[resID] then
        F.requestResourceDownload(resID)
        _G.skinIdCache[resID] = true
    end
end

function F.syncGlobalWearSkins()
    _G.CustSlotType = F.CUST_SLOT
    _G.skinIdCache = _G.skinIdCache or {}
    _G.HatSkin = tonumber(F.getDesiredHat()) or 0
    local outfit = F.getDesiredOutfit()
    _G.SuitSkin = tonumber(outfit)
        or tonumber(F.getDesiredWear("tshirtRes", "tshirtRes", "AddOutfitLastLobbyTshirtRes", F.syncBodyCacheFromLobby))
        or 0
    _G.PantsSkin = tonumber(F.getDesiredWear("pantsRes", "pantsRes", "AddOutfitLastLobbyPantsRes", F.syncBodyCacheFromLobby)) or 0
    _G.ShoesSkin = tonumber(F.getDesiredWear("shoesRes", "shoesRes", "AddOutfitLastLobbyShoesRes", F.syncBodyCacheFromLobby)) or 0
    _G.GlovesSkin = tonumber(F.getDesiredWear("glovesRes", "glovesRes", "AddOutfitLastLobbyGlovesRes", F.syncBodyCacheFromLobby)) or 0
    _G.MaskSkin = tonumber(F.getDesiredMask()) or 0
    _G.GlassSkin = tonumber(F.getDesiredGlass()) or 0
    _G.GliderSkin = tonumber(F.getDesiredGliderRes()) or 0
    _G.ParachuteSkin = tonumber(F.getDesiredParachuteRes()) or 0
end

function F.setMakeSkinAtIndex(comp, applyIdx, resID, slotID)
    resID = tonumber(resID)
    slotID = tonumber(slotID)
    applyIdx = tonumber(applyIdx)
    if not comp or not slua.isValid(comp) or not resID or resID <= 0 or not slotID or applyIdx == nil then
        return false
    end
    local changed = false
    pcall(function()
        local net = comp.NetAvatarData
        if not net then return end
        local applyData = net.SlotSyncData
        if not applyData or not slua.isValid(applyData) then return end
        local equipment = applyData:Get(applyIdx)
        if equipment and equipment.SlotID == slotID then
            local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
            if cur ~= resID then
                F.ensureSkinDownload(resID)
                equipment.ItemId = resID
                if equipment.ItemID ~= nil then equipment.ItemID = resID end
                applyData:Set(applyIdx, equipment)
                changed = true
            end
        end
    end)
    return changed
end

function F.applySlotSkinBatch(comp, entries, opts)
    opts = opts or {}
    if not comp or not slua.isValid(comp) or not entries then return false end
    local changed, anyOk = false, false
    pcall(function()
        local net = comp.NetAvatarData
        if not net then return end
        local applyData = net.SlotSyncData
        if not applyData or not slua.isValid(applyData) then return end
        local num = applyData:Num()
        for _, e in ipairs(entries) do
            local itemId, slotId = tonumber(e[1]), tonumber(e[2])
            if itemId and itemId > 0 and slotId then
                F.ensureSkinDownload(itemId)
                for i = 0, num - 1 do
                    local equipment = applyData:Get(i)
                    if equipment and equipment.SlotID == slotId then
                        local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
                        if cur == itemId then
                            anyOk = true
                        elseif cur ~= itemId then
                            equipment.ItemId = itemId
                            if equipment.ItemID ~= nil then equipment.ItemID = itemId end
                            applyData:Set(i, equipment)
                            changed = true
                            anyOk = true
                        end
                        break
                    end
                end
            end
        end
        if (changed or opts.forceRep) and comp.OnRep_BodySlotStateChanged then
            comp:OnRep_BodySlotStateChanged()
        end
    end)
    return anyOk or changed
end

function F.setMakeSkin(comp, resID, slotID, opts)
    -- [CHỐT CHẶN 100%] Từ chối vẽ Skin VIP (>1000000) lên cơ thể nếu công tắc tắt
    if not _G.LexusConfig.ModSkin and tonumber(resID) and tonumber(resID) > 1000000 then return false end

    opts = opts or {}
    slotID, resID = tonumber(slotID), tonumber(resID)
    if not comp or not slua.isValid(comp) or not slotID or not resID or resID <= 0 then return false end
    local changed = false
    local already = false
    pcall(function()
        local net = comp.NetAvatarData
        if not net then return end
        local applyData = net.SlotSyncData
        if not applyData or not slua.isValid(applyData) then return end
        local num = applyData:Num()
        for i = 0, num - 1 do
            local equipment = applyData:Get(i)
            if equipment and equipment.SlotID == slotID then
                local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
                if cur == resID then
                    already = true
                elseif cur ~= resID then
                    F.ensureSkinDownload(resID)
                    equipment.ItemId = resID
                    if equipment.ItemID ~= nil then equipment.ItemID = resID end
                    applyData:Set(i, equipment)
                    changed = true
                end
                break
            end
        end
        if changed and not opts.skipRep and comp.OnRep_BodySlotStateChanged then
            comp:OnRep_BodySlotStateChanged()
        end
        if opts.inAir and comp.PutOnCustomEquipmentByID then
            comp:PutOnCustomEquipmentByID(resID)
        end
    end)
    if already or changed then return true end
    if opts.allowPutOn and comp.PutOnCustomEquipmentByID then
        pcall(function() comp:PutOnCustomEquipmentByID(resID) end)
        return true
    end
    return false
end
F.setSlotSkin = F.setMakeSkin

_G.setMakeSkin = function(applyIdx, itemId, applyEquipSlot)
    local char = F.getLocalChar()
    if not char then return end
    local comp = F.getAvatarComp2(char)
    if not comp then return end
    if F.setMakeSkinAtIndex(comp, applyIdx, itemId, applyEquipSlot) then
        pcall(function()
            if comp.OnRep_BodySlotStateChanged then comp:OnRep_BodySlotStateChanged() end
        end)
    end
end

function F.patchWearNetAvatar(comp, resID, slotName, noForceShow)
    if not comp or not slua.isValid(comp) or not resID or resID <= 0 or not slotName then return false end
    local ok = false
    pcall(function()
        local EAvatarSlotType = import("EAvatarSlotType")
        local ESyncOperation = import("ESyncOperation")
        local slot = EAvatarSlotType[slotName]
        if not slot then return end
        local sync = comp.GetSlotSyncData and comp:GetSlotSyncData(slot)
        if sync then
            sync.ItemID = resID
            if sync.FakeItemID ~= nil then sync.FakeItemID = resID end
            sync.OperationType = ESyncOperation.PutOn
            if comp.ChangeSlotSyncData then
                comp:ChangeSlotSyncData(sync)
                ok = true
            end
        end
        if not noForceShow and comp.SetAvatarVisibility then
            comp:SetAvatarVisibility(slot, true, true)
        end
    end)
    return ok
end

function F.patchHatNetAvatar(comp, hatRes)
    return F.patchWearNetAvatar(comp, hatRes, "EAvatarSlotType_HatEquipemtSlot")
end

function F.matchApplyWearItem(char, resID, slotID, label, opts)
    if not resID or resID <= 0 then return true end
    slotID = slotID or F.resToCustSlot(resID)
    if not slotID then return false end
    local comp = F.getAvatarComp2(char)
    if not comp then return false end
    opts = opts or {}
    opts.allowPutOn = true
    local ok = F.setMakeSkin(comp, resID, slotID, opts)
    return ok
end

function F.getDesiredMask()
    if MATCH_CONFIG.maskRes and tonumber(MATCH_CONFIG.maskRes) > 0 then
        return tonumber(MATCH_CONFIG.maskRes)
    end
    F.syncFaceCacheFromLobby()
    local m = F.cache().maskRes
    if m and tonumber(m) > 0 then return tonumber(m) end
    return tonumber(_G.AddOutfitLastLobbyMaskRes) or nil
end

function F.getDesiredGlass()
    if MATCH_CONFIG.glassRes and tonumber(MATCH_CONFIG.glassRes) > 0 then
        return tonumber(MATCH_CONFIG.glassRes)
    end
    F.syncFaceCacheFromLobby()
    local g = F.cache().glassRes
    if g and tonumber(g) > 0 then return tonumber(g) end
    return tonumber(_G.AddOutfitLastLobbyGlassRes) or nil
end

function F.matchApplyFaceWear(char)
    local maskRes = F.getDesiredMask()
    local glassRes = F.getDesiredGlass()
    if (not maskRes or maskRes <= 0) and (not glassRes or glassRes <= 0) then
        return true
    end
    char = char or F.getLocalChar()
    if not char then return false end
    local comp = F.getAvatarComp2(char)
    if not comp then return false end

    local ok = false
    pcall(function()
        local EAvatarSlotType = import("EAvatarSlotType")
        local ESyncOperation = import("ESyncOperation")
        local net = comp.NetAvatarData
        local applyData = net and net.SlotSyncData

        local function forceApplySlot(resID, slotID, slotNameStr)
            if not resID or resID <= 0 then return end
            
            local slotEnum = EAvatarSlotType and EAvatarSlotType[slotNameStr]
            local needRep = false
            
            -- 1. GHI ĐÈ DATA MẠNG (Chống lỗi không đồng bộ)
            if applyData and slua.isValid(applyData) then
                local found = false
                for i = 0, applyData:Num() - 1 do
                    local equipment = applyData:Get(i)
                    if equipment and equipment.SlotID == slotID then
                        found = true
                        local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
                        if cur ~= resID then
                            F.ensureSkinDownload(resID)
                            equipment.ItemId = resID
                            if equipment.ItemID ~= nil then equipment.ItemID = resID end
                            if equipment.FakeItemID ~= nil then equipment.FakeItemID = resID end
                            applyData:Set(i, equipment)
                            needRep = true
                        end
                        break
                    end
                end
                
                if not found then
                    F.ensureSkinDownload(resID)
                    local entry = import("AvatarSyncData")()
                    entry.SlotID = slotID
                    entry.ItemId = resID
                    entry.ItemID = resID
                    entry.FakeItemID = resID
                    entry.OperationType = ESyncOperation.PutOn
                    applyData:Add(entry)
                    needRep = true
                end
            end

            -- [LOGIC NGỦ ĐÔNG] - TỐI ƯU FPS TUYỆT ĐỐI
            _G.FaceWearStateCache = _G.FaceWearStateCache or {}
            -- Tạo ID định danh riêng biệt cho nhân vật hiện tại tránh trùng lặp
            local cacheKey = tostring(comp) .. "_" .. tostring(slotID)

            if needRep or _G.FaceWearStateCache[cacheKey] ~= resID then
                -- Lần đầu tiên ép hiển thị / Hoặc ID Skin bị thay đổi -> Chạy Full C++
                if slotEnum then
                    if comp.CancelHideAvatarBySlot then comp:CancelHideAvatarBySlot(slotEnum) end
                    if comp.SetAvatarVisibility then comp:SetAvatarVisibility(slotEnum, true, true) end
                end
                if comp.PutOnCustomEquipmentByID then
                    comp:PutOnCustomEquipmentByID(resID)
                end
                
                -- Cập nhật Cache để vòng lặp sau đi vào Ngủ Đông
                _G.FaceWearStateCache[cacheKey] = resID
                ok = true -- Bật cờ để gọi OnRep_BodySlotStateChanged (vẽ lại Mesh)
            else
                -- TRẠNG THÁI NGỦ ĐÔNG: Data đã đúng, Mesh 3D đã được render.
                -- Chỉ chạy hàm cực nhẹ CancelHide để chống Game tự ẩn khi nhặt Mũ bảo hiểm (1,2,3).
                -- BỎ QUA việc Render lại Mesh để tránh Drop FPS.
                if slotEnum and comp.CancelHideAvatarBySlot then 
                    comp:CancelHideAvatarBySlot(slotEnum) 
                end
            end
        end

        -- Gọi lệnh ép cho Mặt nạ (Mask)
        forceApplySlot(maskRes, F.CUST_SLOT.FaceEquipemtSlot, "EAvatarSlotType_FaceEquipemtSlot")
        -- Gọi lệnh ép cho Mắt kính (Glass)
        forceApplySlot(glassRes, F.CUST_SLOT.GlassEquipemtSlot, "EAvatarSlotType_GlassEquipemtSlot")
        
        -- Cập nhật hình ảnh 3D CHỈ KHI THOÁT KHỎI NGỦ ĐÔNG (Khi cần thiết)
        if ok and comp.OnRep_BodySlotStateChanged then
            comp:OnRep_BodySlotStateChanged()
        end
    end)
    return ok
end

function F.getDesiredWear(configKey, cacheResKey, globalKey, syncFn)
    local fixed = MATCH_CONFIG[configKey] and tonumber(MATCH_CONFIG[configKey])
    if fixed and fixed > 0 then return fixed end
    local persistKey = cacheResKey and cacheResKey:gsub("Res$", "")
    if persistKey and PERSIST.configSlots then
        local pr = tonumber(PERSIST.configSlots[persistKey])
        if pr and pr > 0 then return pr end
    end
    if syncFn then syncFn() end
    local v = F.cache()[cacheResKey]
    if v and tonumber(v) > 0 then return tonumber(v) end
    return tonumber(_G[globalKey]) or nil
end

-- ==========================================================
    -- HỆ THỐNG MŨ/BALO VIP (AUTO LEVEL 1, 2, 3 + SYNC INGAME)
    -- ==========================================================
    local GAME_HELMET_LEVEL = {
        [502001] = 1, [502004] = 1, [502002] = 2, [502005] = 2, [502003] = 3,
    }
    local GAME_BAG_LEVEL = {
        [501001] = 1, [501004] = 1, [501002] = 2, [501005] = 2, [501003] = 3,
    }
    local EQUIP_LEVEL_SETS = {}
    local _equipLevelByRes = {}

    function F.registerEquipLevelSet(catalog, lv1, lv2, lv3, slot)
        catalog = tonumber(catalog)
        if not catalog then return end
        local set = { catalog = catalog, lv1 = tonumber(lv1) or 0, lv2 = tonumber(lv2) or 0, lv3 = tonumber(lv3) or 0, slot = slot or "helmet" }
        EQUIP_LEVEL_SETS[catalog] = set
        for _, rid in ipairs({ catalog, set.lv1, set.lv2, set.lv3 }) do
            if rid and rid > 0 then _equipLevelByRes[rid] = set end
        end
    end

    local EQUIP_LEVEL_RANGES = {
        { base = 1502000000, slot = "helmet" },
        { base = 1501000000, slot = "bag"    },
    }

    function F.findEquipLevelRange(resID)
        resID = tonumber(resID)
        if not resID then return nil end
        for _, r in ipairs(EQUIP_LEVEL_RANGES) do
            if resID >= r.base and resID < r.base + 1000000 then return r end
        end
        return nil
    end

    function F.detectLevelFromPattern(resID)
        resID = tonumber(resID)
        if not resID then return nil, nil end
        local r = F.findEquipLevelRange(resID)
        if not r then return nil, nil end
        if resID < r.base + 1000 or resID >= r.base + 4000 then return nil, nil end
        local tail = resID - r.base
        local levelDigit = math.floor(tail / 1000)
        if levelDigit >= 1 and levelDigit <= 3 then
            return levelDigit, r.base + (tail - levelDigit * 1000)
        end
        return nil, nil
    end

    function F.buildPatternLevelSet(catalog)
        catalog = tonumber(catalog)
        if not catalog then return nil end
        local r = F.findEquipLevelRange(catalog)
        if not r then return nil end
        local tail = catalog - r.base
        if tail < 0 or tail >= 1000 then return nil end
        return { catalog = catalog, lv1 = catalog + 1000, lv2 = catalog + 2000, lv3 = catalog + 3000, slot = r.slot }
    end

    function F.getEquipLevelSet(resID)
        resID = tonumber(resID)
        if not resID then return nil end
        local set = _equipLevelByRes[resID]
        if set then return set end
        local level, catalog = F.detectLevelFromPattern(resID)
        if catalog then
            if EQUIP_LEVEL_SETS[catalog] then return EQUIP_LEVEL_SETS[catalog] end
            if level then return F.buildPatternLevelSet(catalog) end
        end
        local direct = F.buildPatternLevelSet(resID)
        if direct then
            _equipLevelByRes[resID] = direct
            if direct.lv1 > 0 then _equipLevelByRes[direct.lv1] = direct end
            if direct.lv2 > 0 then _equipLevelByRes[direct.lv2] = direct end
            if direct.lv3 > 0 then _equipLevelByRes[direct.lv3] = direct end
        end
        return direct
    end

    function F.normalizeEquipCatalogRes(resID)
        resID = tonumber(resID)
        if not resID or resID <= 0 then return 0 end
        local set = F.getEquipLevelSet(resID)
        if set then return set.catalog end
        return resID
    end

    function F.detectLevelFromEquipRes(resID)
        resID = tonumber(resID)
        if not resID then return nil end
        local set = F.getEquipLevelSet(resID)
        if set then
            if resID == set.lv1 then return 1
            elseif resID == set.lv2 then return 2
            elseif resID == set.lv3 then return 3 end
        end
        return F.detectLevelFromPattern(resID)
    end

    function F.mapEquipLevelSet(set, level)
        if not set then return 0 end
        level = tonumber(level) or 3
        if level == 1 then return set.lv1 or 0
        elseif level == 2 then return set.lv2 or 0 end
        return set.lv3 or 0
    end

    function F.mapEquipSkinRes(resID, level)
        resID, level = tonumber(resID), tonumber(level) or 3
        if not resID or resID <= 0 then return 0 end
        local catalogRes = F.normalizeEquipCatalogRes(resID)
        local set = F.getEquipLevelSet(catalogRes)
        if set then
            local mapped = F.mapEquipLevelSet(set, level)
            if mapped > 0 then return mapped end
        end
        local mapped = 0
        pcall(function()
            local itemMappingCfg = CDataTable.GetTableData("BackpackMapping", catalogRes)
            if itemMappingCfg then
                if level == 1 then mapped = tonumber(itemMappingCfg.SkinItemIDLv1) or 0
                elseif level == 2 then mapped = tonumber(itemMappingCfg.SkinItemIDLv2) or 0
                else mapped = tonumber(itemMappingCfg.SkinItemIDLv3) or 0 end
            end
        end)
        if mapped > 0 then return mapped end
        if F.isInjectedRes(catalogRes) then return catalogRes end
        return 0
    end

    function F.buildEquipSkinLists(resID)
        resID = F.normalizeEquipCatalogRes(resID)
        return { F.mapEquipSkinRes(resID, 1), F.mapEquipSkinRes(resID, 2), F.mapEquipSkinRes(resID, 3) }
    end

    function F.detectEquipLevelFromBaseId(baseId, catalogResID)
        baseId, catalogResID = tonumber(baseId), tonumber(catalogResID)
        if not baseId or baseId <= 0 then return nil end
        local level
        pcall(function()
            catalogResID = catalogResID and F.normalizeEquipCatalogRes(catalogResID) or catalogResID
            if catalogResID then
                local set = F.getEquipLevelSet(catalogResID)
                if set then
                    if baseId == set.lv1 then level = 1
                    elseif baseId == set.lv2 then level = 2
                    elseif baseId == set.lv3 then level = 3 end
                end
                if not level then
                    local m = CDataTable.GetTableData("BackpackMapping", catalogResID)
                    if m then
                        if tonumber(m.SkinItemIDLv1) == baseId then level = 1
                        elseif tonumber(m.SkinItemIDLv2) == baseId then level = 2
                        elseif tonumber(m.SkinItemIDLv3) == baseId then level = 3 end
                    end
                end
            end
            if not level then
                local patLevel, patCatalog = F.detectLevelFromPattern(baseId)
                if patLevel and (not catalogResID or patCatalog == catalogResID) then level = patLevel end
            end
            if not level then level = GAME_HELMET_LEVEL[baseId] or GAME_BAG_LEVEL[baseId] end
            if not level and baseId >= 1505000001 and baseId <= 1505000003 then level = baseId - 1505000000 end
            if not level then
                local BU = import("BackpackUtils")
                if BU and BU.GetEquipmentHelmetLevel then
                    local hl = BU.GetEquipmentHelmetLevel(baseId)
                    if hl and hl >= 1 and hl <= 3 then level = hl end
                end
                if not level and BU and BU.GetEquipmentBagLevel then
                    local bl = BU.GetEquipmentBagLevel(baseId)
                    if bl and bl >= 1 and bl <= 3 then level = bl end
                end
            end
        end)
        return level
    end

    function F.isBaseEquipItemId(itemId)
        itemId = tonumber(itemId)
        if not itemId or itemId <= 0 then return false end
        if GAME_HELMET_LEVEL[itemId] or GAME_BAG_LEVEL[itemId] then return true end
        if itemId >= 1505000001 and itemId <= 1505000100 then return true end
        if itemId >= 1501000000 and itemId < 1502000000 then return true end
        if itemId >= 502001 and itemId <= 502999 then return true end
        if itemId >= 501001 and itemId <= 501999 then return true end
        return false
    end

    function F.resolveMatchEquipSkin(catalogResID, baseItemID)
        catalogResID = F.normalizeEquipCatalogRes(catalogResID)
        if not catalogResID or catalogResID <= 0 then return 0 end
        local level = F.detectEquipLevelFromBaseId(baseItemID, catalogResID) or 3
        return F.mapEquipSkinRes(catalogResID, level)
    end

    function F.getCharEquipLevel(char, slotID)
        local found = nil
        pcall(function()
            local comp = char and char.CharacterAvatarComp2_BP
            if not slua.isValid(comp) then return end
            local NetAvatarData = slua.IndexReference(comp, "NetAvatarData")
            if not NetAvatarData then return end
            local TempSlotSyncData = slua.IndexReference(NetAvatarData, "SlotSyncData")
            if not TempSlotSyncData then return end
            local n = TempSlotSyncData:Num()
            for i = 0, n - 1 do
                local AvatarSynData = TempSlotSyncData:Get(i)
                if AvatarSynData and AvatarSynData.SlotID == slotID and AvatarSynData.ItemID and AvatarSynData.ItemID > 0 then
                    found = AvatarSynData.ItemID
                    return
                end
            end
        end)
        return found
    end

    function F.isWearingEquip(char, slot)
        local slotID = (slot == "helmet") and 9 or (slot == "bag") and 8 or nil
        if not slotID then return false end
        local itemID = F.getCharEquipLevel(char, slotID)
        if itemID and itemID > 0 then return true end
        local wearing = false
        pcall(function()
            local pc = F.getPC()
            if not pc or not slua.isValid(pc) then return end
            if pc.PlayerState and pc.PlayerState.MetroPlayerStateAvatarFeature then
                local psEquip = pc.PlayerState.MetroPlayerStateAvatarFeature.EquipmentAvatarData
                if psEquip then
                    if slot == "helmet" and psEquip.HelmetAvatar and psEquip.HelmetAvatar > 0 then wearing = true
                    elseif slot == "bag" and psEquip.BagAvatar and psEquip.BagAvatar > 0 then wearing = true end
                end
            end
        end)
        return wearing
    end

    local EQUIP_APPLY = { lastBagWrite = 0, lastHelmetWrite = 0 }

function F.levelSkinID(baseSkin, level)
    level = tonumber(level) or 1
    if level < 1 then level = 1 end
    local mapped = 0
    pcall(function()
        local t = CDataTable.GetTableData("BackpackMapping", baseSkin)
        if t then
            if level <= 1 then mapped = tonumber(t.SkinItemIDLv1) or 0
            elseif level == 2 then mapped = tonumber(t.SkinItemIDLv2) or 0
            else mapped = tonumber(t.SkinItemIDLv3) or 0 end
        end
    end)
    if mapped > 0 then return mapped end
    return baseSkin + (level - 1) * 1000
end

function F.applyEquipSkinToComp(comp, bagRes, helmetRes)
    local applied, found = false, false
    pcall(function()
        local EAvatarSlotType = import("EAvatarSlotType")
        local BackpackUtils = import("BackpackUtils")
        local function doSlot(slotEnum, res, levelFn, lastKey)
            res = tonumber(res) or 0
            if res <= 0 or not slotEnum then return end
            local sync = comp.GetSlotSyncData and comp:GetSlotSyncData(slotEnum)
            if not sync then return end
            local cur = tonumber(sync.ItemID) or 0
            local addID = tonumber(sync.AdditionalItemID) or 0
            if cur <= 0 and addID <= 0 then return end
            found = true
            local lvl = 1
            pcall(function()
                if levelFn then lvl = levelFn(addID > 0 and addID or cur) or 1 end
            end)
            if lvl < 1 then lvl = 1 end
            local target = F.levelSkinID(res, lvl)
            if target > 0 and cur ~= target then
                sync.ItemID = target
                comp:ChangeSlotSyncData(sync)
                applied = true
                EQUIP_APPLY[lastKey] = target
            end
        end
        doSlot(EAvatarSlotType.EAvatarSlotType_BackpackEquipemtSlot, bagRes,
               BackpackUtils.GetEquipmentBagLevel, "lastBagWrite")
        doSlot(EAvatarSlotType.EAvatarSlotType_HelmetEquipemtSlot, helmetRes,
               BackpackUtils.GetEquipmentHelmetLevel, "lastHelmetWrite")
    end)
    return applied, found
end

function F.matchApplyEquipmentSkin(char, bagRes, helmetRes)
    bagRes = tonumber(bagRes) or 0
    helmetRes = tonumber(helmetRes) or 0
    if bagRes <= 0 and helmetRes <= 0 then return true end
    local comp = char.CharacterAvatarComp2_BP
    if not slua.isValid(comp) then return false end

    local applied, found = F.applyEquipSkinToComp(comp, bagRes, helmetRes)

    if applied then
        pcall(function()
            if comp.OnRep_BodySlotStateChanged then comp:OnRep_BodySlotStateChanged() end
        end)
        return true
    end
    return found
end

function F.hookEquipmentRectify()
    _G.AddOutfitEquipRectifyFn = function(self)
        pcall(function()
            if self.IsLobbyActor and self:IsLobbyActor() then return end
            if not (self.IsSelf and self:IsSelf()) then return end
            local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
            local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
            if (tonumber(bagRes) or 0) <= 0 and (tonumber(helmetRes) or 0) <= 0 then return end
            F.applyEquipSkinToComp(self, bagRes, helmetRes)
        end)
    end
    pcall(function()
        local MCAC = require("GameLua.Mod.TPlan.Component.MetroCharacterAvatarComponent")
        if MCAC._AddOutfitRectifyHooked then return end
        MCAC._AddOutfitRectifyHooked = true
        local o = MCAC.ProcessClientAvatarRectify
        MCAC.ProcessClientAvatarRectify = function(self)
            o(self)
            if _G.AddOutfitEquipRectifyFn then _G.AddOutfitEquipRectifyFn(self) end
        end
    end)
end

function F.hookBackpackValid()
    if _G.DEV_WARDROBE_BP_HOOKED then return end
    _G.DEV_WARDROBE_BP_HOOKED = true
    pcall(function()
        local BU = import("BackpackUtils")
        if BU and BU.GetBPIDByResID then
            local orig = BU.GetBPIDByResID
            BU.GetBPIDByResID = function(resID)
                resID = tonumber(resID)
                if resID and F.isInjectedRes(resID) then
                    local bp = orig(resID)
                    if bp and bp > 0 then return bp end
                    return resID
                end
                return orig(resID)
            end
        end
    end)
    pcall(function()
        local AU = import("AvatarUtils")
        if AU and AU.GetBPIDByResID then
            local orig = AU.GetBPIDByResID
            AU.GetBPIDByResID = function(resID, ...)
                resID = tonumber(resID)
                if resID and F.isInjectedRes(resID) then
                    local bp = orig(resID, ...)
                    if bp and bp > 0 then return bp end
                    return resID
                end
                return orig(resID, ...)
            end
        end
    end)
end


    function F.hookEquipMapping()
        pcall(function()
            if DataMgr and not DataMgr._lava_equip_map_hooked then
                DataMgr._lava_equip_map_hooked = true
                local orig = DataMgr.GetEquipmentItemIDByResID
                DataMgr.GetEquipmentItemIDByResID = function(level, itemResID)
                    -- [SỬA LỖI SKIN REAL] Nếu công tắc TẮT, ép game dùng hàm gốc để giữ lại Skin Mũ/Balo thật!
                    if not _G.LexusConfig.ModSkin then
                        if orig then return orig(level, itemResID) end
                        return 0
                    end

                    level, itemResID = tonumber(level) or 3, tonumber(itemResID)
                    local catalogRes = F.normalizeEquipCatalogRes(itemResID)
                    local r = orig(level, catalogRes)
                    if r and r > 0 then return r end
                    
                    if F.isInjectedIns(itemResID) then
                        local resID = R.insToRes[itemResID]
                        if resID then return F.levelSkinID(resID, level) end
                    end
                    if F.isInjectedRes(itemResID) then
                        return F.levelSkinID(itemResID, level)
                    end
                    return r or 0
                end
            end
        end)
        pcall(function()
            local CAC = require("GameLua.Mod.Library.GamePlay.Avatar.Component.CharacterAvatarComponent")
            if CAC._lava_equip_skin_hooked then return end
            CAC._lava_equip_skin_hooked = true
            local orig3 = CAC.GetEquipmentSkinItemID
            CAC.GetEquipmentSkinItemID = function(self, InItemID)
                if self.IsSelf and not self:IsSelf() then return orig3(self, InItemID) end
                
                -- [SỬA LỖI SKIN REAL] Trả về Skin thật của Game nếu ModSkin tắt
                if not _G.LexusConfig.ModSkin then return orig3(self, InItemID) end

                local cch = F.cache()
                InItemID = tonumber(InItemID) or 0

                local function tryGetSkin(catalogRes)
                    if not catalogRes or catalogRes <= 0 then return 0 end
                    catalogRes = F.normalizeEquipCatalogRes(catalogRes)
                    local skin = F.resolveMatchEquipSkin(catalogRes, InItemID)
                    if skin > 0 then return skin end
                    for lvl = 1, 3 do
                        local s = F.mapEquipSkinRes(catalogRes, lvl)
                        if s > 0 then return s end
                    end
                    return 0
                end

                local origResult = orig3(self, InItemID)
                if origResult and origResult > 0 and origResult ~= InItemID then return origResult end

                local isHelmetQuery = GAME_HELMET_LEVEL[InItemID] ~= nil or (InItemID >= 502001 and InItemID <= 502999)
                local isBagQuery = GAME_BAG_LEVEL[InItemID] ~= nil or (InItemID >= 501001 and InItemID <= 501999)
                local char = F.getLocalChar()

                if isHelmetQuery and cch.helmetRes and cch.helmetRes > 0 then
                    if char and F.isWearingEquip(char, "helmet") then
                        local skin = tryGetSkin(cch.helmetRes)
                        if skin > 0 then return skin end
                    end
                end
                if isBagQuery and cch.bagRes and cch.bagRes > 0 then
                    if char and F.isWearingEquip(char, "bag") then
                        local skin = tryGetSkin(cch.bagRes)
                        if skin > 0 then return skin end
                    end
                end
                return origResult
            end
            
            local origEquipFinish = CAC.OnAvatarEquipFinish
            CAC.OnAvatarEquipFinish = function(self, slotType, isEquipped, itemID)
                if origEquipFinish then origEquipFinish(self, slotType, isEquipped, itemID) end
                if not isEquipped then return end
                if not self.IsSelf or not self:IsSelf() then return end
                
                if not _G.LexusConfig.ModSkin then return end -- Ngừng load giao diện Mod nếu tắt

                pcall(function()
                    if self.IsLobbyActor and self:IsLobbyActor() then return end
                    local EAvatarSlotType = import("EAvatarSlotType")
                    local cch = F.cache()
                    local isHelmet = slotType == EAvatarSlotType.EAvatarSlotType_HelmetEquipemtSlot
                    local isBag = slotType == EAvatarSlotType.EAvatarSlotType_BackpackEquipemtSlot
                    if (isHelmet and cch.helmetRes and cch.helmetRes > 0)
                        or (isBag and cch.bagRes and cch.bagRes > 0) then
                        local owner = self.GetOwner and self:GetOwner()
                        if owner and slua.isValid(owner) and owner.AddGameTimer then
                            owner:AddGameTimer(0.25, false, function()
                                if slua.isValid(owner) then F.matchApplyEquipSkins(owner) end
                            end)
                        end
                    end
                    F.applyMatchEquipAvatarToController()
                end)
            end
        end)
    end

function F.applyAirborneSlots(char, forceInAir)
    local comp = F.getAvatarComp2(char)
    if not comp or not slua.isValid(comp) then return false end
    pcall(function() F.syncAirborneToDataMgr() end)
    local inAir = forceInAir == true or F.isCharacterAirborne(char)
    local any = false
    local paraRes = F.getDesiredParachuteRes()
    if paraRes and paraRes > 0 then
        any = true
        if not F.isResourcesReady(paraRes) then F.requestResourceDownload(paraRes) end
        F.setMakeSkin(comp, paraRes, F.CUST_SLOT.ParachuteEquipemtSlot, { inAir = inAir })
    end
    local gliderRes = F.getDesiredGliderRes()
    if gliderRes and gliderRes > 0 then
        any = true
        if not F.isResourcesReady(gliderRes) then F.requestResourceDownload(gliderRes) end
        F.setMakeSkin(comp, gliderRes, F.CUST_SLOT.GlideEquipemtSlot, { inAir = inAir })
    end
    return any
end

function F.matchApplyBodyWear(char)
    local pieces = {}
    if not F.getDesiredOutfit() then
        pieces[#pieces + 1] = {
            F.getDesiredWear("tshirtRes", "tshirtRes", "AddOutfitLastLobbyTshirtRes", F.syncBodyCacheFromLobby),
            F.CUST_SLOT.ClothesEquipemtSlot, "تيشرت",
        }
    end
    pieces[#pieces + 1] = { F.getDesiredWear("pantsRes", "pantsRes", "AddOutfitLastLobbyPantsRes", F.syncBodyCacheFromLobby), F.CUST_SLOT.PantsEquipemtSlot, "سروال" }
    pieces[#pieces + 1] = { F.getDesiredWear("shoesRes", "shoesRes", "AddOutfitLastLobbyShoesRes", F.syncBodyCacheFromLobby), F.CUST_SLOT.ShoesEquipemtSlot, "حذاء" }
    pieces[#pieces + 1] = { F.getDesiredWear("glovesRes", "glovesRes", "AddOutfitLastLobbyGlovesRes", F.syncBodyCacheFromLobby), F.CUST_SLOT.HandEffectEquipemtSlot, "قفازات" }
    local any, okAll = false, true
    for _, p in ipairs(pieces) do
        local res, slot, label = p[1], p[2], p[3]
        if res and res > 0 then
            any = true
            okAll = F.matchApplyWearItem(char, res, slot, label) and okAll
        end
    end
    local anyAir = F.applyAirborneSlots(char, false)
    if anyAir then any = true end
    local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
    local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
    if (tonumber(bagRes) or 0) > 0 or (tonumber(helmetRes) or 0) > 0 then
        any = true
        okAll = F.matchApplyEquipmentSkin(char, bagRes, helmetRes) and okAll
    end
    return not any or okAll
end

function F.matchApplyAllSlots(char)
    if not char then return false end
    F.syncGlobalWearSkins()
    local comp = F.getAvatarComp2(char)
    if not comp then return false end

    local entries = {}
    local function add(skin, slot)
        skin = tonumber(skin)
        if skin and skin > 0 and slot then entries[#entries + 1] = { skin, slot } end
    end
    add(_G.HatSkin, F.CUST_SLOT.HatEquipemtSlot)
    add(_G.SuitSkin, F.CUST_SLOT.ClothesEquipemtSlot)
    add(_G.PantsSkin, F.CUST_SLOT.PantsEquipemtSlot)
    add(_G.ShoesSkin, F.CUST_SLOT.ShoesEquipemtSlot)
    add(_G.GlovesSkin, F.CUST_SLOT.HandEffectEquipemtSlot)
    add(_G.MaskSkin, F.CUST_SLOT.FaceEquipemtSlot)
    add(_G.GlassSkin, F.CUST_SLOT.GlassEquipemtSlot)

    local ok = false
    if #entries > 0 then
        ok = F.applySlotSkinBatch(comp, entries, { forceRep = true })
        if not ok then
            for _, e in ipairs(entries) do
                if F.setMakeSkin(comp, e[1], e[2], { allowPutOn = true }) then ok = true end
            end
        end
    end

    F.applyAirborneSlots(char, false)

    local bagRes = F.getDesiredWear("bagRes", "bagRes", "AddOutfitLastLobbyBagRes", F.syncBodyCacheFromLobby)
    local helmetRes = F.getDesiredWear("helmetRes", "helmetRes", "AddOutfitLastLobbyHelmetRes", F.syncBodyCacheFromLobby)
    if (tonumber(bagRes) or 0) > 0 or (tonumber(helmetRes) or 0) > 0 then
        ok = F.matchApplyEquipmentSkin(char, bagRes, helmetRes) or ok
    end

    return ok or #entries == 0
end

function F.matchApplyHat(char)
    local hatRes = tonumber(F.getDesiredHat())
    if not hatRes or hatRes <= 0 then return true end
    char = char or F.getLocalChar()
    if not char then return false end
    local comp = F.getAvatarComp2(char)
    if not comp then return false end
    local slotID = F.CUST_SLOT.HatEquipemtSlot
    local ok = false
    pcall(function()
        local net = comp.NetAvatarData
        if not net then return end
        local applyData = net.SlotSyncData
        if not applyData or not slua.isValid(applyData) then return end
        local found = false
        for i = 0, applyData:Num() - 1 do
            local equipment = applyData:Get(i)
            if equipment and equipment.SlotID == slotID then
                found = true
                local cur = tonumber(equipment.ItemId) or tonumber(equipment.ItemID) or 0
                if cur ~= hatRes then
                    F.ensureSkinDownload(hatRes)
                    equipment.ItemId = hatRes
                    if equipment.ItemID ~= nil then equipment.ItemID = hatRes end
                    if equipment.FakeItemID ~= nil then equipment.FakeItemID = hatRes end
                    applyData:Set(i, equipment)
                end
                ok = true
                break
            end
        end
        if not found then
            F.ensureSkinDownload(hatRes)
            local ESyncOperation = import("ESyncOperation")
            local entry = import("AvatarSyncData")()
            entry.SlotID = slotID
            entry.ItemId = hatRes
            entry.ItemID = hatRes
            entry.FakeItemID = hatRes
            entry.OperationType = ESyncOperation.PutOn
            applyData:Add(entry)
            ok = true
        end
        
    end)
    return ok
end

local _avatarItemsRegistered = false

function F.getDesiredWeaponSkins()
    if PERF.desiredSkins then return PERF.desiredSkins end
    F.syncWeaponCacheFromLobby()
    local out, seen = {}, {}
    local function add(res)
        res = tonumber(res)
        if res and res > 0 and not seen[res] then seen[res] = true; out[#out+1] = res end
    end
    for wid, w in pairs(F.cache().weapons) do
        if wid ~= MELEE_ID and w.resID then add(w.resID) end
    end
    if MATCH_CONFIG.weaponSkins then
        for _, res in pairs(MATCH_CONFIG.weaponSkins) do add(res) end
    end
    PERF.desiredSkins = out
    return out
end

function F._cacheSkinTarget(weaponResID, skin)
    if skin and skin > 0 then PERF.skinTarget[weaponResID] = skin else PERF.skinTarget[weaponResID] = 0 end
    return skin
end

local GUN_MASTER_SYN_SLOT = 7

function F.findSkinSlotInSynData(weapon)
    if not slua.isValid(weapon) then return GUN_MASTER_SYN_SLOT, 0 end
    local arr = weapon.synData
    if not arr or not slua.isValid(arr) then return GUN_MASTER_SYN_SLOT, 0 end
    local count = 0
    pcall(function() count = arr:Num() end)
    for i = 0, math.min(count - 1, 15) do
        local ok2, att = pcall(function() return arr:Get(i) end)
        if ok2 and att then
            local ok3, defRef = pcall(slua.IndexReference, att, "defineID")
            if ok3 and defRef then
                local tid = 0
                pcall(function() tid = tonumber(defRef.TypeSpecificID) or 0 end)
                if tid >= 1000000 then
                    return i, tid
                end
            end
        end
    end
    return GUN_MASTER_SYN_SLOT, 0
end

function F.resolveWeaponTypeID(weaponResID)
    weaponResID = tonumber(weaponResID) or 0
    if weaponResID <= 0 then return 0 end
    local found = 0
    pcall(function()
        local wc = CDataTable.GetTableData("WeaponConfig", weaponResID)
        if wc then found = tonumber(wc.WeaponID or wc.WeaponId or wc.weaponID or 0) end
    end)
    if found > 0 then return found end
    pcall(function()
        local ic = CDataTable.GetTableData("Item", weaponResID)
        if ic then found = tonumber(ic.WeaponID or ic.weaponId or 0) end
    end)
    return found > 0 and found or weaponResID
end

function F.findTargetSkinForWeaponRes(weaponResID)
    weaponResID = tonumber(weaponResID) or 0
    if weaponResID <= 0 then return nil end
    local cached = PERF.skinTarget[weaponResID]
    if cached ~= nil then return cached == 0 and nil or cached end

    local memSkin = F.getMatchWeaponSkin(weaponResID)
    if memSkin then return F._cacheSkinTarget(weaponResID, memSkin) end
    local typeID = F.resolveWeaponTypeID(weaponResID)
    if typeID > 0 and typeID ~= weaponResID then
        memSkin = F.getMatchWeaponSkin(typeID)
        if memSkin then return F._cacheSkinTarget(weaponResID, memSkin) end
    end

    if MATCH_CONFIG.weaponSkins and MATCH_CONFIG.weaponSkins[weaponResID] then
        local fixed = tonumber(MATCH_CONFIG.weaponSkins[weaponResID])
        if fixed and fixed > 0 then return F._cacheSkinTarget(weaponResID, fixed) end
    end

    for _, skinRes in ipairs(F.getDesiredWeaponSkins()) do
        local wid = F.weaponIdFromSkin(skinRes)
        if wid and tonumber(wid) == weaponResID then return F._cacheSkinTarget(weaponResID, skinRes) end
    end

    local typeID = F.resolveWeaponTypeID(weaponResID)
    if typeID > 0 and typeID ~= weaponResID then
        if MATCH_CONFIG.weaponSkins and MATCH_CONFIG.weaponSkins[typeID] then
            local fixed = tonumber(MATCH_CONFIG.weaponSkins[typeID])
            if fixed and fixed > 0 then return F._cacheSkinTarget(weaponResID, fixed) end
        end
        for _, skinRes in ipairs(F.getDesiredWeaponSkins()) do
            local wid = F.weaponIdFromSkin(skinRes)
            if wid and tonumber(wid) == typeID then return F._cacheSkinTarget(weaponResID, skinRes) end
        end
    end

    local avatarMatch = nil
    pcall(function()
        local AU = import("AvatarUtils")
        local weaponBase = AU.GetWeaponAvatarParentID(AU.GetBPIDByResID(weaponResID), false)
        if not weaponBase or weaponBase <= 0 then return end
        for _, skinRes in ipairs(F.getDesiredWeaponSkins()) do
            local skinBase = AU.GetWeaponAvatarParentID(AU.GetBPIDByResID(skinRes), false)
            if skinBase and skinBase > 0 and skinBase == weaponBase then
                avatarMatch = skinRes
                return
            end
        end
    end)
    if avatarMatch then return F._cacheSkinTarget(weaponResID, avatarMatch) end

    local c = F.cfg(weaponResID)
    local st = F.subType(c)
    if st and GUN_SUB[st] and MATCH_CONFIG.weaponSkins then
        for _, skinRes in pairs(MATCH_CONFIG.weaponSkins) do
            local skinWid = F.weaponIdFromSkin(skinRes)
            if skinWid then
                local sc = F.cfg(tonumber(skinWid))
                if sc and F.subType(sc) == st then return F._cacheSkinTarget(weaponResID, skinRes) end
            end
            local sc = F.cfg(skinRes)
            if sc and GUN_SUB[F.subType(sc)] and F.subType(sc) == st then return F._cacheSkinTarget(weaponResID, skinRes) end
        end
    end

    PERF.skinTarget[weaponResID] = 0
    return nil
end

function F.getSynMasterSkinID(weapon)
    if not slua.isValid(weapon) then return 0 end
    local id = 0
    pcall(function()
        local slot, tid = F.findSkinSlotInSynData(weapon)
        id = tid
        if id == 0 then
            local arr = weapon.synData
            if not arr or not slua.isValid(arr) then return end
            local att = arr:Get(GUN_MASTER_SYN_SLOT)
            if not att then return end
            id = slua.IndexReference(att, "defineID").TypeSpecificID or 0
        end
    end)
    return id
end

_G.AddOutfitSkinIdMappings = _G.AddOutfitSkinIdMappings or {}
_G.AddOutfitLastAppliedSkin = _G.AddOutfitLastAppliedSkin or {}

function F.buildSkinMappings()
    if not PERF.mappingsDirty then return end
    F.syncWeaponCacheFromLobby()
    PERF.mappingsDirty = false
    local m = _G.AddOutfitSkinIdMappings
    for k in pairs(m) do m[k] = nil end
    for wid, w in pairs(F.cache().weapons) do
        wid = tonumber(wid)
        if wid and w.resID and w.resID > 0 then
            m[wid] = { tonumber(w.resID) }
        end
    end
    if MATCH_CONFIG.weaponSkins then
        for weaponKey, skinRes in pairs(MATCH_CONFIG.weaponSkins) do
            weaponKey = tonumber(weaponKey)
            skinRes = tonumber(skinRes)
            if weaponKey and skinRes and skinRes > 0 and not m[weaponKey] then
                m[weaponKey] = { skinRes }
            end
        end
    end
end

function F.get_skin_id(currentGunId, maxIt)
    currentGunId = tonumber(currentGunId) or 0
    maxIt = tonumber(maxIt) or 0
    if currentGunId <= 0 and maxIt <= 0 then return 0 end
    F.buildSkinMappings()
    if maxIt > 0 then
        local fromMem = F.getMatchWeaponSkin(maxIt)
        if fromMem then return fromMem end
    end
    local fromMem2 = F.getMatchWeaponSkin(F.resolveWeaponTypeID(currentGunId))
    if fromMem2 then return fromMem2 end
    local m = _G.AddOutfitSkinIdMappings
    if maxIt > 0 and m[maxIt] and m[maxIt][1] then return tonumber(m[maxIt][1]) end
    local list = m[currentGunId]
    if list and list[1] then return tonumber(list[1]) end
    local typeId = F.resolveWeaponTypeID(currentGunId)
    if typeId > 0 and m[typeId] and m[typeId][1] then return tonumber(m[typeId][1]) end
    local target = F.findTargetSkinForWeaponRes(maxIt > 0 and maxIt or currentGunId)
    if target then return target end
    return currentGunId
end

function F.applySkinToWeaponRef(CurWeapon)
    -- [CHỐT CHẶN 100%] Từ chối mọi yêu cầu vẽ Skin Súng nếu công tắc tắt
    if not _G.LexusConfig.ModSkin then return false end
    
    if not slua.isValid(CurWeapon) then return false end
    local AttachmentArray = CurWeapon.synData
    if not AttachmentArray or not slua.isValid(AttachmentArray) then return false end

    local AttachmentData = AttachmentArray:Get(GUN_MASTER_SYN_SLOT)
    if not AttachmentData then return false end

    local current_gunid = 0
    pcall(function() current_gunid = slua.IndexReference(AttachmentData, "defineID").TypeSpecificID or 0 end)
    if not current_gunid or current_gunid <= 0 then return false end

    local MaxIt = 0
    pcall(function()
        if CurWeapon.GetWeaponID then MaxIt = CurWeapon:GetWeaponID() end
        if MaxIt <= 0 then MaxIt = CurWeapon:GetItemDefineID().TypeSpecificID end
    end)
    MaxIt = tonumber(MaxIt) or 0
    local tmp_id = F.get_skin_id(current_gunid, MaxIt)
    tmp_id = tonumber(tmp_id) or 0
    if tmp_id <= 0 or MaxIt <= 0 then return false end
    
    local changedAny = false

    -- LOGIC 1: LẤY ID HÌNH ẢNH ĐANG HIỂN THỊ THỰC TẾ
    local wac = CurWeapon.WeaponAvatarComponent
    local currentVisualID = 0
    if slua.isValid(wac) then currentVisualID = wac.CachedLoadedID or 0 end

    -- NẾU SÚNG CHÍNH CHƯA PHẢI LÀ SKIN VIP -> THAY ĐỔI DATA
    if currentVisualID ~= tmp_id then
        changedAny = true
        pcall(function()
            local defRef = slua.IndexReference(AttachmentData, "defineID")
            defRef.TypeSpecificID = tmp_id
            local c0 = F.cfg(tmp_id)
            if c0 and c0.ItemType and defRef.Type ~= nil then defRef.Type = c0.ItemType end
            AttachmentData.operationType = 0
            AttachmentArray:Set(GUN_MASTER_SYN_SLOT, AttachmentData)
        end)
    end

    -- LOGIC 2: XỬ LÝ PHỤ KIỆN (ATTACHMENTS)
    if _G.LexusConfig.SkinAttachment and tmp_id >= 1000000 then
        local dynamicAttachMap = nil
        pcall(function() dynamicAttachMap = F.getDynamicAttachmentSkinMap(tmp_id) end)
        local attachSkinConfig = (_G.VIP_Attachments and _G.VIP_Attachments[tmp_id]) or nil
        local baseAttachMap = _G.BaseAttachToIndex

        if dynamicAttachMap or attachSkinConfig then
            -- Quét tới slot 9 để bao gồm cả khiên súng DP28, M249...
            for AttachIdx = 0, 9 do
                if AttachIdx ~= 7 then -- Bỏ qua slot 7 vì là thân súng (Master Gun)
                    pcall(function()
                        local attachData = AttachmentArray:Get(AttachIdx)
                        if attachData then
                            local defineIDRef = slua.IndexReference(attachData, "defineID")
                            if defineIDRef then
                                local attachmentId = defineIDRef.TypeSpecificID
                                if attachmentId and attachmentId > 0 then
                                    local baseAttId = attachmentId
                                    if baseAttId > 1000000 then
                                        local strId = tostring(baseAttId)
                                        if #strId >= 9 then baseAttId = tonumber(string.sub(strId, 2, 7)) or baseAttId end
                                    end

                                    local targetAttachId = 0
                                    if dynamicAttachMap then
                                        targetAttachId = dynamicAttachMap[baseAttId] or 0
                                    end
                                    if (not targetAttachId or targetAttachId <= 0) and attachSkinConfig and baseAttachMap then
                                        local mapIndex = baseAttachMap[baseAttId]
                                        if mapIndex then
                                            targetAttachId = attachSkinConfig[mapIndex] or 0
                                        end
                                    end

                                    if targetAttachId and targetAttachId > 0 and targetAttachId ~= attachmentId then
                                        defineIDRef.TypeSpecificID = targetAttachId
                                        attachData.defineID = defineIDRef
                                        AttachmentArray:Set(AttachIdx, attachData)
                                        changedAny = true
                                        
                                        -- Xóa cache Phụ kiện cũ để game Load phụ kiện VIP
                                        if slua.isValid(wac) then
                                            if wac.ClearMeshPathCacheBySlot then wac:ClearMeshPathCacheBySlot(AttachIdx) end
                                            if wac.ClearMeshBySlot then wac:ClearMeshBySlot(AttachIdx, true, true) end
                                        end
                                    end
                                end
                            end
                        end
                    end)
                end
            end
        end
    end

    -- [FIX VIP] LUÔN GHI NHỚ SKIN ĐANG ÁP (KỂ CẢ KHI MESH ĐÃ ĐÚNG) ĐỂ BALO ĐỒNG BỘ
    if tmp_id > 1000000 and MaxIt > 0 then
        _G.AddOutfitLastAppliedSkin = _G.AddOutfitLastAppliedSkin or {}
        _G.AddOutfitLastAppliedSkin[MaxIt] = tmp_id
    end

    -- LOGIC 3: LỆNH THẦN THÁNH ÉP GAME VẼ LẠI MESH NGAY TRÊN TAY
    if changedAny then
        pcall(function()
            if slua.isValid(wac) then
                -- Nếu là súng mới nhặt, xóa cái vỏ súng cũ kĩ đi
                if currentVisualID ~= tmp_id then
                    if wac.ClearMeshPathCacheBySlot then wac:ClearMeshPathCacheBySlot(0) end
                    if wac.ClearMeshBySlot then wac:ClearMeshBySlot(0, true, true) end
                end
                
                if CurWeapon.DelayHandleAvatarMeshChanged then
                    CurWeapon:DelayHandleAvatarMeshChanged()
                end
                if wac.ReloadAllEquippedAvatar then
                    wac:ReloadAllEquippedAvatar(1) 
                end
            end
        end)
        _G.AddOutfitLastAppliedSkin[MaxIt] = tmp_id
        return true
    end
    
    return false
end

function _G.equip_weapon_avatar(uCharacter)
    if not uCharacter or not slua.isValid(uCharacter) then return false end
    F.buildSkinMappings()
    local WeaponManager = uCharacter:GetWeaponManager()
    if not WeaponManager or not slua.isValid(WeaponManager) then return false end
    local uWeaponList = WeaponManager:GetAllInventoryWeaponList(false)
    if not uWeaponList or not slua.isValid(uWeaponList) then return false end

    local appliedAny = false
    for i = 0, uWeaponList:Num() - 1 do
        local CurWeapon = uWeaponList:Get(i)
        if slua.isValid(CurWeapon) and F.applySkinToWeaponRef(CurWeapon) then
            appliedAny = true
        end
    end
    return appliedAny
end

function F.equipWeaponAvatarSynData(char)
    return _G.equip_weapon_avatar(char)
end

F.applySkinToWeapon = F.applySkinToWeaponRef

function F.registerWeaponAvatarItems(char)
    local pc = char.GetPlayerControllerSafety and char:GetPlayerControllerSafety()
    if not slua.isValid(pc) then return false end
    local AU = import("AvatarUtils")
    local BU = import("BackpackUtils")
    local addedCount = 0

    for _, resID in ipairs(F.getDesiredWeaponSkins()) do
        local doneDirect = false
        pcall(function()
            if pc.AddWeaponAvatarItem then
                pc:AddWeaponAvatarItem(tonumber(resID))
                doneDirect = true
                addedCount = addedCount + 1
            end
        end)
        if not doneDirect then
            pcall(function()
                local skinBPID = BU.GetBPIDByResID(tonumber(resID))
                local arr = slua.Array(UEnums.EPropertyClass.Int)
                local parents = AU.GetWeaponAvatarParentIDList(skinBPID, arr, false)
                if parents and parents.Num and parents:Num() > 0 and pc.WeaponAvatarItemList then
                    for _, parentID in pairs(parents) do
                        pc.WeaponAvatarItemList:Add(parentID, skinBPID)
                    end
                    addedCount = addedCount + 1
                end
            end)
        end
    end

    if addedCount == 0 then return false end

    pcall(function() if pc.InitWeaponAvatarItems then pc:InitWeaponAvatarItems() end end)
    pcall(function() if pc.OnWeaponAvatarUpdate then pc:OnWeaponAvatarUpdate() end end)
    return true
end

function F.reloadCurrentWeaponAvatar(char)
    pcall(function()
        local weapon = char.GetCurrentWeapon and char:GetCurrentWeapon()
        if not slua.isValid(weapon) then return end
        local wac = weapon.WeaponAvatarComponent
        if slua.isValid(wac) then
            local ES = import("EWeaponAttachmentSocketType")
            pcall(function() wac:ClearMeshPathCacheBySlot(ES.MasterGun) end)
            pcall(function() wac:ClearMeshBySlot(ES.MasterGun, true, true) end)
        end
        if weapon.DelayHandleAvatarMeshChanged then
            weapon:DelayHandleAvatarMeshChanged()
        elseif slua.isValid(wac) and wac.ReloadAllEquippedAvatar then
            local ESlotDescDiff = import("ESlotDescDiff")
            wac:ReloadAllEquippedAvatar(ESlotDescDiff.MeshDiff)
        end
    end)
end

local _weaponDiagDone = false
local _weaponApplied = false
local _lastWeaponResID = 0
local _weaponSpawnHooked = false

function F.onWeaponLuaInit(_, _, weapon)
    -- [FIX VIP] Ngăn không cho súng load Skin khi vừa cầm lên nếu đã tắt
    if not _G.LexusConfig.ModSkin then return end
    
    if not weapon or not slua.isValid(weapon) then return end
    local char = F.getLocalChar()
    if not char then return end
    local owner = nil
    pcall(function()
        if weapon.GetOwnerPawn then owner = weapon:GetOwnerPawn() end
    end)
    if not slua.isValid(owner) or owner ~= char then return end
    pcall(function()
        char:AddGameTimer(0.15, false, function()
            local c = F.getLocalChar()
            if c and slua.isValid(weapon) then
                F.applySkinToWeapon(weapon)
                _weaponApplied = false
            end
        end)
    end)
end

function F.hookWeaponSpawn()
    if _weaponSpawnHooked then return end
    pcall(function()
        if EventSystem and EventSystem.registEvent and EVENTTYPE_PLAYEREVENT_WEAPON and EVENTID_PLAYEREVENT_WEAPON_LUA_INIT then
            EventSystem:registEvent(EVENTTYPE_PLAYEREVENT_WEAPON, EVENTID_PLAYEREVENT_WEAPON_LUA_INIT, onWeaponLuaInit)
            _weaponSpawnHooked = true
        end
    end)
end

function F.matchApplyWeaponSkin(char)
    if not _avatarItemsRegistered then
        _avatarItemsRegistered = F.registerWeaponAvatarItems(char)
    end

    local curWeapon = char.GetCurrentWeapon and char:GetCurrentWeapon()
    if not slua.isValid(curWeapon) then return false end

    local currentVisualID = 0
    pcall(function()
        local wac = curWeapon.WeaponAvatarComponent
        if slua.isValid(wac) then currentVisualID = wac.CachedLoadedID or 0 end
    end)

    local curWeaponResID = 0
    pcall(function() curWeaponResID = curWeapon:GetItemDefineID().TypeSpecificID end)
    local targetSkin = F.findTargetSkinForWeaponRes(curWeaponResID) or curWeaponResID

    local isVisualMatched = false
    if currentVisualID > 0 and currentVisualID == targetSkin then
        isVisualMatched = true
    end

    -- [HỆ THỐNG SMART WATCHER V3] Quét toàn bộ Súng trên tay & Súng trong Balo
    if not _G.SmartWeaponWatcherActive then
        _G.SmartWeaponWatcherActive = true
        pcall(function()
            local ticker = require("common.time_ticker")
            if ticker and ticker.AddTimerLoop then
                ticker.AddTimerLoop(0, function()
                    if not _G.LexusConfig.ModSkin then return end
                    
                    -- [CỜ NGỦ ĐÔNG IN-GAME]: Nếu đã ra Sảnh -> Ngủ luôn, không chạy gì hết!
                    if _G.AddOutfit and not _G.AddOutfit.isInRealMatch() then return end
                    
                    local pController = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
                    if not pController or not slua.isValid(pController) then return end
                    local pChar = pController:GetPlayerCharacterSafety()
                    if not pChar or not slua.isValid(pChar) then return end
                    
                    -- Thay vì chỉ lấy súng trên tay, lấy luôn KHO VŨ KHÍ (Weapon Manager)
                    local WeaponManager = pChar:GetWeaponManager()
                    if not WeaponManager or not slua.isValid(WeaponManager) then return end
                    local uWeaponList = WeaponManager:GetAllInventoryWeaponList(false)
                    if not uWeaponList or not slua.isValid(uWeaponList) then return end
                    
                    local count = uWeaponList:Num()
                    -- Lặp qua từng khẩu súng bạn đang sở hữu (Súng 1, Súng 2, Lục, Dao)
                    for i = 0, count - 1 do
                        local wep = uWeaponList:Get(i)
                        if slua.isValid(wep) then
                            -- Kiểm tra data (synData) của súng xem đã là Data VIP chưa
                            local synSkinID = F.getSynMasterSkinID(wep)
                            local baseID = 0
                            pcall(function() baseID = wep:GetItemDefineID().TypeSpecificID end)
                            local tSkin = F.findTargetSkinForWeaponRes(baseID) or baseID
                            
                            -- NẾU DATA CHƯA PHẢI LÀ VIP -> Vừa lụm thẳng vào Balo -> Bắn lệnh Load ngầm!
                            -- HOẶC bật Skin Phụ Kiện -> Kiểm tra phụ kiện
                            -- apply فقط عند اختلاف السكن (مش كل فريم)
                            if tSkin and tSkin > 0 and synSkinID ~= tSkin then
                                if _G.AddOutfit and _G.AddOutfit.applySkinToWeapon then
                                    _G.AddOutfit.applySkinToWeapon(wep)
                                end
                            end
                        end
                    end
                end, -1, 2.0) 
            end
        end)
    end

    -- BÁO CÁO HOÀN THÀNH: Nếu súng cầm trên tay đã xong xuôi thì khóa luồng gốc của Engine
    if isVisualMatched and not _G.LexusConfig.SkinAttachment then
        _weaponApplied = true
        return true
    end

    F.buildSkinMappings()
    local okSyn = F.applySkinToWeapon(curWeapon)

    return okSyn
end

local _matchTimer = nil
local _matchWearDone = false

function F.startMatchWatcher(char)
    if _matchTimer or PERF.matchActive then return end
    PERF.matchActive = true
    local skipWear = PERF.wearDoneThisMatch
    _matchWearDone = skipWear
    _avatarItemsRegistered = false
    _weaponDiagDone = false
    _weaponApplied = false
    _lastWeaponResID = 0
    local elapsed = 0

    _matchTimer = char:AddGameTimer(MATCH_TICK_SEC, true, function()
        -- [FIX VIP] Nếu tắt Mod Skin thì dừng việc ép skin vào trận
        if not _G.LexusConfig.ModSkin then return end
        
        elapsed = elapsed + MATCH_TICK_SEC
        local cur = F.getLocalChar()
        if not cur or not slua.isValid(cur) then return end

        -- ملابس: إعادة دورية خفيفة داخل الماتش
        _G._matchWearTick = (_G._matchWearTick or 0) + 1
        if (not _matchWearDone) or (_G._matchWearTick % 2 == 0) then
            local okW = F.matchApplyAllSlots(cur)
            if okW then _matchWearDone = true end
        end
        _G._matchHatFaceTick = (_G._matchHatFaceTick or 0) + 1
        if (not _G._matchHatFaceDone) or (_G._matchHatFaceTick % 2 == 0) then
            pcall(function()
                if F.matchApplyHat then F.matchApplyHat(cur) end
                if F.matchApplyFaceWear then F.matchApplyFaceWear(cur) end
            end)
            if _matchWearDone then _G._matchHatFaceDone = true end
        end
        if not _weaponApplied or (_G._matchWearTick % 3 == 0) then
            local okWe = F.matchApplyWeaponSkin(cur)
            if okWe then _weaponApplied = true end
        end
        -- تريل داخل الماتش
        pcall(function()
            local Trail = _G.GoldenLeavesTrail
            if Trail and Trail.Enabled and Trail.Apply then Trail.Apply() end
        end)
        if F.isCharacterAirborne(cur) then
            F.applyAirborneSlots(cur, true)
        end

        if (_matchWearDone and _weaponApplied) or elapsed >= MATCH_MAX_SEC then
            if _matchWearDone then
                PERF.wearDoneThisMatch = true
            end
            if _matchTimer and cur.RemoveGameTimer then
                pcall(function() cur:RemoveGameTimer(_matchTimer) end)
            end
            _matchTimer = nil
            PERF.matchActive = false
        end
    end)
end

function F.stopMatchWatcher()
    if _matchTimer then
        pcall(function()
            local char = F.getLocalChar()
            if char and char.RemoveGameTimer then char:RemoveGameTimer(_matchTimer) end
        end)
        _matchTimer = nil
    end
    PERF.matchActive = false
    PERF.wearDoneThisMatch = false
    _matchWearDone = false
    _avatarItemsRegistered = false
    _weaponApplied = false
    _weaponDiagDone = false
    _lastWeaponResID = 0
end

function F.hookAirborneCache()
    if _G.AddOutfitAirborneHooked then return end
    _G.AddOutfitAirborneHooked = true
    pcall(function()
        if not EventSystem or not EventSystem.registEvent then return end
        if EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_ITEM_LIST then
            EventSystem:registEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_ITEM_LIST, function()
                F.syncAirborneCacheFromLobby()
            end)
        end
    end)
end

function F.hookPutOnRsp()
    pcall(function()
        local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
        local o = wl.on_puton_rsp
        wl.on_puton_rsp = function(self, res, item, olditem, index, extra)
            o(self, res, item, olditem, index, extra)
            if not item or not item.instid then return end
            local resID = tonumber(item.res_id)
            local insID = tonumber(item.instid)
            if not resID or not insID then return end
            local c = F.cfg(resID)
            local st = F.subType(c)
            if st == OUTFIT_SUB then
                F.saveEquip(resID, insID)
            elseif st == HAT_SUB or FACE_SUBS[st] or BODY_SUBS[st] or HELMET_SUBS[st]
                or st == PARACHUTE_SUB or F.isGlideRes(resID) or st == GLOVES_SUB then
                F.saveEquip(resID, insID)
            elseif F.isParachuteRes(resID) or F.isGlideRes(resID) then
                F.saveEquip(resID, insID)
            elseif HEAD_SUBS[st] then
                F.saveEquip(resID, insID)
            elseif GUN_SUB[st] then
                local wid = F.weaponIdFromSkin(resID)
                if wid then F.cacheWeaponSkinFromIns(wid, insID) end
            elseif st == MELEE_ID then
                F.cacheWeaponSkinFromIns(MELEE_ID, insID)
            elseif F.isInjectedIns(insID) then
                F.saveEquip(resID, insID)
            end
        end
    end)
end

function F.hookLobbyWeaponCache()
    if _G.AddOutfitLobbyWeaponCacheHooked then return end
    _G.AddOutfitLobbyWeaponCacheHooked = true
    pcall(function()
        local Arm = require("client.logic.armory.logic_armory")
        local oRsp = Arm.install_weapon_skin_rsp
        Arm.install_weapon_skin_rsp = function(client_data, errorCode, weapon_id, instanceID)
            oRsp(client_data, errorCode, weapon_id, instanceID)
            if (errorCode == 0 or errorCode == NET_OK) and F.isWeaponSkinIns(instanceID) then
                F.cacheWeaponSkinFromIns(weapon_id, instanceID)
            end
        end
        local oH = Arm.HandleWeaponSkinChange
        Arm.HandleWeaponSkinChange = function(client_data, weapon_id, instanceID)
            oH(client_data, weapon_id, instanceID)
            if F.isWeaponSkinIns(instanceID) then
                F.cacheWeaponSkinFromIns(weapon_id, instanceID)
            end
        end
    end)
    pcall(function()
        local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
        local o = wgl.on_put_on_weapon_wear_rsp
        wgl.on_put_on_weapon_wear_rsp = function(self, client_data, res, weapon_id, new_skin_id, extra_weapon_list)
            o(self, client_data, res, weapon_id, new_skin_id, extra_weapon_list)
            if res == 0 or res == NET_OK then
                F.cacheWeaponSkinFromIns(weapon_id, new_skin_id)
            end
        end
    end)
    pcall(function()
        if not EventSystem or not EventSystem.registEvent then return end
        if EVENTTYPE_WARDROBE and EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN then
            EventSystem:registEvent(EVENTTYPE_WARDROBE, EVENTID_WARDROBE_UPDATE_CURRENT_PUT_ON_GUN, function(_, _, resOrFlag, weapon_id)
                weapon_id = tonumber(weapon_id)
                if weapon_id and weapon_id > 0 then
                    pcall(function()
                        local wgl = require("client.slua.logic.wardrobe.logic_wardrobe_gun")
                        local insID = tonumber(wgl:GetSkinIdByWeaponID(weapon_id)) or 0
                        if insID > 0 then F.cacheWeaponSkinFromIns(weapon_id, insID) end
                    end)
                elseif tonumber(resOrFlag) and tonumber(resOrFlag) > 100000 then
                    pcall(function()
                        local wid = F.weaponIdFromSkin(resOrFlag)
                        if wid then
                            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                            local ins = wd.GetWardrobeInsIdByResId and wd:GetWardrobeInsIdByResId(resOrFlag)
                            if ins and ins > 0 then F.cacheWeaponSkinFromIns(wid, ins) end
                        end
                    end)
                end
            end)
        end
    end)
    pcall(function()
        local WRH = require("client.network.Protocol.WardRobeHandler")
        local oHeadReq = WRH.send_depot_set_head_show_req
        WRH.send_depot_set_head_show_req = function(insID)
            insID = tonumber(insID) or 0
            if insID > 0 and F.isInjectedIns(insID) then
                local wd = require("client.slua.logic.wardrobe.wardrobe_data")
                local d = wd:GetHallDepotItemDataByInsID(insID)
                if d and d.resID then
                    F.saveEquip(tonumber(d.resID), insID)
                end
                local fbd = require("client.slua.logic.wardrobe.fashionbag.fashionbag_data")
                fbd:SetHeadShow(insID)
                WRH.on_depot_set_head_show_rsp(NET_OK, insID)
                return
            end
            return oHeadReq(insID)
        end
        local oHead = WRH.on_depot_set_head_show_rsp
        WRH.on_depot_set_head_show_rsp = function(err_code, id)
            oHead(err_code, id)
            if err_code ~= 0 and err_code ~= NET_OK then return end
            id = tonumber(id) or 0
            if id <= 0 then return end
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            local d = wd:GetHallDepotItemDataByInsID(id)
            if d and d.resID then
                local st = tonumber(d.itemSubType or F.subType(F.cfg(d.resID)))
                if st == HAT_SUB or HELMET_SUBS[st] then
                    F.saveEquip(tonumber(d.resID), id)
                end
            end
        end
    end)
end

function F.hookWardrobePutOnReq()
    pcall(function()
        local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
        if wl._AddOutfitPutOnReqHooked then return end
        wl._AddOutfitPutOnReqHooked = true
        local oReq = wl.wardrobe_puton_req
        wl.wardrobe_puton_req = function(self, insID, extra)
            insID = tonumber(insID)
            F.ensureDepotItemValid(insID)
            if F.tryLocalWearByIns(insID) then return end
            return oReq(self, insID, extra)
        end
        if not wl._AddOutfitPutOnDataHooked then
            wl._AddOutfitPutOnDataHooked = true
            local oData = wl.wardrobe_puton_data_req
            wl.wardrobe_puton_data_req = function(self, itemData)
                if itemData then
                    local insID = tonumber(itemData.ins_id or itemData.insID)
                    local resID = tonumber(itemData.res_id or itemData.resID)
                    F.clearItemExpire(itemData, insID, resID)
                    F.ensureDepotItemValid(insID, resID)
                end
                return oData(self, itemData)
            end
        end
    end)
end

local _bootstrapNotified = false

function F.bootstrapMatch(char)
    char = char or F.getLocalChar()
    if not char or not slua.isValid(char) then return false end
    if PERF.matchActive then return true end
    local now = os.clock()
    if (now - PERF.lastBootstrapAt) < BOOTSTRAP_COOLDOWN then return false end
    PERF.lastBootstrapAt = now
    F.syncWeaponCacheFromLobby(true)
    F.applyPersistSlotsToCache()
    F.cleanArmoryPollution()
    F.syncGlobalWearSkins()
    F.syncAirborneToDataMgr()
    pcall(function() F.applyAirborneSlots(char, F.isCharacterAirborne(char)) end)
    F.syncVehicleCacheFromDataMgr()
    F.syncVehicleSlotsToDataMgr()
    pcall(function() F.applyVehicleSkinsToPC(F.getPC()) end)
    F.startVehicleSkinTicker()
    pcall(function()
        local v = F.getMatchVehicle()
        if slua.isValid(v) then F.autoApplyVehicleSkinOnEnter(v) end
    end)
    _weaponApplied = false
    _weaponDiagDone = false
    _matchApplied = false
    if not _bootstrapNotified then
        _bootstrapNotified = true
    end
    F.startMatchWatcher(char)
    return true
end

function F.hookMatchAvatar()
    pcall(function()
        local CAC = require("GameLua.Mod.Library.GamePlay.Avatar.Component.CharacterAvatarComponent")
        local o = CAC.OnAvatarAllMeshLoadedLua
        CAC.OnAvatarAllMeshLoadedLua = function(self)
            o(self)
            pcall(function()
                if self.IsLobbyActor and self:IsLobbyActor() then return end
                local isSelf = self.IsSelf and self:IsSelf()
                if not isSelf then return end
                if PERF.wearDoneThisMatch or PERF.matchActive then return end
                local char = F.getLocalChar()
                if char and char.AddGameTimer then
                    char:AddGameTimer(0.5, false, function() F.bootstrapMatch(char) end)
                end
            end)
        end
    end)
    pcall(function()
        local WAC = require("GameLua.Mod.Library.GamePlay.Avatar.Component.WeaponAvatarComponent")
        local oLoad = WAC.OnWeaponAvatarLoadedLua
        WAC.OnWeaponAvatarLoadedLua = function(self, slotID, definedID)
            oLoad(self, slotID, definedID)
            pcall(function()
                if self.IsLobbyActor and self:IsLobbyActor() then return end
                local isSelf = self.IsSelf and self:IsSelf()
                if not isSelf then return end
                local char = F.getLocalChar()
                if not char then return end
                _weaponApplied = false
                if not PERF.matchActive then F.bootstrapMatch(char)
                elseif char.AddGameTimer then
                    char:AddGameTimer(0.25, false, function()
                        local c = F.getLocalChar()
                        if c then F.matchApplyWeaponSkin(c) end
                    end)
                end
            end)
        end
    end)
end

function F.hookVehicleInfoInit()
    pcall(function()
        if DataMgr._AddOutfitVehInfoHooked then return end
        DataMgr._AddOutfitVehInfoHooked = true
        local orig = DataMgr.InitVehicleInfo
        DataMgr.InitVehicleInfo = function(vehicle_info, vst_skin)
            vehicle_info = F.mergeInjectedIntoVehicleSlotList(vehicle_info)
            orig(vehicle_info, vst_skin)
            F.later(0.15, function()
                F.reapplyVehicleSlotsFromConfig()
                F.reapplyHallThemeFromConfig()
                LOBBY.reapplyDone = false
                LOBBY.reapplyScheduled = false
                F.scheduleLobbyReapplyOnce()
            end)
        end
    end)
end

function F.hookVehicleSkinDataInit()
    pcall(function()
        if DataMgr._AddOutfitVehSkinDataHooked then return end
        DataMgr._AddOutfitVehSkinDataHooked = true
        local origInit = DataMgr.InitVehicleSkinData
        DataMgr.InitVehicleSkinData = function(data)
            data = F.mergeInjectedVehicleSkinTable(data)
            origInit(data)
            F.later(0.1, function()
                F.equipVehicleTypesFromConfig(PERSIST.configVehicleSlots)
            end)
        end
        local origUpd = DataMgr.UpdateVehicleSkin
        DataMgr.UpdateVehicleSkin = function(itemSubType, putOnId)
            origUpd(itemSubType, putOnId)
            if not _G.AddOutfitApplyingConfig and F.isInjectedIns(putOnId) then
                F.setLobbyVehicleManual(itemSubType, R.insToRes[putOnId], putOnId)
            end
        end
    end)
    pcall(function()
        local HallThemeUtils = require("client.logic.lobby.hall_theme_utils")
        if HallThemeUtils._AddOutfitLobbyVehHooked then return end
        HallThemeUtils._AddOutfitLobbyVehHooked = true
        local orig = HallThemeUtils.ProcPutOnVehicle
        HallThemeUtils.ProcPutOnVehicle = function(putOnItem, bShowVehicle)
            orig(putOnItem, bShowVehicle)
            if not _G.AddOutfitApplyingConfig and putOnItem then
                local ins = tonumber(putOnItem.instid)
                local res = tonumber(putOnItem.res_id)
                if ins and F.isInjectedIns(ins) then
                    F.setLobbyVehicleManual(F.vehicleSubType(res or R.insToRes[ins]), res or R.insToRes[ins], ins)
                end
            end
        end
    end)
end

function F.hookHallTheme()
    pcall(function()
        local HT = require("client.logic.lobby.hall_theme_utils")
        if HT._AddOutfitHallThemeHooked then return end
        HT._AddOutfitHallThemeHooked = true
        local orig = HT.ProcPutOnHallTheme
        HT.ProcPutOnHallTheme = function(putOnItem, putOffItem)
            orig(putOnItem, putOffItem)
            if not _G.AddOutfitApplyingTheme and putOnItem then
                local ins = tonumber(putOnItem.instid)
                local res = tonumber(putOnItem.res_id)
                if ins and F.isInjectedIns(ins) then
                    F.setHallThemeManual(res or R.insToRes[ins], ins)
                end
            end
        end
    end)
end

function F.hookGarageTheme()
    pcall(function()
        local TeamupHandler = require("client.network.Protocol.TeamupHandler")
        local ModuleManager = require("client.module_framework.ModuleManager")
        if not TeamupHandler then return end
        
        -- Hook: Update Từng Slot Xe ở sảnh
        local o_send_update = TeamupHandler.send_update_car_main_page_slot_req
        if o_send_update and not TeamupHandler._AddOutfitGarageUpdateHooked then
            TeamupHandler._AddOutfitGarageUpdateHooked = true
            TeamupHandler.send_update_car_main_page_slot_req = function(slot_id, item_inst_id)
                
                -- [TỐI ƯU FPS - NGỦ ĐÔNG] Nếu đang trong trận thực sự -> Bỏ qua toàn bộ logic Gara Sảnh, trả về game gốc ngay lập tức!
                if F.isInRealMatch() then 
                    return o_send_update(slot_id, item_inst_id) 
                end

                if F.isInjectedIns(tonumber(item_inst_id)) then
                    local resID = R.insToRes[tonumber(item_inst_id)]
                    local GarageThemeSystem = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.GarageThemeSystem)
                    if not GarageThemeSystem then return end

                    GarageThemeSystem.GarageVehicleInfo[slot_id] = {
                        inst_id = tonumber(item_inst_id),
                        res_id = resID
                    }

                    for k, v in pairs(GarageThemeSystem.GarageVehicleInfo) do
                        if k ~= slot_id and v.inst_id == tonumber(item_inst_id) then
                            GarageThemeSystem.GarageVehicleInfo[k] = nil
                        end
                    end

                    pcall(function() GarageThemeSystem:ReportSpecialEffectTlog() end)
                    if EventSystem and EVENTTYPE_LOBBY_THEME and EVENTID_GARAGE_VEHICLE_DATA_CHANGE then
                        EventSystem:postEvent(EVENTTYPE_LOBBY_THEME, EVENTID_GARAGE_VEHICLE_DATA_CHANGE)
                    end

                    local itemCfg = F.cfg(resID)
                    if itemCfg and DataMgr and DataMgr.UpdateVehicleSkin then
                        local subType = itemCfg.ItemSubType or itemCfg.itemSubType
                        DataMgr.UpdateVehicleSkin(subType, tonumber(item_inst_id))
                    end
                    if DataMgr then DataMgr.vst_skin = tonumber(item_inst_id) end
                    
                    pcall(function()
                        local HallThemeUtils = require("client.logic.lobby.hall_theme_utils")
                        if HallThemeUtils then
                            if HallThemeUtils.UpdateThemeVehicleShow then HallThemeUtils.UpdateThemeVehicleShow() end
                            if HallThemeUtils.ShowThemeVehicle then HallThemeUtils.ShowThemeVehicle() end
                        end
                    end)
                    return
                end
                return o_send_update(slot_id, item_inst_id)
            end
        end

        -- Hook: Update Hàng loạt xe ở sảnh
        local o_send_batch = TeamupHandler.send_batch_put_on_sportscar_req
        if o_send_batch and not TeamupHandler._AddOutfitGarageBatchHooked then
            TeamupHandler._AddOutfitGarageBatchHooked = true
            TeamupHandler.send_batch_put_on_sportscar_req = function(instid_list)
                
                -- [TỐI ƯU FPS - NGỦ ĐÔNG] Tương tự, chặn đứng khi đang trong trận
                if F.isInRealMatch() then 
                    return o_send_batch(instid_list) 
                end

                if type(instid_list) ~= "table" then
                    return o_send_batch(instid_list)
                end

                local hasInjected = false
                for slot_id, item_inst_id in pairs(instid_list) do
                    if F.isInjectedIns(tonumber(item_inst_id)) then
                        hasInjected = true
                        break
                    end
                end

                if not hasInjected then
                    return o_send_batch(instid_list)
                end

                local GarageThemeSystem = ModuleManager.GetModule(ModuleManager.LobbyModuleConfig.GarageThemeSystem)
                if not GarageThemeSystem then return end

                for slot_id, item_inst_id in pairs(instid_list) do
                    local insID = tonumber(item_inst_id)
                    if F.isInjectedIns(insID) then
                        local resID = R.insToRes[insID]
                        if insID ~= 0 and resID then
                            GarageThemeSystem.GarageVehicleInfo[slot_id] = {
                                inst_id = insID,
                                res_id = resID
                            }
                        else
                            GarageThemeSystem.GarageVehicleInfo[slot_id] = nil
                        end
                    end
                end

                pcall(function() GarageThemeSystem:ReportSpecialEffectTlog() end)
                if EventSystem and EVENTTYPE_LOBBY_THEME and EVENTID_GARAGE_VEHICLE_DATA_CHANGE then
                    EventSystem:postEvent(EVENTTYPE_LOBBY_THEME, EVENTID_GARAGE_VEHICLE_DATA_CHANGE)
                end

                local nonInjected = {}
                for slot_id, item_inst_id in pairs(instid_list) do
                    if not F.isInjectedIns(tonumber(item_inst_id)) then
                        nonInjected[slot_id] = item_inst_id
                    end
                end
                if next(nonInjected) then
                    return o_send_batch(nonInjected)
                end
            end
        end
    end)
end

function F.hookEnterGame()
    if _G.AddOutfitEnterGameHooked then return end
    _G.AddOutfitEnterGameHooked = true
    pcall(function()
        if EventSystem and EventSystem.registEvent and EVENTTYPE_LOBBY and EVENTID_ENTER_GAME_BEGIN then
            EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_ENTER_GAME_BEGIN, function()
                F.perfInvalidateLobby()
                F.syncWeaponCacheFromLobby(true)
                F.reapplyVehicleSlotsFromConfig(true)
                F.reapplyHallThemeFromConfig(true)
                pcall(F.applyVehicleSkinsToPC)
                F.stopMatchWatcher()
                _bootstrapNotified = false
            end)
        end
    end)
end

function F.afterInjectApply(firstTime)
    F.mergeInjectedArmorySkins()
    F.cleanArmoryPollution()
    if firstTime then
        F.refreshWardrobeOnce()
        F.persistApplyLoaded()
        F.hookGarageTheme()
        F.syncLobbyVehicleResFromIns()
        F.reapplyVehicleSlotsFromConfig(true)
        F.reapplyHallThemeFromConfig(true)
        F.reapplyWeaponsFromConfig()
        F.scheduleLobbyReapplyOnce()
    else
        F.reapplyWeaponsFromConfig()
    end
end

-- ==============================================================================
-- [FIX VIP] HỆ THỐNG ĐỒNG BỘ SKIN BALO + KILL COUNTER (V2)
-- Đọc skin THẬT đang gắn trên súng (synData slot 7) của nhân vật local.
-- ==============================================================================
local EquippedSkinScan = { skins = {}, lastScan = 0 }

function F.getAppliedWeaponSkinByBase(baseWeaponID)
    baseWeaponID = tonumber(baseWeaponID) or 0
    if baseWeaponID <= 0 then return nil end
    local now = os.clock()
    if not EquippedSkinScan.skins or (now - (EquippedSkinScan.lastScan or 0)) > 2.0 then
        EquippedSkinScan.lastScan = now
        local fresh = {}
        pcall(function()
            local char = F.getLocalChar()
            if not char or not slua.isValid(char) then return end
            local WeaponManager = nil
            pcall(function() if char.GetWeaponManager then WeaponManager = char:GetWeaponManager() end end)
            if not slua.isValid(WeaponManager) then return end
            local uWeaponList = nil
            pcall(function() if WeaponManager.GetAllInventoryWeaponList then uWeaponList = WeaponManager:GetAllInventoryWeaponList(false) end end)
            if not slua.isValid(uWeaponList) then return end
            local count = 0
            pcall(function() if type(uWeaponList.Num) == "function" then count = uWeaponList:Num() end end)
            for i = 0, count - 1 do
                local wep = nil
                pcall(function() if type(uWeaponList.Get) == "function" then wep = uWeaponList:Get(i) end end)
                if slua.isValid(wep) then
                    local baseID = 0
                    pcall(function()
                        if wep.GetWeaponID then baseID = tonumber(wep:GetWeaponID()) or 0 end
                        if baseID <= 0 then
                            local did = nil
                            if wep.GetItemDefineID then did = wep:GetItemDefineID() end
                            if did and slua.isValid(did) then baseID = tonumber(did.TypeSpecificID) or 0 end
                        end
                    end)
                    local skinID = tonumber(F.getSynMasterSkinID(wep)) or 0
                    if baseID > 0 and skinID > 1000000 then
                        fresh[baseID] = skinID
                    end
                end
            end
        end)
        EquippedSkinScan.skins = fresh
    end
    return EquippedSkinScan.skins[baseWeaponID]
end

function F.baseWeaponIDFromAny(skinOrBaseID)
    skinOrBaseID = tonumber(skinOrBaseID) or 0
    if skinOrBaseID <= 0 then return 0 end
    if skinOrBaseID < 1000000 then return skinOrBaseID end
    local s = tostring(skinOrBaseID)
    if #s >= 9 then
        local base = tonumber(string.sub(s, 2, 7))
        if base and base > 100000 then return base end
    end
    local m = CDataTable and CDataTable.GetTableData and CDataTable.GetTableData("WeaponSkinMapping", skinOrBaseID)
    if m and m.WeaponID then
        local wid = tonumber(m.WeaponID)
        if wid and wid > 0 then return wid end
    end
    return skinOrBaseID
end

-- ==============================================================================
-- [THÊM MỚI] SKIN PHỤ KIỆN TRONG BALO: quét súng đang cầm
-- ==============================================================================
function F.getModSkinForWeapon(wid)
    local lookupID = F.baseWeaponIDFromAny(wid)
    local skinID = 0
    pcall(function()
        if _G.AddOutfitLastAppliedSkin and _G.AddOutfitLastAppliedSkin[lookupID] then
            skinID = tonumber(_G.AddOutfitLastAppliedSkin[lookupID]) or 0
        end
    end)
    if not skinID or skinID <= 0 then
        pcall(function() skinID = tonumber(F.getAppliedWeaponSkinByBase(lookupID)) or 0 end)
    end
    if not skinID or skinID <= 0 then
        pcall(function() skinID = tonumber(F.findTargetSkinForWeaponRes(lookupID)) or 0 end)
    end
    return tonumber(skinID) or 0
end

-- ==============================================================================
-- BẢNG PHỤ KIỆN ĐỘNG LẤY TỪ CHÍNH GAME (TỰ ĐỘNG TƯƠNG THÍCH MỌI SÚNG)
-- ==============================================================================
local DynamicAttachMapCache = {}

function F.getDynamicAttachmentSkinMap(skinID)
    skinID = tonumber(skinID) or 0
    if skinID <= 0 then return nil end
    if DynamicAttachMapCache[skinID] ~= nil then
        return DynamicAttachMapCache[skinID] 
    end
    local result = nil
    pcall(function()
        local rawList = nil
        local itemCfg = CDataTable.GetTableData("Item", skinID)
        if itemCfg and itemCfg.BPID then
            local bpCfg = CDataTable.GetTableData("WeaponAttrBPTable", itemCfg.BPID)
            if bpCfg then rawList = bpCfg.AttachmentSkinIDList end
        end
        if (not rawList or rawList == "") then
            local mapCfg = CDataTable.GetTableData("WeaponSkinMapping", skinID)
            if mapCfg then rawList = mapCfg.AttachmentSkinIDList end
        end
        if rawList and rawList ~= "" then
            local StringUtil = require("common.string_util")
            result = {}
            for _, v in pairs(StringUtil.Split(rawList, "|")) do
                local parts = StringUtil.Split(v, "-")
                local baseId = tonumber(parts[1]) or 0
                local attachSkinId = tonumber(parts[2]) or 0
                if baseId > 0 and attachSkinId > 0 then
                    result[baseId] = attachSkinId
                end
            end
            if not next(result) then result = nil end
        end
    end)
    DynamicAttachMapCache[skinID] = result
    return result
end

local AttachSkinScan = { last = 0, map = nil }

function F.getAttachmentSkinForBase(baseAttachID, specificWeaponSkinID)
    baseAttachID = tonumber(baseAttachID) or 0
    if baseAttachID <= 0 then return nil end
    if not (_G.LexusConfig and _G.LexusConfig.ModSkin == true) then return nil end
    
    if specificWeaponSkinID and specificWeaponSkinID > 1000000 then
        local dyn = nil
        pcall(function() dyn = F.getDynamicAttachmentSkinMap(specificWeaponSkinID) end)
        if dyn and dyn[baseAttachID] then
            local s = tonumber(dyn[baseAttachID])
            if s and s > 0 then return s end
        end
        local cfg = _G.VIP_Attachments and _G.VIP_Attachments[specificWeaponSkinID]
        if cfg then
            for base, idx in pairs(_G.BaseAttachToIndex or {}) do
                if tonumber(base) == baseAttachID then
                    local s = tonumber(cfg[idx])
                    if s and s > 0 then return s end
                end
            end
        end
    end

    local now = os.clock()
    if not AttachSkinScan.map or (now - (AttachSkinScan.last or 0)) > 2.0 then
        AttachSkinScan.last = now
        local fresh = {}
        pcall(function()
            local char = F.getLocalChar()
            if not char or not slua.isValid(char) then return end
            local WeaponManager = nil
            pcall(function() if char.GetWeaponManager then WeaponManager = char:GetWeaponManager() end end)
            if not slua.isValid(WeaponManager) then return end
            local uWeaponList = nil
            pcall(function() if WeaponManager.GetAllInventoryWeaponList then uWeaponList = WeaponManager:GetAllInventoryWeaponList(false) end end)
            if not slua.isValid(uWeaponList) then return end
            local count = 0
            pcall(function() if type(uWeaponList.Num) == "function" then count = uWeaponList:Num() end end)
            for i = 0, count - 1 do
                local wep = nil
                pcall(function() if type(uWeaponList.Get) == "function" then wep = uWeaponList:Get(i) end end)
                if slua.isValid(wep) then
                    local rawID = tonumber(F.getSynMasterSkinID(wep)) or 0
                    local skinID = 0
                    if rawID > 0 then
                        skinID = F.getModSkinForWeapon(rawID)
                        if not skinID or skinID <= 0 then skinID = rawID end
                    end
                    
                    if skinID > 1000000 then
                        local dyn = nil
                        pcall(function() dyn = F.getDynamicAttachmentSkinMap(skinID) end)
                        if dyn then
                            for base, skin in pairs(dyn) do
                                base = tonumber(base)
                                skin = tonumber(skin)
                                if base and skin and base > 0 and skin > 0 then fresh[base] = skin end
                            end
                        end
                        local cfg = _G.VIP_Attachments and _G.VIP_Attachments[skinID]
                        if cfg then
                            for base, idx in pairs(_G.BaseAttachToIndex or {}) do
                                local v = tonumber(cfg[idx]) or 0
                                if v > 0 then fresh[base] = v end
                            end
                        end
                    end
                end
            end
        end)
        AttachSkinScan.map = fresh
    end
    return AttachSkinScan.map[baseAttachID]
end

-- ==============================================================================
    -- ================= HỆ THỐNG MOD EMOTE VIP (SẢNH + TRONG TRẬN) =================
    -- ==============================================================================
    function F.hookMotionEquip()
        pcall(function()
            local wl = require("client.slua.logic.wardrobe.logic_wardrobe_new")
            if wl._lava_hooked_motion then return end
            wl._lava_hooked_motion = true

            local origEquip = wl.EquipMotion
            wl.EquipMotion = function(self, instid, dst_slot)
                instid = tonumber(instid)
                if instid and F.isInjectedIns(instid) then
                    local insSlot = 0
                    for i, v in ipairs(DataMgr.MotionSlotList) do
                        if v == instid then insSlot = i; break end
                    end
                    if insSlot > 0 then
                        local curIns = DataMgr.MotionSlotList[dst_slot]
                        if curIns == instid then return end
                        DataMgr.MotionSlotList[insSlot] = curIns or 0
                        DataMgr.MotionSlotList[dst_slot] = instid
                    else
                        while #DataMgr.MotionSlotList < dst_slot do
                            table.insert(DataMgr.MotionSlotList, 0)
                        end
                        DataMgr.MotionSlotList[dst_slot] = instid
                    end
                    if EventSystem and EVENTTYPE_MOTION and EVENTID_MOTION_UPDATE_SLOT_LIST then
                        EventSystem:postEvent(EVENTTYPE_MOTION, EVENTID_MOTION_UPDATE_SLOT_LIST)
                    end
                    pcall(F.persistMarkDirty)
                    return
                end
                return origEquip(self, instid, dst_slot)
            end

            local origUnequip = wl.unequip_motion_req
            wl.unequip_motion_req = function(self, instid, slot)
                instid = tonumber(instid)
                if instid and F.isInjectedIns(instid) then
                    for i, v in ipairs(DataMgr.MotionSlotList) do
                        if v == instid then
                            table.remove(DataMgr.MotionSlotList, i)
                            break
                        end
                    end
                    if EventSystem and EVENTTYPE_MOTION and EVENTID_MOTION_UPDATE_SLOT_LIST then
                        EventSystem:postEvent(EVENTTYPE_MOTION, EVENTID_MOTION_UPDATE_SLOT_LIST)
                    end
                    pcall(F.persistMarkDirty)
                    return
                end
                return origUnequip(self, instid, slot)
            end
        end)
    end

    local _emoteSlotKey = nil
    local _emoteSlotCache = {}
    function F.getInjectedEmotes()
        local slotList = DataMgr and DataMgr.MotionSlotList or {}
        local key = table.concat(slotList, ",")
        if key == _emoteSlotKey then return _emoteSlotCache end
        _emoteSlotKey = key
        _emoteSlotCache = {}
        for _, insID in ipairs(slotList) do
            insID = tonumber(insID)
            if insID and insID > 0 and F.isInjectedIns(insID) then
                local resID = R.insToRes[insID]
                if resID then
                    local c = F.cfg(resID)
                    if c and tonumber(c.ItemType or c.itemType) == 22 then
                        _emoteSlotCache[#_emoteSlotCache + 1] = {
                            resID = resID,
                            name = c.ItemName or "",
                            icon = c.ItemSmallIcon or c.ItemIcon or ""
                        }
                    end
                end
            end
        end
        return _emoteSlotCache
    end

    function F.hookIngameEmote()
        pcall(function()
            local QEU = require("GameLua.Mod.BaseMod.Client.Emote.QuickExpressionUtils")
            if QEU._lava_hooked_emote then return end
            QEU._lava_hooked_emote = true

            local origGetList = QEU.GetShowExpressionList
            QEU.GetShowExpressionList = function()
                local tShowEmoteList, nWeaponEmoteId = origGetList()
                tShowEmoteList = tShowEmoteList or {}
                
                if _G.LexusConfig and _G.LexusConfig.ModEmote then
                    local emotes = F.getInjectedEmotes()
                    if #emotes > 0 then
                        local existingIDs = {}
                        for _, existing in pairs(tShowEmoteList) do
                            if existing.DefineID then
                                existingIDs[tonumber(existing.DefineID.TypeSpecificID) or 0] = true
                            end
                        end
                        for _, em in ipairs(emotes) do
                            if not existingIDs[em.resID] then
                                tShowEmoteList[#tShowEmoteList + 1] = {
                                    DefineID = {TypeSpecificID = em.resID},
                                    Name = em.name
                                }
                            end
                        end
                    end
                end
                return tShowEmoteList, nWeaponEmoteId
            end
        end)

        pcall(function()
            local QE = require("GameLua.Mod.BaseMod.Client.Emote.QuickExpression")
            if QE._lava_hooked_emote_img then return end
            QE._lava_hooked_emote_img = true

            local origGetImg = QE.GetEmoteImagePalthMap
            QE.GetEmoteImagePalthMap = function(self, ...)
                origGetImg(self, ...)
                if _G.LexusConfig and _G.LexusConfig.ModEmote then
                    local emotes = F.getInjectedEmotes()
                    for _, em in ipairs(emotes) do
                        if em.icon ~= "" then
                            self.ItemIDToImagePathMap[em.resID] = em.icon
                        end
                    end
                end
            end
        end)

        pcall(function()
            local le = require("GameLua.Mod.Library.GamePlay.Avatar.Emote.logic_emote")
            if le._lava_hooked_emote_exist then return end
            le._lava_hooked_emote_exist = true

            local origExist = le.IsEmoteExist
            le.IsEmoteExist = function(EmoteID)
                if _G.LexusConfig and _G.LexusConfig.ModEmote and F.isInjectedRes(tonumber(EmoteID)) then return true end
                return origExist(EmoteID)
            end

            local origDownloaded = le.CheckEmoteDownloaded
            if origDownloaded then
                le.CheckEmoteDownloaded = function(EmoteID, bUseCache, bLobby, bForeceLobby)
                    if _G.LexusConfig and _G.LexusConfig.ModEmote and F.isInjectedRes(tonumber(EmoteID)) then return true end
                    return origDownloaded(EmoteID, bUseCache, bLobby, bForeceLobby)
                end
            end
        end)
    end

function F.start()
    F.restorePufferHooks()
    F.buildSkinMappings()
    if not _G.AddOutfitPersistLoaded then
        _G.AddOutfitPersistLoaded = true
        F.persistLoadFromDisk()
    end
    F.applyPersistSlotsToCache()
    F.syncGlobalWearSkins()
    
    _G.apply_vehicle_skin = F.matchApplyVehicleSkin
    _G.skinIdMappings = _G.AddOutfitSkinIdMappings
    
    F.hookDepotInit()
    F.hookWardrobeData()
    F.hookPageFilter()
    F.hookArmory()
    F.hookGunSkinId()
    F.hookPutOn()
    F.hookPutDown()
    F.hookVehicles()
    F.hookAirborneClick()
    F.hookVehicleInfoInit()
    F.hookVehicleSkinDataInit()
    F.hookHallTheme()
    F.hookWeaponWear()
    F.hookNotice()
    F.hookAvatarValid()
    F.hookPutOnRsp()
    F.hookAirborneCache()
    F.hookLobbyWeaponCache()
    F.hookLobbySwipePersistence()
    F.hookWardrobePutOnReq()
    F.hookWardrobeWearClicks()
    F.hookMatchAvatar()
    F.hookBackpackValid()
    F.hookEquipMapping()
    F.hookWeaponSpawn()
    F.hookMotionEquip()
    F.hookIngameEmote()
    
    -- Hook backpack avatar skin to show VIP skin in balo (V2 - live synData scan, đồng bộ 100% với súng trên tay)
    pcall(function()
        local BPL = require("GameLua.Mod.BaseMod.Client.Backpack.BackPackFunctionLibrary")
        if BPL and type(BPL.GetWeaponAvatarRes) == "function" and not BPL._lex_hooked_avatar_v2 then
            BPL._lex_hooked_avatar_v2 = true
            local _origGetRes = BPL.GetWeaponAvatarRes
            BPL.GetWeaponAvatarRes = function(WeaponID, AdditionalDataArray)
                local origID, origDIY = nil, nil
                pcall(function() origID, origDIY = _origGetRes(WeaponID, AdditionalDataArray) end)
                local wid = tonumber(WeaponID) or 0
                if wid > 0 and _G.LexusConfig and _G.LexusConfig.ModSkin == true then
                    local skinID = F.getModSkinForWeapon(wid)
                    if skinID > 1000000 and skinID ~= wid and F.cfg(skinID) then
                        return skinID, origDIY
                    end
                end
                return origID, origDIY
            end
        end
    end)

    -- [THÊM MỚI] Hook icon phụ kiện trong Balo -> đè bằng icon skin VIP.
    -- Hook đúng theo cách cũ đã chạy được: MyFittingSlotItemUI.__inner_impl.UpdateSlotItem.
    pcall(function()
        local function lexDbg(msg)
            pcall(function()
                if Client and type(Client.SaveStringToFile) == "function" then
                    Client.SaveStringToFile(tostring(msg or ""), "SaveGames/lex_attach_debug.txt")
                end
            end)
        end

        local MyMainWeaponInfoItemUI = require("GameLua.Mod.BaseMod.Client.Backpack.MainWeaponInfoItemUI")
        local MyFittingSlotItemUI = nil
        pcall(function() MyFittingSlotItemUI = require("GameLua.Mod.BaseMod.Client.Backpack.FittingSlotItemUI") end)

        -- (1) Ô súng: ghi nhớ base weapon + skin (để ô phụ kiện con biết skin của súng cha)
        if MyMainWeaponInfoItemUI and MyMainWeaponInfoItemUI.__inner_impl and MyMainWeaponInfoItemUI.__inner_impl.UpdateWeaponAppearanceInfo then
            if not MyMainWeaponInfoItemUI.__inner_impl._lex_appearance_v3 then
                MyMainWeaponInfoItemUI.__inner_impl._lex_appearance_v3 = true
                local orig = MyMainWeaponInfoItemUI.__inner_impl.UpdateWeaponAppearanceInfo
                MyMainWeaponInfoItemUI.__inner_impl.UpdateWeaponAppearanceInfo = function(self, TypeSpecificID, BattleData, DragOrigin)
                    pcall(function()
                        local baseID = F.baseWeaponIDFromAny(TypeSpecificID)
                        local skinID = F.getModSkinForWeapon(TypeSpecificID)
                        self.NVHWeaponBaseID = baseID
                        self.NVHWeaponSkinID = skinID
                        _G.LexusCurrentBackpackWeaponSkin = skinID
                    end)
                    return orig(self, TypeSpecificID, BattleData, DragOrigin)
                end
                lexDbg("hook appearance OK")
            end
        end

        -- (2) Ô phụ kiện: thay icon gốc bằng icon skin VIP
        if MyFittingSlotItemUI and MyFittingSlotItemUI.__inner_impl and MyFittingSlotItemUI.__inner_impl.UpdateSlotItem then
            if not MyFittingSlotItemUI.__inner_impl._lex_slot_v3 then
                MyFittingSlotItemUI.__inner_impl._lex_slot_v3 = true
                local orig = MyFittingSlotItemUI.__inner_impl.UpdateSlotItem
                MyFittingSlotItemUI.__inner_impl.UpdateSlotItem = function(self, resID, defineID, dragOrigin, additionalDataType)
                    local renderID = resID
                    local patchedDefineID = defineID
                    if _G.LexusConfig.SkinAttachment then -- Check công tắc phụ kiện
                        pcall(function()
                            local baseID = tonumber(resID) or 0
                            if baseID > 0 and baseID < 1000000 then
                                local weaponSkinID = _G.LexusCurrentBackpackWeaponSkin
                                pcall(function()
                                    if self and self.parentWeaponInfo and self.parentWeaponInfo.NVHWeaponSkinID then
                                        weaponSkinID = tonumber(self.parentWeaponInfo.NVHWeaponSkinID) or weaponSkinID
                                    end
                                end)
                                
                                local skinID = F.getAttachmentSkinForBase(baseID, weaponSkinID)
                                if skinID then
                                    renderID = skinID
                                    lexDbg("slot res=" .. tostring(resID) .. " -> skin=" .. tostring(skinID))
                                    
                                    -- Mấu chốt: Phải thay đổi cả defineID.TypeSpecificID vì UI vẽ dựa vào nó!
                                    pcall(function()
                                        if defineID and defineID.clone then
                                            patchedDefineID = defineID:clone()
                                        end
                                        if not patchedDefineID then patchedDefineID = defineID end
                                        patchedDefineID.TypeSpecificID = renderID
                                    end)
                                end
                            end
                        end)
                    end
                    return orig(self, renderID, patchedDefineID, dragOrigin, additionalDataType)
                end
                lexDbg("hook slot OK")
            end
        end
    end)

    F.hookEnterGame()

-- ==============================================================================
-- [THÊM MỚI] LOGIC KILL MESSENGER, DEADBOX, BỘ ĐẾM KILL & ICON TỪ CODE MẪU
-- ==============================================================================
local function decodeExpand(expandContent)
    local ok, exp = pcall(function() return slua.LuaArchiverDecode(LuaStateWrapper, expandContent) or {} end)
    return ok and exp or {}
end

local function encodeExpand(exp)
    return slua.LuaArchiverEncode(LuaStateWrapper, exp or {})
end

local _cachedMyName = nil
local function isMyKill(data)
    if not data then return false end
    if data.bIamCauser then return true end
    -- Tối ưu: Chỉ lấy tên 1 lần duy nhất, tránh gọi C++ SLUA hàng ngàn lần
    if not _cachedMyName then
        local hud = slua_GameFrontendHUD
        if hud then
            local pc = hud:GetPlayerController()
            if slua.isValid(pc) then
                local ch = pc:GetPlayerCharacterSafety()
                if slua.isValid(ch) then _cachedMyName = ch:GetPlayerNameSafety() end
            end
        end
    end
    if not _cachedMyName or _cachedMyName == "" then return false end
    return data.Causer == _cachedMyName or data.CauserRealPlayerName == _cachedMyName or data.CauserPlayerName == _cachedMyName
end

local function getCurrentWeaponSkinID()
    -- [ĐÃ FIX] Lấy chính xác Skin ID của cây súng ĐANG CẦM TRÊN TAY để tránh hiện nhầm Kill Message
    local hud = slua_GameFrontendHUD
    if not hud then return 0 end
    local pc = hud:GetPlayerController()
    if not slua.isValid(pc) then return 0 end
    local ch = pc:GetPlayerCharacterSafety()
    if not slua.isValid(ch) then return 0 end
    
    local currWeapon = ch:GetCurrentWeapon()
    if slua.isValid(currWeapon) and currWeapon.synData then
        local currentSkinID = 0
        pcall(function()
            local synDataRef = slua.IndexReference(currWeapon.synData:Get(7), "defineID")
            local skinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
            
            -- Chỉ xuất Kill Message nếu súng trên tay thực sự là súng VIP (ID > 1000000)
            if skinID > 1000000 then 
                currentSkinID = skinID
            end
        end)
        return currentSkinID
    end
    return 0
end

local _downloadedAssetsCache = {}
local function downloadTeamAssets(skinID)
    if not skinID or skinID == 0 or skinID == 69 then return end
    -- Tối ưu: Chỉ tải 1 lần duy nhất mỗi skin, tránh spam băng thông và CPU
    if _downloadedAssetsCache[skinID] then return end
    _downloadedAssetsCache[skinID] = true

    pcall(function()
        local PufferManager = require("client.slua.logic.download.puffer.puffer_manager")
        local PufferConst = require("client.slua.logic.download.puffer_const")
        PufferManager.Download(PufferConst.ENUM_DownloadType.ODPAK, {skinID})
        
        local cfg = CDataTable.GetTableData("TeamKillBroadcast", skinID)
        if cfg then
            if cfg.EffectPath and cfg.EffectPath ~= "" then
                PufferManager.Download(PufferConst.ENUM_DownloadType.ODPAK, {cfg.EffectPath})
            end
            if cfg.BgPath and cfg.BgPath ~= "" then
                PufferManager.Download(PufferConst.ENUM_DownloadType.ODPAK, {cfg.BgPath})
            end
        end
    end)
end

local function patchTeamKill(messageData)
    if not _G.LexusConfig.KillMessage then return messageData end -- [CHẶN NẾU TẮT CÔNG TẮC]
    if not messageData or not isMyKill(messageData) then return messageData end
    local currentSkinID = getCurrentWeaponSkinID()
    if not currentSkinID or currentSkinID == 0 or currentSkinID == 69 then return messageData end
    local broadcastCfg = CDataTable.GetTableData("TeamKillBroadcast", currentSkinID)
    if not broadcastCfg or (not broadcastCfg.BgPath and not broadcastCfg.EffectPath) then return messageData end
    pcall(function()
        local exp = decodeExpand(messageData.ExpandDataContent)
        exp.CauserWeaponAvatarID = currentSkinID
        messageData.ExpandDataContent = encodeExpand(exp)
        messageData.bShowBottomBothSidesKillInfo = true
        messageData.bIamCauser = true
        downloadTeamAssets(currentSkinID)
    end)
    return messageData
end

local function installTeamBroadcastHooks()
    local function wrapCopy(mod, tag)
        if not mod then return end
        local impl2 = mod.__inner_impl or mod
        if not impl2 or not impl2.CopyKillOrPutDownMessageDataUserDataToLuaTable then return end
        local key = "__teamKillCopy_" .. tag
        if not impl2[key] then impl2[key] = impl2.CopyKillOrPutDownMessageDataUserDataToLuaTable end
        local O_Copy = impl2[key]
        impl2.CopyKillOrPutDownMessageDataUserDataToLuaTable = function(self, messageData)
            local copied = O_Copy(self, messageData)
            
            -- [TỐI ƯU TUYỆT ĐỐI] Nếu tắt Kill Message -> Bỏ qua toàn bộ logic bên dưới, trả về nguyên bản của game luôn.
            if not _G.LexusConfig.KillMessage then return copied end
            
            local ok2, result = pcall(function() return patchTeamKill(copied) end)
            if ok2 then return result end
            return copied
        end
    end
    pcall(function() wrapCopy(require("GameLua.Mod.BaseMod.Client.BattleKillBroadcast.BattleKillBroadcastSubSystem"), "base") end)
    pcall(function() wrapCopy(require("GameLua.Mod.SingleTraining.Client.BattleKillBroadcast.BattleKillBroadcastSubSystem"), "training") end)
end

-- Khởi tạo hệ thống Kill Count
_G.killCountInfo = {
    [101001] = 0000, [101004] = 0000, [101003] = 0000, [103001] = 0000,
    [102001] = 0000, [105001] = 0000, [102002] = 0000, [103002] = 0000
}

function _G.saveKillCountToFile()
    -- Đã làm rỗng hàm lưu file để chống Drop FPS
end

function _G.loadKillCountFromFile()
    -- Đã làm rỗng hàm đọc file để chống Drop FPS
end

function _G.addKill(weaponID, count)
    if not weaponID or not count then return end
    _G.killCountInfo[weaponID] = (_G.killCountInfo[weaponID] or 0) + count
    _G.saveKillCountToFile()
end

function _G.getKills(weaponID) return weaponID and _G.killCountInfo[weaponID] or 0 end

-- Hook Deadbox (Tạo Hòm Xác) và KillInfo
pcall(function()
    local SKillInfo = require("GameLua.Mod.BaseMod.Client.KillInfoTips.KillInfo")
    local SKillInfoModuleManager = require("client.module_framework.ModuleManager")
    local UEnums = _ENV.UEnums
    local ECharacterHealthStatus = import("ECharacterHealthStatus")
    
    if SKillInfo and SKillInfo.__inner_impl and SKillInfo.__inner_impl.FileItem then
        local O_FileItem = SKillInfo.__inner_impl.FileItem
        SKillInfo.__inner_impl.FileItem = function(self, DamageRecordData)
            if not self or not DamageRecordData then return end

            -- [TỐI ƯU TUYỆT ĐỐI] Tắt cả 3 chức năng -> Trả về game gốc ngay lập tức, siêu nhẹ
            if not _G.LexusConfig.SkinDeadBox and not _G.LexusConfig.KillCountUI and not _G.LexusConfig.KillMessage then
                return O_FileItem(self, DamageRecordData)
            end

            local LogicKillCounter = SKillInfoModuleManager.GetModule(SKillInfoModuleManager.CommonModuleConfig.LogicKillCounter)
            if not LogicKillCounter then return O_FileItem(self, DamageRecordData) end

            local uCharacter = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController() and slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
            if not uCharacter or not slua.isValid(uCharacter) then return O_FileItem(self, DamageRecordData) end

            local SelfName = uCharacter:GetPlayerNameSafety()
            local bIsCauser = DamageRecordData.Causer == SelfName

            if bIsCauser then
                if DamageRecordData.DamageType == UEnums.DamageType.VehicleDamage then
                    if _G.LexusConfig.SkinDeadBox or _G.LexusConfig.KillMessage then 
                        local carSkinID = _G.CurrentEquipVehicleID or 0
                        if carSkinID ~= 0 then
                            local ExpandData = slua.LuaArchiverDecode(LuaStateWrapper, DamageRecordData.ExpandDataContent) or {}
                            ExpandData.CauserVehicleSkinID = carSkinID
                            if _G.LexusConfig.KillMessage then -- CHỈ BẬT MỚI ÉP SKIN LÊN KILL FEED
                                self:ChangeInfoBgByWeaponAvatarIDLua(carSkinID)
                                DamageRecordData.CauserWeaponAvatarID = carSkinID
                                DamageRecordData.CauserClothAvatarID = _G.SuitSkin or 0
                            end
                            DamageRecordData.ExpandDataContent = slua.LuaArchiverEncode(LuaStateWrapper, ExpandData)
                        end
                    end
                elseif DamageRecordData.CauserWeaponAvatarID ~= 69 and DamageRecordData.CauserClothAvatarID ~= 69 then
                    local currWeapon = uCharacter:GetCurrentWeapon()
                    if currWeapon and slua.isValid(currWeapon) then
                        local defineID = currWeapon:GetItemDefineID()
                        local DefineID = defineID and slua.isValid(defineID) and defineID.TypeSpecificID or 0
                        if DefineID ~= 0 then
                            local ExpandData = slua.LuaArchiverDecode(LuaStateWrapper, DamageRecordData.ExpandDataContent) or {}
                            local hasChanged = false

                            local SupportKillCounter = LogicKillCounter:GetBaseKillCounterIdByWeaponId(DefineID)
                            if SupportKillCounter and DamageRecordData.ResultHealthStatus == ECharacterHealthStatus.FinishedLastBreath then
                                local synDataRef = slua.IndexReference(currWeapon.synData:Get(7), "defineID")
                                local SkinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
                                
                                -- [TỐI ƯU FPS] Súng Mod luôn có ID lớn hơn 1.000.000 (Ví dụ M4 Băng: 1101004046)
                                if SkinID > 1000000 then 
                                    if _G.LexusConfig.KillCountUI then 
                                        ExpandData.KillCounterItemId = DefineID
                                        ExpandData.KillCounterNum = (ExpandData.KillCounterNum or 0) + 1
                                        _G.addKill(DefineID, 1)
                                        hasChanged = true
                                    end
                                    if _G.LexusConfig.SkinDeadBox then 
                                        _G.NeedCheckDeadBoxTimer = 5 
                                        hasChanged = true
                                    end
                                end
                            end

                            if hasChanged or _G.LexusConfig.KillMessage then
                                _G.UpdateMyKillCounter = true
                                if _G.LexusConfig.KillMessage then -- CHỈ BẬT MỚI THAY ĐỔI GÓI TIN ĐỂ HIỆN TRÊN TOP
                                    local synData = currWeapon.synData
                                    if synData and slua.isValid(synData) then
                                        local weaponDefineID = slua.IndexReference(synData:Get(7), "defineID")
                                        if weaponDefineID and slua.isValid(weaponDefineID) then
                                            DamageRecordData.CauserWeaponAvatarID = weaponDefineID.TypeSpecificID
                                        end
                                    end
                                    DamageRecordData.CauserClothAvatarID = _G.SuitSkin or 0
                                end
                                DamageRecordData.ExpandDataContent = slua.LuaArchiverEncode(LuaStateWrapper, ExpandData)
                            end
                        end
                    end
                end
            end
            O_FileItem(self, DamageRecordData)
        end
    end
end)

-- Hook UI Kill Counter (Cập nhật số đếm & Icon trên màn hình)
pcall(function()
    local MyMainKillCounter = require("GameLua.Mod.BaseMod.Client.KillCounter.MainKillCounter")
    local MyKillCountSubSystem = require("GameLua.Mod.BaseMod.Client.KillCounter.KillCounterUISubsystem")
    local MyMainWeaponInfoItemUI = require("GameLua.Mod.BaseMod.Client.Backpack.MainWeaponInfoItemUI")
    local MyMainWeaponKillCounter = require("GameLua.Mod.BaseMod.Client.KillCounter.MainWeaponKillCounter")
    local SlotBase = require("GameLua.Mod.BaseMod.Client.MainControlUI.SwitchWeaponSlotMode2")
    local SubsystemMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
    local UIManager = require("client.slua_ui_framework.manager")
    local ModuleManager = require("client.module_framework.ModuleManager")

    if MyKillCountSubSystem and MyKillCountSubSystem.__inner_impl then
        _G.OurkillCountSystem = MyKillCountSubSystem.__inner_impl
        
        local o_OnRefreshUI = MyMainKillCounter.__inner_impl.OnRefreshUI
        MyMainKillCounter.__inner_impl.OnRefreshUI = function(self, _, _, UID)
            if not _G.LexusConfig.KillCountUI then return end -- CHẶN KHI TẮT
            local LogicKillCounter = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.LogicKillCounter)
            local curEquipedKillCounter = LogicKillCounter:GetEquipedKillCounterId(6114302174, self.WeaponID)
            local uCharacter = slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
            local currweapon = uCharacter:GetCurrentWeapon()
            if currweapon ~= nil then
                local defineID = currweapon:GetItemDefineID()
                local DefineID = defineID and slua.isValid(defineID) and defineID.TypeSpecificID or 0
                local synDataRef = slua.IndexReference(currweapon.synData:Get(7), "defineID")
                local SkinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
                self.KillCounterItem:SetKillCounterItemShowWithNum(curEquipedKillCounter, _G.getKills(DefineID), SkinID)
            end
        end

        MyKillCountSubSystem.__inner_impl.CheckSupportKCUI = function(self) return _G.LexusConfig.KillCountUI end

        local o_UpdateMainKillCounterUI = MyKillCountSubSystem.__inner_impl.UpdateMainKillCounterUI
        MyKillCountSubSystem.__inner_impl.UpdateMainKillCounterUI = function(self, bShow, WeaponID, AvatarID)
            -- [TỐI ƯU TUYỆT ĐỐI] Bóp nghẹt ngay lệnh gọi UI của Game nếu đang tắt, CHỐNG CHỚP (FLASH)
            if not _G.LexusConfig.KillCountUI then
                o_UpdateMainKillCounterUI(self, false, WeaponID, AvatarID) -- Ép tham số False
                local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
                if MainKillCounter then UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter) end
                return
            end

            o_UpdateMainKillCounterUI(self, bShow, WeaponID, AvatarID)
            local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
            local uCharacter = slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
            local currweapon = uCharacter:GetCurrentWeapon()
         
            if not bShow and MainKillCounter then
                UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter)
            elseif bShow and currweapon ~= nil then
                local DefineID = currweapon:GetItemDefineID().TypeSpecificID
                local currentEquipAvatrid = slua.IndexReference(currweapon.synData:Get(7), "defineID").TypeSpecificID
                local LogicKillCounter = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.LogicKillCounter)
                local SupportKillCounter = LogicKillCounter:GetBaseKillCounterIdByWeaponId(DefineID)
                
                local curEquipedKillCounter = LogicKillCounter:GetEquipedKillCounterId(6114302174, currentEquipAvatrid)
                
                -- [TỐI ƯU FPS] NHẬN DIỆN SÚNG MOD: Súng thường ID < 1.000.000, Súng Mod ID > 1.000.000
                local isModdedSkin = (currentEquipAvatrid and currentEquipAvatrid > 1000000)
                
                -- Đóng UI nếu là súng lục, dao, CHẢO hoặc SÚNG THƯỜNG KHÔNG CÓ SKIN
                if (SupportKillCounter == nil or not isModdedSkin) then
                    if MainKillCounter then
                        UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter)
                    end
                else
                    -- Hiện UI nếu là súng Mod (Dù curEquipedKillCounter có trả về nil do server không nhận diện được)
                    if not MainKillCounter then
                        UIManager.ShowUI(UIManager.UI_Config_InGame.MainKillCounter, DefineID, currentEquipAvatrid)
                        MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
                        if MainKillCounter then
                            MainKillCounter:SetKillCounterItemShowWithNum(curEquipedKillCounter, _G.getKills(DefineID), currentEquipAvatrid)
                        end
                    else
                        MainKillCounter:UpdateWeaponID(DefineID, currentEquipAvatrid)
                        MainKillCounter:SetKillCounterItemShowWithNum(curEquipedKillCounter, _G.getKills(DefineID), currentEquipAvatrid)
                    end
                end
            end
        end

        local o_CheckNeedMainKillCounterUI = MyKillCountSubSystem.__inner_impl.CheckNeedMainKillCounterUI
        MyKillCountSubSystem.__inner_impl.CheckNeedMainKillCounterUI = function(self, Weapon, PlayerID)
            if not _G.LexusConfig.KillCountUI then return end -- CHẶN KHI TẮT
            local uCharacter = slua_GameFrontendHUD:GetPlayerController():GetPlayerCharacterSafety()
            local currweapon = uCharacter:GetCurrentWeapon()
            if currweapon ~= nil then
                local defineID = currweapon:GetItemDefineID()
                local DefineID = defineID and slua.isValid(defineID) and defineID.TypeSpecificID or 0
                local synDataRef = slua.IndexReference(currweapon.synData:Get(7), "defineID")
                local SkinID = synDataRef and slua.isValid(synDataRef) and synDataRef.TypeSpecificID or 0
                self:UpdateMainKillCounterUI(true, DefineID, SkinID)
            end
        end
    end
end)

-- Vòng lặp Updater (Đã tối ưu Cache: Chỉ Update UI khi đổi súng hoặc có mạng Kill)
local _lastKCWeaponID = 0
local _lastKCSkinID = 0

_G.GameAvatarHandlerkillcounter = function()
    local UIManager = require("client.slua_ui_framework.manager")
    
    if not _G.LexusConfig.KillCountUI then
        local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
        if MainKillCounter then UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter) end
        return 
    end

    local PlayerController = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
    if not PlayerController or not slua.isValid(PlayerController) then return end
    
    local uCharacter = PlayerController:GetPlayerCharacterSafety()
    if not uCharacter or not slua.isValid(uCharacter) then return end
    
    local currweapon = uCharacter:GetCurrentWeapon()
    if currweapon and slua.isValid(currweapon) then
        -- Lấy DefineID an toàn, không tạo rác RAM
        local defineIDObj = currweapon:GetItemDefineID()
        local currentWeaponID = (defineIDObj and slua.isValid(defineIDObj)) and defineIDObj.TypeSpecificID or 0
        
        -- Lấy Skin ID từ Cache của hệ thống Skin V7.5 (Cực nhẹ, không gọi SLUA)
        local currentSkinID = 0
        if _G.AddOutfitLastAppliedSkin and _G.AddOutfitLastAppliedSkin[currentWeaponID] then
            currentSkinID = _G.AddOutfitLastAppliedSkin[currentWeaponID]
        end

        -- TỐI ƯU CỰC ĐỘ: Chỉ gửi lệnh cập nhật UI nếu MỚI ĐỔI SÚNG hoặc MỚI GIẾT NGƯỜI
        if _G.UpdateMyKillCounter or currentWeaponID ~= _lastKCWeaponID or currentSkinID ~= _lastKCSkinID then
            _lastKCWeaponID = currentWeaponID
            _lastKCSkinID = currentSkinID
            _G.UpdateMyKillCounter = false
            
            if _G.OurkillCountSystem then
                _G.OurkillCountSystem:UpdateMainKillCounterUI(true, currentWeaponID, currentSkinID)
            end
        end
    else
        _lastKCWeaponID = 0
        _lastKCSkinID = 0
        local MainKillCounter = UIManager.GetUI(UIManager.UI_Config_InGame.MainKillCounter)
        if MainKillCounter then UIManager.CloseUI(UIManager.UI_Config_InGame.MainKillCounter) end
    end
end

local function LobbyTickSetup()
    if not _G.CounterUpdated then
        _G.CounterUpdated = true
        _G.loadKillCountFromFile()
    end
    -- ĐÃ XÓA LOGIC QUÉT FILE translateec.conf LIÊN TỤC GÂY LAG
end

-- Kích hoạt Hooks và Loop
pcall(function()
    installTeamBroadcastHooks()
    LobbyTickSetup() -- Chỉ gọi đọc file 1 lần duy nhất khi vào game, không lặp lại nữa
    
    local ticker = require("common.time_ticker")
    if ticker and ticker.AddTimerLoop then
        ticker.AddTimerLoop(0, _G.GameAvatarHandlerkillcounter, -1, 1.5)
        -- ĐÃ XÓA VÒNG LẶP ĐỌC FILE 0.4 GIÂY ĐỂ TRÁNH DROP FPS
    end
end)
-- ==============================================================================

    F.startVehicleSkinTicker()
    if not _G.AddOutfitVehInitTimers then
        _G.AddOutfitVehInitTimers = true
        F.later(1.5, function() pcall(F.applyVehicleSkinsToPC) end)
        F.later(4.0, function() pcall(F.applyVehicleSkinsToPC) end)
    end

    pcall(function()
        if F.isInRealMatch() then
            local char = F.getLocalChar()
            if char then
                F.bootstrapMatch(char)
            end
        end
    end)

    local firstLobby = not _G.AddOutfitLobbyInitDone
    if F.injectAll() then
        if firstLobby then _G.AddOutfitLobbyInitDone = true end
        F.afterInjectApply(firstLobby)
        return
    end
    local tries = 0
    local function retry()
        tries = tries + 1
        if F.injectAll() then
            local ft = not _G.AddOutfitLobbyInitDone
            if ft then _G.AddOutfitLobbyInitDone = true end
            F.afterInjectApply(ft)
            return
        end
        if tries < INJECT_RETRY_MAX then F.later(INJECT_RETRY_SEC, retry) end
    end
    F.later(INJECT_RETRY_SEC, retry)
end

_G.AddOutfit = F
F.start()

-- ==========================================================
-- [FIX] FORCE REAPPLY SKIN IN MATCH (safety net)
-- ==========================================================
pcall(function()
    local ticker = require("common.time_ticker")
    if not (ticker and ticker.AddTimerLoop) then return end
    ticker.AddTimerLoop(0, function()
        if not _G.GhostFeaturesArmed then return end
        if not _G.LexusConfig or not _G.LexusConfig.ModSkin then return end
        if not _G.AddOutfit then return end
        if not _G.AddOutfit.isInRealMatch or not _G.AddOutfit.isInRealMatch() then return end
        local char = _G.AddOutfit.getLocalChar and _G.AddOutfit.getLocalChar()
        if not char or not slua.isValid(char) then return end
        if not _G.AddOutfitReadyForMatch then
            _G.AddOutfitReadyForMatch = true
            pcall(function() if _G.AddOutfit.bootstrapMatch then _G.AddOutfit.bootstrapMatch(char) end end)
        end
        -- إعادة تطبيق خفيفة للملابس جوه الجيم (كل 4 ث) بدون تقطيع
        pcall(function()
            if _G.AddOutfit.matchApplyAllSlots then _G.AddOutfit.matchApplyAllSlots(char) end
            if _G.AddOutfit.matchApplyHat then _G.AddOutfit.matchApplyHat(char) end
            if _G.AddOutfit.matchApplyFaceWear then _G.AddOutfit.matchApplyFaceWear(char) end
            if _G.AddOutfit.matchApplyWeaponSkin then _G.AddOutfit.matchApplyWeaponSkin(char) end
        end)
        -- تريل / آثار
        pcall(function()
            local Trail = _G.GoldenLeavesTrail
            if Trail and Trail.Enabled and Trail.Apply then Trail.Apply() end
        end)
    end, -1, 4.0)
end)

-- Reset flag when leaving match back to lobby
pcall(function()
    if EventSystem and EventSystem.registEvent and EVENTTYPE_LOBBY and EVENTID_ENTER_GAME_BEGIN then
        EventSystem:registEvent(EVENTTYPE_LOBBY, EVENTID_ENTER_GAME_BEGIN, function()
            _G.AddOutfitReadyForMatch = false
        end)
    end
end)
local function AutoRestoreLobbySkin()
    if _G.AddOutfitLobbyRestored then return end
    
    -- [FIX VIP] Chặn không cho tự load skin khi vừa mở game nếu công tắc đang tắt
    if not _G.LexusConfig.ModSkin then return end
    
    -- [CỜ NGỦ ĐÔNG LOBBY]: Nếu đã leo lên máy bay vào trận -> Ngủ luôn, không đọc file Sảnh nữa!
    if _G.AddOutfit and _G.AddOutfit.isInRealMatch() then return end
    
    pcall(function()
        if GameStatus and GameStatus.IsInLobbyOrMainCity and GameStatus.IsInLobbyOrMainCity() then
            -- Chờ DataMgr tải xong UID của nhân vật (Tránh lỗi load sớm quá bị tịt)
            if DataMgr and DataMgr.roleData and DataMgr.roleData.uid then
                local LMC = require("client.slua.logic.lobby.Main.Lobby_Main_Control")
                if LMC and LMC.GetCurPage then
                    if _G.AddOutfit and _G.AddOutfit.reapplyLobbyEquipped then
                        -- Bắn liên hoàn lệnh: Đọc File -> Gán Data -> Vẽ lên nhân vật
                        _G.AddOutfit.persistLoadFromDisk() 
                        _G.AddOutfit.persistApplyLoaded() 
                        _G.AddOutfit.reapplyLobbyEquipped() 
                        
                        -- Chốt cờ đã hoàn thành
                        _G.AddOutfitLobbyRestored = true
                    end
                end
            end
        end
    end)
end

-- Chạy ngầm 1 giây / lần lúc vừa vô game, load xong là tự động ngưng
pcall(function()
    local ticker = require("common.time_ticker")
    if ticker and ticker.AddTimerLoop then
        ticker.AddTimerLoop(0, AutoRestoreLobbySkin, -1, 1.0)
    end
end)

-- ==========================================================
-- ========== MENU SYSTEM ===================================
-- ==========================================================

local function T(vnText, enText)
    return enText or vnText
end

local function InitModMenuTab()
    if _G.ModMenuInitialized then return end
    _G.ModMenuInitialized = true

    local LocUtil = _G.LocUtil
    if not LocUtil and package.loaded["client.common.LocUtil"] then
        LocUtil = require("client.common.LocUtil")
    end

    local FakeTextMap = {
        [999000] = T(" @pupg_GohstVIPMOD", "@pupg_GohstVIPMOD"),
        [999004] = T("pupg_GohstVIPMOD", "pupg_GohstVIPMOD"),
[999005] = "ALL SKINS",
    }

    if LocUtil and not LocUtil._IsModMenuHooked_V2 then
        local hookFuncs = {"GetLocalizeResStr", "GetText", "GetTextByID", "GetLocalText", "GetLocalizeStr"}
        for _, funcName in ipairs(hookFuncs) do
            if LocUtil[funcName] then
                local old_func = LocUtil[funcName]
                LocUtil[funcName] = function(id)
                    if FakeTextMap[id] then return FakeTextMap[id] end
                    if type(id) == "string" and not tonumber(id) then return id end
                    if old_func then return old_func(id) end
                    return ""
                end
            end
        end
        LocUtil._IsModMenuHooked_V2 = true
    end

    local SettingPageDefine = require("client.logic.NewSetting.SettingPageDefine")
    local SettingCatalog = require("client.logic.NewSetting.SettingCatalog")

        if not SettingPageDefine.ModMenu then
        local AliasMap = require("client.slua.umg.NewSetting.Item.AliasMap")

        local StackCombat = {
    { Key = "ModMenu_FakeHWID", UI = AliasMap.Switcher,
      Text = T("🛡️ Fake HWID (Anti-Ban)", "🛡️ Fake HWID (Anti-Ban)"),
      GetFunc = function() return _G.LexusConfig.FakeHWID end,
      SetFunc = function(c,v) _G.LexusConfig.FakeHWID = v; return true end },

    { Key = "ModMenu_FakePlayerData", UI = AliasMap.Switcher,
      Text = T("👑 Unlimited UC & Conq Frame", "👑 Unlimited UC & Conq Frame"),
      GetFunc = function() return _G.LexusConfig.FakePlayerData end,
      SetFunc = function(c,v)
          _G.LexusConfig.FakePlayerData = v
          if v and _G.InitFakePlayerData then pcall(_G.InitFakePlayerData) end
          return true
      end },

    { Key = "ModMenu_BypassEnable", UI = AliasMap.Switcher,
      Text = T("🛡️ Bypass System (Restart Match)", "Bypass System"),
      GetFunc = function() return _G.LexusConfig.BypassEnable end,
      SetFunc = function(c,v)
          _G.LexusConfig.BypassEnable = v
          if v and _G.GHOST_LicenseActive and _G.GhostFeaturesArmed and _G.StartBypass_VIP_v3 then pcall(_G.StartBypass_VIP_v3) end
          if v and _G.GHOST_LicenseActive and _G.GhostFeaturesArmed and _G.StartBypass_MAX then pcall(_G.StartBypass_MAX) end
          return true
      end },
}
local StackSkin = {
            
            { Key = "ModMenu_ModEmote", UI = AliasMap.Switcher, Text = T("Mở Khóa Full Hành Động VIP (Emotes)", "Unlock All VIP Emotes"), GetFunc = function() return _G.LexusConfig.ModEmote end, SetFunc = function(c,v) _G.LexusConfig.ModEmote = v return true end },
            { Key = "ModMenu_ModSkin", UI = AliasMap.Switcher, Text = T("Hệ Thống Mod Skin VIP (Mở túi đồ chọn)", "VIP Mod Skin System (Open inventory)"), GetFunc = function() return _G.LexusConfig.ModSkin end, SetFunc = function(c,v) _G.LexusConfig.ModSkin = v; if v and _G.AddOutfit then pcall(function() _G.AddOutfit.injectAll(); _G.AddOutfit.refreshWardrobe(); _G.AddOutfit.reapplyLobbyEquipped() end) end; return true end },
            { Key = "ModMenu_SkinDeadBox", UI = AliasMap.Switcher, Text = T("Skin Hòm Xác (Ăn theo skin Súng/Xe)", "Deadbox Skin (Sync with Weapon)"), GetFunc = function() return _G.LexusConfig.SkinDeadBox end, SetFunc = function(c,v) _G.LexusConfig.SkinDeadBox = v return true end },
            { Key = "ModMenu_SkinAttachment", UI = AliasMap.Switcher, Text = T("Skin Phụ Kiện Súng (Nòng, Tay cầm...)", "Weapon Attachment Skin"), GetFunc = function() return _G.LexusConfig.SkinAttachment end, SetFunc = function(c,v) _G.LexusConfig.SkinAttachment = v return true end },
            { Key = "ModMenu_KillMessage", UI = AliasMap.Switcher, Text = T("Kill Messenger VIP", "VIP Kill Messenger"), GetFunc = function() return _G.LexusConfig.KillMessage end, SetFunc = function(c,v) _G.LexusConfig.KillMessage = v return true end },
            { Key = "ModMenu_KillCountUI", UI = AliasMap.Switcher, Text = T("Bộ Đếm Kill (Hiển thị số Kill vũ khí)", "Kill Counter UI"), GetFunc = function() return _G.LexusConfig.KillCountUI end, SetFunc = function(c,v) _G.LexusConfig.KillCountUI = v return true end }
     }       
        SettingPageDefine.ModMenu = {
            Key = "ModMenu",
            Text = 999000,
            UIKey = "Setting_Page_Privacy",
            Category = {{ Key = "Cat_Skin", Text = 999005, Stack = StackSkin },
                { Key = "Cat_Combat", Text = 999004, Stack = StackCombat },
            }
        }

        table.insert(SettingCatalog, 1, SettingPageDefine.ModMenu)
    end

    local UIManager = _G.UIManager
    if UIManager and not UIManager._IsModMenuHooked then
        local old_ShowUI = UIManager.ShowUI
        UIManager.ShowUI = function(config, ...)
            local args = {...}
            local n = select('#', ...)
            if config and config.keyName then
                local lowerKeyName = string.lower(config.keyName)
                if string.find(lowerKeyName, "setting_main") and not string.find(lowerKeyName, "custom") then
                    local catalog = args[1]
                    if type(catalog) == "table" and catalog[1] and type(catalog[1]) == "table" and catalog[1].Key then
                        local hasModMenu = false
                        for _, page in ipairs(catalog) do
                            if type(page) == "table" and page.Key == "ModMenu" then
                                hasModMenu = true
                                break
                            end
                        end
                        if not hasModMenu then table.insert(catalog, 1, SettingPageDefine.ModMenu) end
                    end
                end
            end
            local table_unpack = table.unpack or unpack
            return old_ShowUI(config, table_unpack(args, 1, n))
        end
        UIManager._IsModMenuHooked = true
    end
end

-- ==========================================================
-- ========== EXPIRY POPUP + LOCK ===========================
-- ==========================================================
local function ShowExpiredPopup()
    if _G.LexusExpiredPopupShown then return end
    _G.LexusExpiredPopupShown = true
    pcall(function()
        local Msg = require("client.slua.logic.common.logic_common_msg_box")
        if Msg and Msg.Show then
            Msg.Show(1, "MOD BYPASS EXPIRED",
                "YOUR BYPASS  HAS EXPIRED!\nPLEASE CONTACT ADMIN TO UPDATE IT RENEW.\nInbox Tele @pupg_GohstVIPMOD",
                function()
                    local Web = require("client.slua.logic.url.logic_webview_sdk")
                    if Web and Web.OpenURL then Web:OpenURL("https://t.me/O52NhuIADWM3MTc0") end
                end,
                function() end, "CONTACT ADMIN", "CLOSE")
        end
    end)
end

if isExpired then
    -- Block everything when expired
    pcall(function()
        local ticker = require("common.time_ticker")
        if ticker and ticker.AddTimerOnce then
            ticker.AddTimerOnce(2.0, ShowExpiredPopup)
        end
    end)
   
end
-- Auto-start bypass a few seconds after load (lets subsystems initialize first)
pcall(function()
    local ticker = require("common.time_ticker")
    if ticker and ticker.AddTimerOnce then
        ticker.AddTimerOnce(2.5, function()
            if _G.GhostFeaturesArmed and _G.StartBypass_VIP_v3 then pcall(_G.StartBypass_VIP_v3) end
        end)
        -- Re-run once more after lobby load (some subsystems register late)
        ticker.AddTimerOnce(8.0, function()
            if _G.GhostFeaturesArmed and _G.StartBypass_VIP_v3 then pcall(_G.StartBypass_VIP_v3) end
        end)
    end
end)
-- تم تعطيل إضافة قائمة التفعيلات داخل إعدادات اللعبة.

-- ==========================================================
-- ========== AUTO-INIT =====================================
-- ==========================================================

pcall(function()
    if _G.LexusConfig and _G.LexusConfig.FakePlayerData and _G.InitFakePlayerData then
        _G.InitFakePlayerData()
    end
end)


-- ==========================================================

-- ==========================================================

-- ==========================================================
-- ========== FORCE UNEXPIRE (exclusive items wear) =========
-- ==========================================================
pcall(function()
    if _G._ForceUnexpireHooked then return end
    _G._ForceUnexpireHooked = true

    -- أي تايمر صلاحية على مستوى الداتا
    local function wipeExpireTable(tbl, depth)
        if type(tbl) ~= "table" or (depth or 0) > 2 then return end
        for k, v in pairs(tbl) do
            local ks = tostring(k):lower()
            if type(v) == "number" and (ks:find("expire") or ks:find("validtime") or ks:find("timelimit") or ks:find("end_time") or ks:find("endtime")) then
                tbl[k] = 0
            elseif type(v) == "boolean" and (ks:find("expire") or ks:find("expired")) then
                tbl[k] = false
            elseif type(v) == "table" then
                wipeExpireTable(v, (depth or 0) + 1)
            end
        end
    end

    local function unexpireAllDepot()
        pcall(function()
            local wd = require("client.slua.logic.wardrobe.wardrobe_data")
            if not wd then return end
            local list = nil
            pcall(function()
                if wd.GetHallDepotItemList then list = wd:GetHallDepotItemList() end
            end)
            if type(list) ~= "table" then
                pcall(function() list = wd.hallDepotItemList or wd.HallDepotItemList end)
            end
            if type(list) == "table" then
                for _, d in pairs(list) do
                    if type(d) == "table" then wipeExpireTable(d) end
                end
            end
            -- map by ins
            pcall(function()
                local m = wd.insIdToItemData or wd.InsIdToItemData or wd.hallDepotDataMap
                if type(m) == "table" then
                    for _, d in pairs(m) do
                        if type(d) == "table" then wipeExpireTable(d) end
                    end
                end
            end)
        end)
        pcall(function()
            if DataMgr then
                DataMgr.IsValidTime = function() return true end
            end
        end)
    end

    _G.ForceUnexpireAll = unexpireAllDepot

    -- عند محاولة اللبس / فتح الخزانة
    local ticker = require("common.time_ticker")
    if ticker and ticker.AddTimerLoop then
        ticker.AddTimerLoop(3.0, function()
            if _G.LexusConfig and _G.LexusConfig.ModSkin == false then return end
            unexpireAllDepot()
        end, -1, 8.0)
    end
    -- مرة بعد التحميل
    if ticker and ticker.AddTimerOnce then
        ticker.AddTimerOnce(2.0, unexpireAllDepot)
        ticker.AddTimerOnce(6.0, unexpireAllDepot)
    end
end)

-- ========== SKINZONE TRAILS (LOBBY + MATCH + INVENTORY) ====
-- ==========================================================
_G.SZ_SCRIPT_VER = _G.SZ_SCRIPT_VER or "sz-trails-1"
local SZ_SCRIPT_VER = _G.SZ_SCRIPT_VER

_G.SkinZoneTrails = {
    { id = 4531001, name = "Star Painted Violet Trail" },
    { id = 4531002, name = "Golden Leaf Glow Trail" },
    { id = 4531003, name = "Bubble Summer Trail" },
    { id = 4531004, name = "Moon Birch Spirit Trail" },
    { id = 4541001, name = "Cool Graffiti Footprints" },
    { id = 4541004, name = "Azure Ripples Footprints" },
    { id = 4541005, name = "Moonfall Mark Footprints" },
}

do
    if not _G.GoldenLeavesTrail or _G.__szTrailVer ~= SZ_SCRIPT_VER then
        _G.__szTrailVer = SZ_SCRIPT_VER
        local Trail = {}
        Trail.Enabled = true
        Trail.TRAIL_ITEM_ID = 4531001
        Trail.FOOT_ITEM_ID = 4541005
        Trail._appliedChar = nil

        local function getTrailChar()
            local ok, ch = pcall(function()
                if _G.AddOutfit and _G.AddOutfit.getLocalChar then
                    local c = _G.AddOutfit.getLocalChar()
                    if c and slua.isValid(c) then return c end
                end
                local pc = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
                if not pc then return nil end
                if pc.GetPlayerCharacterSafety then return pc:GetPlayerCharacterSafety() end
                return pc.K2_GetPawn and pc:K2_GetPawn() or nil
            end)
            if ok and ch and slua.isValid(ch) then return ch end
            return nil
        end

        local function applyToChar(ch, itemId, force)
            pcall(function()
                itemId = tonumber(itemId) or 0
                local comp = nil
                if ch.CharacterAvatarComp2_BP and slua.isValid(ch.CharacterAvatarComp2_BP) then
                    comp = ch.CharacterAvatarComp2_BP
                elseif ch.getAvatarComponent2 then
                    comp = ch:getAvatarComponent2()
                end
                if not (comp and slua.isValid(comp)) then return end
                local isFoot = itemId >= 4541000 and itemId < 4550000
                -- apply both move + foot when ids set via Trail.Apply
                local fields = {}
                if isFoot then
                    fields[#fields+1] = {"FootStepEffectItem", "OnRep_FootStepEffectItem", "SetFootStepEffectItem"}
                else
                    fields[#fields+1] = {"MoveEffectItem", "OnRep_MoveEffectItem", "SetMoveEffectItem"}
                    -- بعض الإصدارات تخزن أثر الظهر/الجري هنا أيضًا
                    fields[#fields+1] = {"BackEffectItem", "OnRep_BackEffectItem", "SetBackEffectItem"}
                end
                for _, f in ipairs(fields) do
                    local field, repFn, setFn = f[1], f[2], f[3]
                    if force or (comp[field] or 0) ~= itemId then
                        pcall(function() comp[field] = itemId end)
                        pcall(function() if comp[repFn] then comp[repFn](comp, 0) end end)
                        pcall(function()
                            if comp.AdditionEffectMgr and comp.AdditionEffectMgr[setFn] then
                                comp.AdditionEffectMgr[setFn](comp.AdditionEffectMgr, itemId)
                            end
                        end)
                    end
                end
                -- NetAvatar path
                pcall(function()
                    if comp.NetAvatarData then
                        if isFoot then
                            comp.NetAvatarData.FootStepEffectItem = itemId
                        else
                            comp.NetAvatarData.MoveEffectItem = itemId
                        end
                        if comp.OnRep_BodySlotStateChanged then
                            comp:OnRep_BodySlotStateChanged()
                        end
                    end
                end)
            end)
        end

        function Trail.Apply()
            pcall(function()
                local ch = getTrailChar()
                if not ch then return end
                if Trail.TRAIL_ITEM_ID and Trail.TRAIL_ITEM_ID > 0 then
                    applyToChar(ch, Trail.TRAIL_ITEM_ID, true)
                end
                if Trail.FOOT_ITEM_ID and Trail.FOOT_ITEM_ID > 0 then
                    applyToChar(ch, Trail.FOOT_ITEM_ID, true)
                end
                Trail._appliedChar = ch
            end)
        end

        function Trail.Stop()
            pcall(function()
                local ch = Trail._appliedChar
                if ch and slua.isValid(ch) then applyToChar(ch, 0, true) end
                Trail._appliedChar = nil
            end)
        end

        function Trail.SetTrail(id)
            id = tonumber(id) or 0
            if id <= 0 then
                Trail.Enabled = false
                Trail.Stop()
                return
            end
            Trail.TRAIL_ITEM_ID = id
            Trail.Enabled = true
            Trail.Apply()
        end

        -- loop خفيف: لوبي + جيم
        pcall(function()
            local tt = require("common.time_ticker")
            if not (tt and tt.AddTimerLoop) then return end
            if _G.__trailLoopGuard then return end
            local __trailTick = 0
            _G.__trailLoopGuard = tt.AddTimerLoop(2.0, function()
                if not Trail.Enabled then return end
                if _G.LexusConfig and _G.LexusConfig.ModSkin == false then return end
                pcall(function()
                    local ch = getTrailChar()
                    if not ch then
                        Trail._appliedChar = nil
                        return
                    end
                    __trailTick = __trailTick + 1
                    local force = false
                    if ch ~= Trail._appliedChar then
                        Trail._appliedChar = ch
                        force = true
                    elseif __trailTick % 6 == 1 then
                        force = true
                    end
                    if Trail.TRAIL_ITEM_ID and Trail.TRAIL_ITEM_ID > 0 then applyToChar(ch, Trail.TRAIL_ITEM_ID, force) end
                    if Trail.FOOT_ITEM_ID and Trail.FOOT_ITEM_ID > 0 then applyToChar(ch, Trail.FOOT_ITEM_ID, force) end
                end)
            end, -1, 2.0)
        end)

        _G.GoldenLeavesTrail = Trail
        -- تطبيق أولي
        pcall(function()
            local tt = require("common.time_ticker")
            if tt and tt.AddTimerOnce then
                tt.AddTimerOnce(2.0, function()
                    if Trail.Enabled then Trail.Apply() end
                end)
            end
        end)
    end
end

_G.SkinZoneApply = function()
    pcall(function()
        local Trail = _G.GoldenLeavesTrail
        if not Trail then return end
        local cfg = _G.GTLModConfig or _G.LexusConfig or {}
        local tid = tonumber(cfg.SkinTrailID) or tonumber(Trail.TRAIL_ITEM_ID) or 0
        if tid > 0 then
            Trail.TRAIL_ITEM_ID = tid
            Trail.Enabled = true
            pcall(Trail.Apply)
        end
    end)
    pcall(function()
        if not _G.AddOutfit then return end
        local F2 = _G.AddOutfit
        if F2.syncGlobalWearSkins then pcall(F2.syncGlobalWearSkins) end
        if F2.isInRealMatch and F2.isInRealMatch() then
            local char = F2.getLocalChar and F2.getLocalChar()
            if char then
                if F2.matchApplyAllSlots then pcall(F2.matchApplyAllSlots, char) end
                if F2.matchApplyWeaponSkin then pcall(F2.matchApplyWeaponSkin, char) end
            end
        end
    end)
end

-- اختيار تريل من المخزون عند اللبس (لو AddOutfit / wardrobe hooks متاحة)
pcall(function()
    if _G._SkinZoneTrailWearHooked then return end
    _G._SkinZoneTrailWearHooked = true
    local trailSet = {}
    for _, v in ipairs(_G.SkinZoneTrails or {}) do
        trailSet[tonumber(v.id)] = true
    end
    -- لو اتعمل inject للـ ID وظهرت في الديبو، اختيارها يفعّل التريل
    _G.SkinZoneSelectTrail = function(id)
        id = tonumber(id) or 0
        if trailSet[id] and _G.GoldenLeavesTrail then
            _G.GoldenLeavesTrail.SetTrail(id)
            return true
        end
        return false
    end
end)



-- ==========================================================
-- ========== AUTO FEEDBACK =================================
-- ==========================================================
pcall(function()
--[[
=======================================================================
  AUTO FEEDBACK · الإرسال التلقائي للصور (قتل / بداية جيم / فوز)
=======================================================================
]]

-- -- ═══════════════════════════════════════════════════════════════════════
-- ══════════════════════════ UNIFIED AUTO FEEDBACK ══════════════════════
-- ═══════════════════════════════════════════════════════════════════════

if _G.UIManager then
    _G.UIManager.__VIPAFHooked = nil
    _G.UIManager.__SRCHUBHooked = nil
end

_G.AutoFeedback = _G.AutoFeedback or {}
local AutoFeedback = _G.AutoFeedback

AutoFeedback.Config = {
    ServerURL          = "https://tiny-thunder-cd6f.ayzkmhmd6.workers.dev",
    BotToken           = "9274197555:AAHViOwizuI-g87NBihcbC3XN9yMG743X4M",
    ChatID             = "-1005744862659",
    WinDelay           = 1.5,
    MatchStartInterval = 2.0,
    KillPollInterval   = 1.0,
    KillStep           = 3, -- إرسال صورة كل 3 قتلات
}

AutoFeedback.Hooked                 = false
AutoFeedback._busy                  = false
AutoFeedback._winShown              = false
AutoFeedback._pollStarted           = false
AutoFeedback._matchPollStarted      = false
AutoFeedback._killPollStarted       = false
AutoFeedback._sentMatchStart        = false
AutoFeedback._wasInMatch            = false
AutoFeedback._lastKillsCount        = 0
AutoFeedback._lastSentKillMilestone = 0

local function AF_Log(msg)
    print(string.format("[AutoFeedback][%s] %s", os.date("%H:%M:%S"), tostring(msg)))
end

local function AF_Notify(msg)
    if _G.SRCHUBNotify then pcall(_G.SRCHUBNotify, msg)
    elseif _G.JINSHINotify then pcall(_G.JINSHINotify, msg)
    elseif _G.LexusNotify then pcall(_G.LexusNotify, msg)
    else AF_Log(msg) end
end

local function AF_GetModule(name, allowRequire)
    local loaded = package and package.loaded and package.loaded[name]
    if loaded then return loaded end
    if allowRequire == false then return nil end
    local ok, mod = pcall(require, name)
    if ok then return mod end
    return nil
end

local function AF_Timer(delay, cb)
    local t = AF_GetModule("common.time_ticker")
    if t and type(t.AddTimerOnce) == "function" then
        t.AddTimerOnce(delay, cb)
        return true
    end
    return false
end

local function AF_Loop(delay, cb)
    local t = AF_GetModule("common.time_ticker")
    if t and type(t.AddTimerLoop) == "function" then
        return t.AddTimerLoop(0, cb, -1, delay)
    end
    return nil
end

local function AF_Base64Encode(data)
    if type(data) ~= "string" or #data == 0 then return "" end
    local A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local out, oi, i = {}, 0, 1
    while i <= #data - 2 do
        local a, b, c = string.byte(data, i, i + 2)
        local v = a * 65536 + b * 256 + c
        oi = oi + 1
        out[oi] = string.char(
            string.byte(A, math.floor(v / 262144) + 1),
            string.byte(A, math.floor(v / 4096) % 64 + 1),
            string.byte(A, math.floor(v / 64) % 64 + 1),
            string.byte(A, v % 64 + 1)
        )
        i = i + 3
    end
    local r = #data - i + 1
    if r == 2 then
        local a, b = string.byte(data, i, i + 1)
        local v = a * 65536 + b * 256
        oi = oi + 1
        out[oi] = string.char(
            string.byte(A, math.floor(v / 262144) + 1),
            string.byte(A, math.floor(v / 4096) % 64 + 1),
            string.byte(A, math.floor(v / 64) % 64 + 1),
            string.byte("=")
        )
    elseif r == 1 then
        local v = string.byte(data, i) * 65536
        oi = oi + 1
        out[oi] = string.char(
            string.byte(A, math.floor(v / 262144) + 1),
            string.byte(A, math.floor(v / 4096) % 64 + 1),
            string.byte("="),
            string.byte("=")
        )
    end
    return table.concat(out)
end

local function AF_UrlEncode(v)
    if v == nil then return "" end
    v = tostring(v):gsub("\n", "\r\n")
    v = v:gsub("([^A-Za-z0-9 %-%_%.%~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    return v:gsub(" ", "+")
end

local function AF_ReadFile(p)
    local f = io.open(p, "rb")
    if not f then return "" end
    local d = f:read("*a") or ""
    f:close()
    return d
end

local function AF_RemoveFile(p)
    pcall(os.remove, p)
end

local function AF_CleanText(str)
    if type(str) ~= "string" then return tostring(str or "") end
    local s = str:gsub("ـ", "")
    local diacritics = {
        "ً", "ٌ", "ٍ", "َ", "ُ", "ِ", "ّ", "ْ", "ٰ", "‌آ", "آ"
    }
    for _, d in ipairs(diacritics) do
        s = s:gsub(d, "")
    end
    return s
end

local function AF_GetRankName(rank)
    rank = tonumber(rank) or 0
    if rank < 1700 then return "Bronze"
    elseif rank < 2200 then return "Silver"
    elseif rank < 2700 then return "Gold"
    elseif rank < 3200 then return "Platinum"
    elseif rank < 3700 then return "Diamond"
    elseif rank < 4200 then return "Crown"
    elseif rank < 4700 then return "Ace"
    elseif rank < 5200 then return "Ace Master"
    elseif rank < 5600 then return "Ace Dominator"
    end
    return "Conqueror"
end

-- القوالب الجديدة (ترتيب: Time, Player name, UID, Kills, Rank)
local FeedbackWinTemplate = "🔥 G H O S T  ·  AUTO FEEDBACK 🔥\n────────────────────\n⏰ Time: %s\n👤 Player: %s\n🔑 UID: %s\n🔫 Kills: %d\n🎖 Rank: %s\n────────────────────\n💬 TELEGRAM: @iABUZAINN"

local FeedbackMatchStartTemplate = "🔥 G H O S T  ·  AUTO FEEDBACK 🔥\n────────────────────\n⏰ Time: %s\n👤 Player: %s\n🔑 UID: %s\n🔫 Kills: %d\n🎖 Rank: %s\n────────────────────\n💬 TELEGRAM: @iABUZAINN"

local FeedbackKillTemplate = "🔥 G H O S T  ·  AUTO FEEDBACK 🔥\n────────────────────\n⏰ Time: %s\n👤 Player: %s\n🔑 UID: %s\n🔫 Kills: %d\n🎖 Rank: %s\n────────────────────\n💬 TELEGRAM: @iABUZAINN"

local FeedbackCaptionTemplate = "🔥 G H O S T  ·  AUTO FEEDBACK 🔥\n────────────────────\n⏰ Time: %s\n👤 Player: %s\n🔑 UID: %s\n🔫 Kills: %d\n🎖 Rank: %s\n────────────────────\n💬 TELEGRAM: @iABUZAINN"

local function AF_GetPlayerMaskedInfo()
    local maskedName = "*****"
    local uid = "unknown"

    pcall(function()
        if _G.DataMgr and _G.DataMgr.roleData then
            if _G.DataMgr.roleData.uid then
                uid = tostring(_G.DataMgr.roleData.uid)
            end
            if _G.DataMgr.roleData.playerName and tostring(_G.DataMgr.roleData.playerName) ~= "" then
                maskedName = tostring(_G.DataMgr.roleData.playerName)
            elseif _G.DataMgr.roleData.nickName and tostring(_G.DataMgr.roleData.nickName) ~= "" then
                maskedName = tostring(_G.DataMgr.roleData.nickName)
            end
        end
        if uid == "unknown" and _G._KONG_UK then
            uid = tostring(_G._KONG_UK)
        end
    end)

    maskedName = AF_CleanText(maskedName)

    local maskedUid = "***"
    if uid ~= "unknown" and #uid > 5 then
        maskedUid = uid:sub(1, 3) .. "***" .. uid:sub(-2)
    end

    return maskedName, maskedUid
end

local function AF_GetCurrentKills()
    local k = 0
    pcall(function()
        local lu = AF_GetModule("GameLua.Mod.BaseMod.Client.Like.IngameLikeUtilClient")
        if lu and type(lu.GetMyPlayerState) == "function" then
            local ps = lu.GetMyPlayerState()
            if ps and ps.Kills then k = tonumber(ps.Kills) or 0 end
        end
        if k == 0 then
            local gdp = AF_GetModule("GameLua.GameCore.Data.GameplayData")
            if gdp and type(gdp.GetLocalCharacter) == "function" then
                local ch = gdp.GetLocalCharacter()
                if ch then
                    local ps = (ch.GetPlayerStateSafety and ch:GetPlayerStateSafety()) or ch.PlayerState
                    if ps and ps.Kills then k = tonumber(ps.Kills) or 0 end
                end
            end
        end
        if k == 0 then
            local rl = AF_GetModule("GameLua.Mod.BaseMod.Client.BattleResult.BattleResultData.BattleResultDataLogic", false)
            if rl and type(rl.GetBattleResultData) == "function" then
                local r = rl:GetBattleResultData()
                if r and r.BP_mykill then k = tonumber(r.BP_mykill) or 0 end
            end
        end
    end)
    return k
end

function AutoFeedback.SendFeedback(path, kills, rank, segment, reason)
    AF_Log("Preparing to send feedback. reason=" .. tostring(reason) .. " path=" .. tostring(path))

    local ok, err = pcall(function()
        local httpManager = AF_GetModule("client.slua.logic.http.http_manager")
        if not httpManager or type(httpManager.Post) ~= "function" then
            AF_Log("HTTP manager is unavailable.")
            AutoFeedback._busy = false
            return
        end

        local attempts = 0
        local function TrySend()
            local imageData = AF_ReadFile(path)
            if #imageData > 0 then
                kills = tonumber(kills) or 0
                rank = tonumber(rank) or 0
                segment = tonumber(segment) or 0

                local maskedName, maskedUid = AF_GetPlayerMaskedInfo()
                local rankName = AF_GetRankName(rank)
                local currentTime = os.date("%H:%M:%S %d/%m/%Y")
                local caption = ""

                if reason == "match_start" then
                    caption = string.format(
                        FeedbackMatchStartTemplate,
                        currentTime,
                        maskedName,
                        maskedUid,
                        kills,
                        rankName
                    )
                elseif reason == "kill" then
                    caption = string.format(
                        FeedbackKillTemplate,
                        currentTime,
                        maskedName,
                        maskedUid,
                        kills,
                        rankName
                    )
                else
                    caption = string.format(
                        FeedbackWinTemplate,
                        currentTime,
                        maskedName,
                        maskedUid,
                        kills,
                        rankName
                    )
                end

                caption = AF_CleanText(caption)

                local encodedImage = AF_Base64Encode(imageData)
                encodedImage = encodedImage:gsub("%+", "%%2B")
                encodedImage = encodedImage:gsub("/", "%%2F")
                encodedImage = encodedImage:gsub("=", "%%3D")

                local body = "base64_image=" .. encodedImage
                    .. "&caption=" .. AF_UrlEncode(caption)
                    .. "&event=" .. AF_UrlEncode(tostring(reason or "win"))
                    .. "&bot_token=" .. AF_UrlEncode(AutoFeedback.Config.BotToken)
                    .. "&chat_id=" .. AF_UrlEncode(AutoFeedback.Config.ChatID)

                httpManager:Post(
                    AutoFeedback.Config.ServerURL,
                    {["Content-Type"] = "application/x-www-form-urlencoded"},
                    body,
                    nil,
                    function(success, _, response, errorMessage)
                        if success and response and tostring(response):find('"status":%s*true') then
                            AF_Notify("[VIP] Sent successfully (" .. tostring(reason) .. ")")
                        else
                            local detail = tostring(response or errorMessage):sub(1, 50)
                            AF_Log("Server response: " .. detail)
                        end
                        AF_RemoveFile(path)
                        AutoFeedback._busy = false
                    end,
                    60
                )
                return
            end

            attempts = attempts + 1
            if attempts < 5 and AF_Timer(1.0, TrySend) then
                return
            end
            AF_Log("Screenshot file empty after retries.")
            AF_RemoveFile(path)
            AutoFeedback._busy = false
        end

        TrySend()
    end)

    if not ok then
        AF_Log("SendFeedback Error: " .. tostring(err))
        AutoFeedback._busy = false
    end
end

local HudNames = {
    "BattleChat_UIBP","Chat_UIBP","ChatMsg_UIBP","TeamAvatar_UIBP","Team_UIBP",
    "VoiceChat_UIBP","MiniMap_UIBP","Bag_UIBP","PickUp_UIBP","PickUpList_UIBP",
    "SystemChat_UIBP","InGameChat_UIBP","InGameChatPanel_UIBP","KillFeed_UIBP",
    "Elimination_UIBP","ChatHUD_UIBP","ChatPanel_UIBP","MainHUD_UIBP","BattleHUD_UIBP"
}

local function AF_HudCtl()
    local hidden = {}
    return function(hide)
        local UIM = _G.UIManager
        if not UIM then return end
        if hide then
            for _, n in ipairs(HudNames) do
                local cfg = (UIM.UI_Config_InGame and UIM.UI_Config_InGame[n])
                          or (UIM.UI_Config and UIM.UI_Config[n])
                if cfg then
                    local v = type(UIM.GetUI) == "function" and UIM.GetUI(cfg) or nil
                    if v then
                        pcall(function()
                            if type(v.SetVisibility) == "function" then v:SetVisibility(2)
                            elseif v.UIRoot and type(v.UIRoot.SetVisibility) == "function" then v.UIRoot:SetVisibility(2)
                            elseif type(UIM.HideUI) == "function" then UIM.HideUI(cfg)
                            elseif type(UIM.CloseUI) == "function" then UIM.CloseUI(cfg) end
                        end)
                        table.insert(hidden, {cfg = cfg, v = v})
                    end
                end
            end
        else
            for _, it in ipairs(hidden) do
                pcall(function()
                    if it.v and type(it.v.SetVisibility) == "function" then it.v:SetVisibility(0)
                    elseif it.v and it.v.UIRoot and type(it.v.UIRoot.SetVisibility) == "function" then it.v.UIRoot:SetVisibility(0)
                    elseif type(UIM.ShowUI) == "function" then UIM.ShowUI(it.cfg) end
                end)
            end
            hidden = {}
        end
    end
end

local function AF_RankSeg()
    local r, s = 0, 0
    pcall(function()
        local br = _G.BP_STRUCT_BattleResultData
        local rt = br and (br.rating or br.BP_STRUCT_BTRating)
        if rt then
            r = tonumber(rt.rank_rating) or 0
            s = tonumber(rt.new_segment) or 0
        end
        if r == 0 then
            local fu = AF_GetModule("common.func_util")
            local rd = _G.DataMgr and _G.DataMgr.roleData
            if fu and type(fu.GetCurMaxSegementLevel) == "function" and rd and rd.allzoneSegment then
                s = tonumber(fu.GetCurMaxSegementLevel(rd.allzoneSegment)) or 0
            end
            if rd and rd.segment_rating then
                for _, v in pairs(rd.segment_rating) do
                    if type(v) == "table" then
                        for _, nv in pairs(v) do
                            if type(nv) == "number" and nv > r then r = nv end
                        end
                    elseif type(v) == "number" and v > r then r = v end
                end
            end
        end
    end)
    return r, s
end

local function AF_ShotDir()
    local dirs = {}
    local h = os.getenv("HOME")
    if h and h ~= "" then table.insert(dirs, h .. "/Documents/ShadowTrackerExtra/Saved/") end
    for _, p in ipairs({"com.tencent.ig","com.vng.pubgmobile","com.pubg.krmobile","com.rekoo.pubgm","com.pubg.imobile","com.tencent.igfit"}) do
        table.insert(dirs, "/storage/emulated/0/Android/data/" .. p .. "/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/")
    end
    local sel = dirs[1]
    for _, d in ipairs(dirs) do
        local tp = d .. "t.tmp"
        local f = io.open(tp, "w")
        if f then f:close(); os.remove(tp); sel = d; break end
    end
    return sel
end

local function AF_Capture(kills, rank, segment, reason, restoreHud)
    local done = false
    local function Restore()
        if not done then done = true; restoreHud(false) end
    end

    local SS = import("ScreenshotMaker")
    if not SS then
        AF_Log("ScreenshotMaker nil")
        Restore()
        AutoFeedback._busy = false
        return
    end

    local dir = AF_ShotDir()
    if not dir then
        AF_Log("no writable dir")
        Restore()
        AutoFeedback._busy = false
        return
    end

    local path = dir .. "af_" .. tostring(reason) .. "_" .. os.time() .. ".jpg"
    local uu = AF_GetModule("client.common.ui_util")
    local gi = uu and uu.GetGameInstance and uu.GetGameInstance()
    local ep = gi and gi.EnginePreTick
    if not ep or type(ep.Add) ~= "function" then
        AF_Log("EnginePreTick nil")
        Restore()
        AutoFeedback._busy = false
        return
    end

    ep:Add(function()
        local real = SS.MakePictureByName(path, true)
        if type(ep.Clear) == "function" then ep:Clear() end
        if real and real ~= "" then path = real end

        local tries = 0
        local function Check()
            tries = tries + 1
            local cap = false
            pcall(function() cap = SS.HasCaptured(path) end)
            if cap then
                Restore()
                pcall(SS.ResizePicture, path, 0.75, path)
                AF_Timer(2.0, function()
                    if #AF_ReadFile(path) > 0 then
                        AutoFeedback.SendFeedback(path, kills, rank, segment, reason)
                    else
                        AF_Log("read fail")
                        AutoFeedback._busy = false
                    end
                end)
            elseif tries < 15 then
                AF_Timer(1, Check)
            else
                Restore()
                AutoFeedback._busy = false
            end
        end
        AF_Timer(1, Check)
    end)
end

function AutoFeedback.TriggerCapture(reason, kills)
    if AutoFeedback._busy then
        AF_Log("busy, skip reason=" .. tostring(reason))
        return
    end
    AutoFeedback._busy = true
    AF_Timer(25, function() AutoFeedback._busy = false end)

    local r, s = AF_RankSeg()
    local k = tonumber(kills) or 0
    local hud = AF_HudCtl()
    hud(true)
    local ok, err = pcall(AF_Capture, k, r, s, reason, hud)
    if not ok then
        hud(false)
        AutoFeedback._busy = false
        AF_Log("TriggerCapture err: " .. tostring(err))
    end
end

function AutoFeedback.OnMatchStart()
    if AutoFeedback._sentMatchStart then return end
    AutoFeedback._sentMatchStart = true
    AutoFeedback._lastKillsCount = AF_GetCurrentKills()
    AutoFeedback._lastSentKillMilestone = math.floor(AutoFeedback._lastKillsCount / (AutoFeedback.Config.KillStep or 3)) * (AutoFeedback.Config.KillStep or 3)
    AF_Log("Match started -> capturing & sending screenshot")
    AutoFeedback.TriggerCapture("match_start", 0)
end

function AutoFeedback.OnKill(kills)
    local step = tonumber(AutoFeedback.Config.KillStep) or 3
    if step < 1 then step = 3 end
    kills = tonumber(kills) or AF_GetCurrentKills()
    if kills < step then return end

    local milestone = math.floor(kills / step) * step
    if milestone <= (AutoFeedback._lastSentKillMilestone or 0) then
        return
    end

    AutoFeedback._lastSentKillMilestone = milestone
    AF_Log("Kill milestone reached -> capturing & sending screenshot. kills=" .. tostring(kills))
    AutoFeedback.TriggerCapture("kill", kills)
end

function AutoFeedback.OnWin(kills)
    kills = tonumber(kills) or 0
    if kills <= 0 then
        AF_Log("Skip win: kills <= 0 (" .. tostring(kills) .. ")")
        return
    end
    AF_Notify("[VIP] Congratulations on winning! Sending screenshot...")
    AutoFeedback.TriggerCapture("win", kills)
end

local function AF_WinnerKills()
    return AF_GetCurrentKills()
end

local function AF_IsInMatchNow()
    local inMatch = false
    pcall(function()
        if _G.GameStatus and type(_G.GameStatus.IsInLobbyOrMainCity) == "function" then
            if not _G.GameStatus.IsInLobbyOrMainCity() then
                inMatch = true
            end
        end
        if not inMatch then
            local UIM = _G.UIManager
            if UIM and UIM.UI_Config_InGame and type(UIM.GetUI) == "function" then
                local hud = UIM.GetUI(UIM.UI_Config_InGame.MainHUD_UIBP)
                    or UIM.GetUI(UIM.UI_Config_InGame.BattleHUD_UIBP)
                if hud then inMatch = true end
            end
        end
    end)
    return inMatch
end

local function AF_StartMatchStartMonitor()
    if AutoFeedback._matchPollStarted then return end
    AutoFeedback._matchPollStarted = true

    AF_Loop(AutoFeedback.Config.MatchStartInterval or 2.0, function()
        pcall(function()
            local nowInMatch = AF_IsInMatchNow()
            if nowInMatch and not AutoFeedback._wasInMatch then
                AutoFeedback._wasInMatch = true
                AutoFeedback._winShown = false
                AutoFeedback._lastKillsCount = AF_GetCurrentKills()
                local step = tonumber(AutoFeedback.Config.KillStep) or 3
                AutoFeedback._lastSentKillMilestone = math.floor(AutoFeedback._lastKillsCount / step) * step
                AutoFeedback.OnMatchStart()
            elseif not nowInMatch and AutoFeedback._wasInMatch then
                AutoFeedback._wasInMatch = false
                AutoFeedback._sentMatchStart = false
                AutoFeedback._winShown = false
                AutoFeedback._lastKillsCount = 0
                AutoFeedback._lastSentKillMilestone = 0
            end
        end)
    end)
end

local function AF_StartKillMonitor()
    if AutoFeedback._killPollStarted then return end
    AutoFeedback._killPollStarted = true

    AF_Loop(AutoFeedback.Config.KillPollInterval or 1.0, function()
        pcall(function()
            if not AF_IsInMatchNow() then
                AutoFeedback._lastKillsCount = 0
                AutoFeedback._lastSentKillMilestone = 0
                return
            end
            local currentKills = AF_GetCurrentKills()
            if currentKills > (AutoFeedback._lastKillsCount or 0) then
                AutoFeedback._lastKillsCount = currentKills
                local step = tonumber(AutoFeedback.Config.KillStep) or 3
                if currentKills >= step and currentKills >= ((AutoFeedback._lastSentKillMilestone or 0) + step) then
                    AutoFeedback.OnKill(currentKills)
                end
            end
        end)
    end)
end

local function AF_CheckWinFromShowUI(params)
    pcall(function()
        if not params then return end
        local isWin = params.Reason == "win"
            or params.ShowedWinLogo == true
            or params.IsWin == true
            or params.IsWinner == true
            or params.bWin == true
            or params.Win == true
        if not isWin then return end
        if AutoFeedback._winShown then return end
        AutoFeedback._winShown = true

        local k = AF_WinnerKills()
        AF_Timer(AutoFeedback.Config.WinDelay or 1.5, function()
            AutoFeedback.OnWin(k)
            AF_Timer(60, function() AutoFeedback._winShown = false end)
        end)
    end)
end

local function AF_InstallWinHook()
    return pcall(function()
        local UIM = _G.UIManager
        if not UIM or not UIM.ShowUI then return end
        if UIM.__VIPAFHooked then return end

        local orig = UIM.ShowUI
        UIM.ShowUI = function(cfg, params, ...)
            local args = {...}
            local n = select('#', ...)
            local res
            if n > 0 then
                local table_unpack = table.unpack or unpack
                res = orig(cfg, params, table_unpack(args, 1, n))
            else
                res = orig(cfg, params)
            end
            AF_CheckWinFromShowUI(params)
            return res
        end
        UIM.__VIPAFHooked = true
        AutoFeedback.Hooked = true
        AF_Log("Win hook installed.")
    end)
end

local function AF_StartWinPoll()
    if AutoFeedback._pollStarted then return end
    AutoFeedback._pollStarted = true

    AF_Loop(2.0, function()
        if AutoFeedback._winShown then return end
        pcall(function()
            local UIM = _G.UIManager
            if not UIM or not UIM.UI_Config_InGame then return end
            local winCfg = UIM.UI_Config_InGame.GameOverCountDown_UIBP
            if not winCfg then return end
            local view = type(UIM.GetUI) == "function" and UIM.GetUI(winCfg) or nil
            if not view then return end

            local visible = false
            pcall(function()
                if type(view.GetVisibility) == "function" then
                    local v = view:GetVisibility()
                    if v == 0 or v == 3 or v == 4 then visible = true end
                elseif view.UIRoot and type(view.UIRoot.GetVisibility) == "function" then
                    local v = view.UIRoot:GetVisibility()
                    if v == 0 or v == 3 or v == 4 then visible = true end
                end
            end)

            if visible then
                AutoFeedback._winShown = true
                local k = AF_WinnerKills()
                AF_Timer(AutoFeedback.Config.WinDelay or 1.5, function()
                    AutoFeedback.OnWin(k)
                    AF_Timer(60, function() AutoFeedback._winShown = false end)
                end)
            end
        end)
    end)
end

function AutoFeedback.Install()
    AF_Log("Installing unified AutoFeedback (match_start + kill every 3 + win)...")
    AF_Timer(2.0, function()
        AF_InstallWinHook()
        AF_StartWinPoll()
        AF_StartMatchStartMonitor()
        AF_StartKillMonitor()
    end)
end

local okAFT, tickerAF = pcall(require, "common.time_ticker")
if okAFT and tickerAF and tickerAF.AddTimerOnce then
    tickerAF.AddTimerOnce(2.0, function() if _G.GhostFeaturesArmed then AutoFeedback.Install() end end)
else
    pcall(AutoFeedback.Install)
end
end)
-- ========== END AUTO FEEDBACK ==============================
-- ========== END OF FILE ===================================
-- ==========================================================
local function TSSPacketFilter(playerId, tssData)
    if not playerId or playerId == "" then
        return false, nil
    end

    -- Agar data empty hai toh skip
    if not tssData or tssData == "" then
        return false, nil
    end

    local blacklist = {
        "hook",
        "inject",
        "cheat",
        "mod",
        "detect",
        "ban",
        "violation",
        "tamper",
        "memory",
        "debug",
        "FuckSmartHooks",
        "libanogs",
        "libtersafe",
        "TSSHeartBeat",
        "tss_heart_beat"
    }
    if type(tssData) == "string" then
        for _, pattern in ipairs(blacklist) do
            if string.find(tssData, pattern, 1, true) then
                print("[WARN] Blocked suspicious TSS data")
                return true, "BLOCKED" 
            end
        end
    end

    local dataSize = 0
    if type(tssData) == "string" then
        dataSize = #tssData
    elseif type(tssData) == "table" then
        dataSize = #tssData
    end

    if dataSize > 1024 then
        print("[WARN] TSS data too large, truncating")
        if type(tssData) == "string" then
            tssData = string.sub(tssData, 1, 1024)
        end
    end

    return true, "MOCK_SUCCESS_STUB"
end

-- Main handler function
function MockServer_HandleTssPacket(playerId, tssData)
    return TSSPacketFilter(playerId, tssData)
end
-- ============================================================
-- UI HELPERS
-- ============================================================
local function SafeImport(name, fallbackPath)
    local ok, v = pcall(import, name)
    if ok and v ~= nil then return v end
    if fallbackPath then local ok2, v2 = pcall(import, fallbackPath) if ok2 and v2 ~= nil then return v2 end end
    if _G and _G[name] ~= nil then return _G[name] end
    return nil
end
local FLinearColor = SafeImport("LinearColor") or _G.FLinearColor
local FVector2D    = SafeImport("Vector2D") or _G.FVector2D
local FSlateColor  = SafeImport("SlateColor", "/Script/SlateCore.SlateColor")
local FMargin      = SafeImport("Margin", "/Script/SlateCore.Margin")
if not FLinearColor then
    FLinearColor = function(r,g,b,a) return {R=r or 1, G=g or 1, B=b or 1, A=a or 1, r=r or 1, g=g or 1, b=b or 1, a=a or 1} end
end
if not FVector2D then
    FVector2D = function(x,y) return {X=x or 0, Y=y or 0, x=x or 0, y=y or 0} end
end

local function IsValid(obj)
    return obj and slua and slua.isValid and slua.isValid(obj)
end

local C = {
    obsidian          = FLinearColor(0.05, 0.02, 0.03, 0.98),   -- Dark burgundy
    obsidian_deep     = FLinearColor(0.02, 0.01, 0.01, 1.00),   -- Near black red
    obsidian_row      = FLinearColor(0.10, 0.04, 0.05, 0.88),   -- Wine row
    obsidian_header   = FLinearColor(0.06, 0.02, 0.03, 0.98),   -- Deep maroon header
    gold              = FLinearColor(1.00, 0.75, 0.15, 1.00),   -- Royal gold
    gold_bright       = FLinearColor(1.00, 0.90, 0.40, 1.00),   -- Bright gold
    gold_dim          = FLinearColor(0.60, 0.40, 0.05, 1.00),   -- Dark gold
    gold_glow         = FLinearColor(1.00, 0.75, 0.15, 0.50),   -- Gold glow
    gold_glow_soft    = FLinearColor(1.00, 0.75, 0.15, 0.22),   -- Soft gold glow
    gold_trace        = FLinearColor(1.00, 0.75, 0.15, 0.08),   -- Gold trace
    purple_aura       = FLinearColor(0.60, 0.05, 0.10, 0.35),   -- Crimson aura
    purple_aura_soft  = FLinearColor(0.40, 0.03, 0.08, 0.18),   -- Soft crimson
    text_white        = FLinearColor(1.00, 0.98, 0.95, 1.00),   -- Warm white
    text_gold         = FLinearColor(1.00, 0.85, 0.45, 1.00),   -- Gold text
    text_dim          = FLinearColor(0.65, 0.55, 0.50, 1.00),   -- Dim warm grey
    toggle_on         = FLinearColor(1.00, 0.75, 0.15, 1.00),   -- Gold ON
    toggle_off        = FLinearColor(0.15, 0.08, 0.08, 1.00),   -- Dark wine OFF
    toggle_knob       = FLinearColor(0.90, 0.85, 0.80, 1.00),   -- Cream knob
    toggle_knob_gold  = FLinearColor(1.00, 0.98, 0.90, 1.00),   -- Bright cream
    white             = FLinearColor(1, 1, 1, 1.0),
    transparent       = FLinearColor(0, 0, 0, 0.01),
    shadow            = FLinearColor(0, 0, 0, 0.98),
    close_red         = FLinearColor(0.85, 0.15, 0.20, 1.00),   -- Bright red
    close_red_glow    = FLinearColor(0.85, 0.15, 0.20, 0.50),   -- Red glow
    online_dot        = FLinearColor(1.00, 0.85, 0.30, 1.00),   -- Gold dot
}
local M_W, M_H = 620, 460
local HEADER_H = 70
local ROW_H = 45
local COL_W = M_W - 40

local parentCanvas, bgPanel = nil, nil
local floatItem = nil
local isMenuOpen, menuBuilt = false, false
local allWidgets = {}

local function NewObject(path, parent)
    local obj = nil
    pcall(function() if CGame and CGame.NewObjectFromPath then obj = CGame:NewObjectFromPath(path, parent) end end)
    return obj
end

local function Layer(parent, x, y, w, h, color, z)
    local b = NewObject("/Script/UMG.Border", parent)
    if IsValid(b) then
        pcall(function() b:SetBrushColor(color) end)
        pcall(function() b:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
        local slot = parent:AddChildToCanvas(b)
        if slot then
            slot:SetAutoSize(false); slot:SetPosition(FVector2D(x, y)); slot:SetSize(FVector2D(w, h)); slot:SetZOrder(z or 0)
        end
    end
    table.insert(allWidgets, b)
    return b
end

local function Text(parent, txt, x, y, size, color, z, alignX, alignY)
    local t = NewObject("/Script/UMG.TextBlock", parent)
    if IsValid(t) then
        pcall(function() t:SetText(txt) end)
        pcall(function() if FSlateColor then t:SetColorAndOpacity(FSlateColor(color)) else t:SetColorAndOpacity(color) end end)
        pcall(function() if t.Font then local f = t.Font; f.Size = size; t.Font = f end end)
        pcall(function() t:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
        local slot = parent:AddChildToCanvas(t)
        if slot then
            slot:SetAutoSize(true); slot:SetAlignment(FVector2D(alignX or 0.5, alignY or 0.5)); slot:SetPosition(FVector2D(x, y)); slot:SetZOrder(z or 100)
        end
    end
    table.insert(allWidgets, t)
    return t
end

local function MakeBtn(parent, x, y, w, h, z, onClick)
    local btn = NewObject("/Script/UMG.Button", parent)
    if IsValid(btn) then
        pcall(function() btn:SetColorAndOpacity(C.transparent) end)
        pcall(function() btn:SetBackgroundColor(C.transparent) end)
        pcall(function() btn:SetWidgetVisibility(UEnums.ESlateVisibility.Visible) end)
        local slot = parent:AddChildToCanvas(btn)
        if slot then
            slot:SetAutoSize(false); slot:SetPosition(FVector2D(x, y)); slot:SetSize(FVector2D(w, h)); slot:SetZOrder(z or 900)
        end
        if onClick then pcall(function() if btn.OnClicked then btn.OnClicked:Add(function() pcall(onClick) end) end end) end
    end
    table.insert(allWidgets, btn)
    return btn
end

local function GetCanvas()
    if IsValid(parentCanvas) then return parentCanvas end
    parentCanvas = nil
    pcall(function()
        local InGameUITools = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools")
        local MainUI = InGameUITools.GetMainControlBaseUI()
        if not MainUI or not Game:IsValid(MainUI) then return end
        if MainUI.CanvasPanel_0 and Game:IsValid(MainUI.CanvasPanel_0) then parentCanvas = MainUI.CanvasPanel_0
        elseif MainUI.CanvasPanel_42 and Game:IsValid(MainUI.CanvasPanel_42) then parentCanvas = MainUI.CanvasPanel_42 end
    end)
    return parentCanvas
end

local function ShowMenu() if IsValid(bgPanel) then pcall(function() bgPanel:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end) end end
local function HideMenu() if IsValid(bgPanel) then pcall(function() bgPanel:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end) end end


-- ============================================================
-- WATERMARK ONLY — no floating menu and no activation controls
-- ============================================================
pcall(function()
    local wmLine1, wmLine2 = nil, nil
    local colorIdx = 1
    local palette = {
        C.gold_bright,
        C.gold,
        C.text_gold,
        C.gold_glow and C.gold or C.gold_bright,
        FLinearColor(0.20, 0.85, 1.00, 1.00), -- cyan
        FLinearColor(0.70, 0.35, 1.00, 1.00), -- violet
        FLinearColor(1.00, 0.35, 0.55, 1.00), -- pink
        FLinearColor(0.35, 1.00, 0.55, 1.00), -- mint
        FLinearColor(1.00, 0.55, 0.15, 1.00), -- orange
        FLinearColor(1.00, 0.95, 0.40, 1.00), -- light gold
    }
    local function applyColor(widget, col)
        if not (widget and IsValid(widget)) then return end
        pcall(function()
            if FSlateColor then
                widget:SetColorAndOpacity(FSlateColor(col))
            else
                widget:SetColorAndOpacity(col)
            end
        end)
    end
    local function TryCreateWatermark()
        local canvas = GetCanvas()
        if not canvas then return false end
        -- أعلى من قبل (فوق شوية عشان تظهر فوق الهود)
        local y1, y2 = 560, 582
        if not (wmLine1 and IsValid(wmLine1)) then
            wmLine1 = Text(canvas, "Telegram Channel  : @MYSTERYGHOSTT", 16, y1, 14, palette[1], 12050, 0, 0)
        end
        if not (wmLine2 and IsValid(wmLine2)) then
            wmLine2 = Text(canvas, "Version :  4.0.0", 16, y2, 13, palette[2], 12051, 0, 0)
        end
        pcall(function()
            if wmLine1 and IsValid(wmLine1) then
                wmLine1:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
            end
            if wmLine2 and IsValid(wmLine2) then
                wmLine2:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
            end
        end)
        return IsValid(wmLine1)
    end
    TryCreateWatermark()
    local okTicker, ticker = pcall(require, "common.time_ticker")
    if okTicker and ticker and ticker.AddTimerLoop then
        -- إنشاء/إظهار مستمر
        ticker.AddTimerLoop(1.5, function()
            pcall(TryCreateWatermark)
        end, -1, 1.5)
        -- تبديل ألوان احترافي
        ticker.AddTimerLoop(0.35, function()
            pcall(function()
                colorIdx = colorIdx + 1
                if colorIdx > #palette then colorIdx = 1 end
                local c1 = palette[colorIdx]
                local c2 = palette[(colorIdx % #palette) + 1]
                applyColor(wmLine1, c1)
                applyColor(wmLine2, c2)
            end)
        end, -1, 0.35)
    end
end)

local class = require("class")
local CCharacterBase = require("GameLua.GameCore.Framework.CharacterBase")
local CBRPlayerCharacterBase = class(CCharacterBase, nil, BRPlayerCharacterBase)
return require("combine_class").DeclareFeature(CBRPlayerCharacterBase, {
  {
    SkyTransition = "GameLua.Mod.BaseMod.Gameplay.Feature.SkyControl.PlayerCharacterSkyTransitionFeature"
  },
  {
    CarryDeadBoxFeature = "GameLua.Mod.Library.GamePlay.Feature.CarryDeadBoxFeature"
  },
  {
    SpecialSuitFeature = "GameLua.Mod.Library.GamePlay.Feature.SpecialSuitFeature"
  },
  {
    TeleportPawnFeature = "GameLua.Mod.Library.GamePlay.Feature.TeleportPawnFeature"
  },
  {
    LifterControl = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.CharacterLifterControlFeature"
  },
  {
    FinalKillEffect = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.PlayerCharacterFinalKillEffectFeature"
  },
  {
    CampFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.Camp.PlayerCharacterCampFeature"
  },
  {
    BuildSkateFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.PlayerCharacterBuildVehicleFeature"
  },
  {
    CommonBornlandTransformFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.HeroPropFeature.CommonBornlandTransformFeature"
  },
  {
    ParachuteFormation = "GameLua.Mod.BaseMod.GamePlay.Feature.ParachuteFormationFeature"
  },
  {
    SpiderSenseFootprintFeature = "GameLua.Mod.Library.GamePlay.Feature.SpiderSenseFootprintFeature"
  },
  {
    GeneralShowSpotFeature = "GameLua.Mod.BRMod.Gameplay.Feature.PlayerCharacterGeneralShowSpotFeature"
  }
}, "BRPlayerCharacterBase")