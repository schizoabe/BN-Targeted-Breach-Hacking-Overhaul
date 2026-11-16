
module BetterNetrunning.NPCs
import BetterNetrunning.Logging.*

import BetterNetrunningConfig.*
import BetterNetrunning.Core.*
import BetterNetrunning.Utils.*
import BetterNetrunning.Breach.*
import BetterNetrunning.Network.*
import BetterNetrunning.Marking.*
import BetterNetrunning.Integration.*

@wrapMethod(ScriptedPuppetPS)
public func OnSetExposeQuickHacks(evt: ref<SetExposeQuickHacks>) -> EntityNotificationType {

  if !this.IsConnectedToAccessPoint() {
    BNInfo("NPCQuickhacks", "OnSetExposeQuickHacks: standalone NPC — allowing vanilla");
    return wrappedMethod(evt);
  }

  let deviceLink: ref<SharedGameplayPS> = this.GetDeviceLink();
  if !IsDefined(deviceLink) {
    BNInfo("NPCQuickhacks", "OnSetExposeQuickHacks: no device link — allowing vanilla");
    return wrappedMethod(evt);
  }

  let npcUnlockTime: Float = deviceLink.m_betterNetrunningUnlockTimestampNPCs;
  if npcUnlockTime > 0.0 {
    BNInfo("NPCQuickhacks", "OnSetExposeQuickHacks: timestamp set (" + ToString(npcUnlockTime) + ") — allowing vanilla");
    return wrappedMethod(evt);
  }

  BNInfo("NPCQuickhacks", "OnSetExposeQuickHacks: BLOCKED (timestamp=0, connectedToAP=true)");
  return EntityNotificationType.DoNotNotifyEntity;
}

@wrapMethod(ScriptedPuppetPS)
public final const func GetAllChoices(const actions: script_ref<array<wref<ObjectAction_Record>>>, const context: script_ref<GetActionsContext>, puppetActions: script_ref<array<ref<PuppetAction>>>) -> Void {

  let permissions: NPCHackPermissions = this.CalculateNPCHackPermissions();

  wrappedMethod(actions, context, puppetActions);

  let ownerPuppet: wref<ScriptedPuppet> = this.GetOwnerEntity() as ScriptedPuppet;
  if IsDefined(ownerPuppet) && ownerPuppet.IsDead() {
    ArrayClear(Deref(puppetActions));
    return;
  }

  let ownerEntity: wref<GameObject> = this.GetOwnerEntity();
  let localPlayer: ref<PlayerPuppet> = GetPlayer(this.GetGameInstance());
  let attiudeTowardsPlayer: EAIAttitude = IsDefined(ownerEntity) && IsDefined(localPlayer)
    ? ownerEntity.GetAttitudeTowards(localPlayer)
    : EAIAttitude.AIA_Neutral;
  this.ApplyBetterNetrunningQuickhackFilter(puppetActions, permissions, attiudeTowardsPlayer);

  DebugUtils.LogNPCQuickhackState(this, puppetActions, "NPCQuickhacks");
}

@addMethod(ScriptedPuppetPS)
private final func ApplyBetterNetrunningQuickhackFilter(
  puppetActions: script_ref<array<ref<PuppetAction>>>,
  permissions: NPCHackPermissions,
  attiudeTowardsPlayer: EAIAttitude
) -> Void {
  let i: Int32 = ArraySize(Deref(puppetActions)) - 1;

  while i >= 0 {
    let action: ref<PuppetAction> = Deref(puppetActions)[i];

    if IsDefined(action as AccessBreach) {
      ArrayErase(Deref(puppetActions), i);
    } else {

      if this.ShouldQuickhackBeInactive(action, permissions) {

        this.SetQuickhackInactiveReason(action, attiudeTowardsPlayer);
      } else {

        action.SetActive();
      }
    }

    i -= 1;
  }

}

@addMethod(ScriptedPuppetPS)
private final func CalculateNPCHackPermissions() -> NPCHackPermissions {

  if !this.m_bnTurnAuthFixApplied {
    this.m_bnTurnAuthFixApplied = true;
    this.m_quickHacksExposed    = false;
    this.m_sjkiNPCSubnetBreached = false;
    this.m_bnNPCIceDefeated     = false;
    this.m_bnNPCIceHitsApplied  = 0;
    let fixDeviceLink: ref<SharedGameplayPS> = this.GetDeviceLink();
    if IsDefined(fixDeviceLink) { fixDeviceLink.m_betterNetrunningUnlockTimestampNPCs = 0.0; }
    BNInfo("TurnAuthFix", "One-time NPC re-lock applied");
  }

  this.BN_CheckAndResetExpiredBreach();

  let permissions: NPCHackPermissions;
  let gameInstance: GameInstance = this.GetGameInstance();

  permissions.isBreached = this.m_quickHacksExposed;

  let isConnectedToNetwork: Bool = this.IsConnectedToAccessPoint();

  if !isConnectedToNetwork {
    permissions.isBreached = this.m_sjkiNPCSubnetBreached;
  } else if !permissions.isBreached {

    let deviceLink: ref<SharedGameplayPS> = this.GetDeviceLink();
    if IsDefined(deviceLink) {

      BreachStatusUtils.CheckAndResetExpiredICE(deviceLink);
    }
    if IsDefined(deviceLink) && deviceLink.m_betterNetrunningUnlockTimestampNPCs > 0.0 {
      let unlockDurationHours: Int32 = BetterNetrunningSettings.QuickhackUnlockDurationHours();
      if unlockDurationHours == 0 {
        permissions.isBreached = true;
      } else {
        let currentTime: Float = TimeUtils.GetCurrentTimestamp(gameInstance);
        let elapsed: Float = currentTime - deviceLink.m_betterNetrunningUnlockTimestampNPCs;
        let durationSeconds: Float = Cast<Float>(unlockDurationHours) * 3600.0;
        if elapsed <= durationSeconds {
          permissions.isBreached = true;
        }
      }
    }
  }

  if !permissions.isBreached && this.m_bnNPCIceDefeated {
    permissions.isBreached = true;
  }

  if !permissions.isBreached {
    let streetHackTarget: wref<ScriptedPuppet> = this.GetOwnerEntity() as ScriptedPuppet;
    if IsDefined(streetHackTarget) && StreetHackSystem.IsPositionHacked(gameInstance, streetHackTarget.GetWorldPosition()) {
      permissions.isBreached = true;
    }
  }

  let logOwner: wref<ScriptedPuppet> = this.GetOwnerEntity() as ScriptedPuppet;
  BNInfo("NPCPermissions",
    "CalculateNPCHackPermissions: npc=" + (IsDefined(logOwner) ? TDBID.ToStringDEBUG(logOwner.GetRecordID()) : "<unknown>")
    + " isConnectedToNetwork=" + ToString(isConnectedToNetwork)
    + " m_quickHacksExposed="  + ToString(this.m_quickHacksExposed)
    + " m_sjkiNPCSubnetBreached=" + ToString(this.m_sjkiNPCSubnetBreached)
    + " m_bnTurnAuthFixApplied="  + ToString(this.m_bnTurnAuthFixApplied)
    + " isCrowd=" + ToString(IsDefined(logOwner) && logOwner.IsCrowd())
    + " isVendor=" + ToString(IsDefined(logOwner) && logOwner.IsVendor())
    + " => isBreached=" + ToString(permissions.isBreached));

  return permissions;
}

@addMethod(ScriptedPuppetPS)
private final func ShouldQuickhackBeInactive(puppetAction: ref<PuppetAction>, permissions: NPCHackPermissions) -> Bool {
  if permissions.isBreached || this.IsWhiteListedForHacks() {
    return false;
  }
  return true;
}

@addMethod(ScriptedPuppetPS)
private final func SetQuickhackInactiveReason(puppetAction: ref<PuppetAction>, attiudeTowardsPlayer: EAIAttitude) -> Void {

  let isRemoteBreachLocked: Bool = BreachLockUtils.IsNPCLockedByRemoteBreachFailure(this);

  if isRemoteBreachLocked {
    puppetAction.SetInactiveWithReason(false, BNConstants.LOCKEY_NO_NETWORK_ACCESS());
  } else {
    puppetAction.SetInactiveWithReason(false, LocKeyToString(BNConstants.LOCKEY_QUICKHACKS_LOCKED()));
  }
}

@addMethod(ScriptedPuppetPS)
public final func BN_IsVulnerableToQuickhacks() -> Bool {
  let permissions: NPCHackPermissions = this.CalculateNPCHackPermissions();
  return permissions.isBreached || this.IsWhiteListedForHacks();
}

@addMethod(ScriptedPuppetPS)
public final func BN_ApplyICEDamageFromNPCHack(gameInstance: GameInstance, hits: Int32) -> Bool {
  if this.BN_IsVulnerableToQuickhacks() { return true; }

  NetworkStateUtils.ApplyIcepickEffectNPC(this, gameInstance, hits);
  if !this.m_bnNPCIceDefeated { return false; }

  let puppet: ref<ScriptedPuppet> = this.GetOwnerEntity() as ScriptedPuppet;
  if IsDefined(puppet) {
    let persistency: ref<GamePersistencySystem> = GameInstance.GetPersistencySystem(gameInstance);
    TargetedBreachUtils.UnlockNPC(puppet, TimeUtils.GetCurrentTimestamp(gameInstance), persistency, puppet.GetEntityID());
  }
  return true;
}

@addMethod(ScriptedPuppetPS)
protected final func IsWhiteListedForHacks() -> Bool {
  let puppet: wref<ScriptedPuppet> = this.GetOwnerEntity() as ScriptedPuppet;
  if !IsDefined(puppet) { return false; }
  let recordID: TweakDBID = puppet.GetRecordID();
  return recordID == t"Character.q000_tutorial_course_01_patroller"
      || recordID == t"Character.q000_tutorial_course_02_enemy_02"
      || recordID == t"Character.q000_tutorial_course_02_enemy_03"
      || recordID == t"Character.q000_tutorial_course_02_enemy_04"
      || recordID == t"Character.q000_tutorial_course_03_guard_01"
      || recordID == t"Character.q000_tutorial_course_03_guard_02"
      || recordID == t"Character.q000_tutorial_course_03_guard_03";
}
