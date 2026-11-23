module BetterNetrunning.NPCs

import BetterNetrunningConfig.*
import BetterNetrunning.Core.*
import BetterNetrunning.Utils.*
import BetterNetrunning.Logging.*
import BetterNetrunning.Perks.*

@replaceMethod(ScriptedPuppet)
protected func OnIncapacitated() -> Void {
  let incapacitatedEvent: ref<IncapacitatedEvent>;
  if this.IsIncapacitated() {
    return;
  }
  if !StatusEffectSystem.ObjectHasStatusEffectWithTag(this, n"CommsNoiseIgnore") {
    incapacitatedEvent = new IncapacitatedEvent();
    GameInstance.GetDelaySystem(this.GetGame()).DelayEvent(this, incapacitatedEvent, 0.50);
  }
  this.m_securitySupportListener = null;

  this.EnableLootInteractionWithDelay(this);
  this.EnableInteraction(n"Grapple", false);
  this.EnableInteraction(n"TakedownLayer", false);
  this.EnableInteraction(n"AerialTakedown", false);
  this.EnableInteraction(n"NewPerkFinisherLayer", false);
  StatusEffectHelper.RemoveAllStatusEffectsByType(this, gamedataStatusEffectType.Cloaked);
  if this.IsBoss() {
    this.EnableInteraction(n"BossTakedownLayer", false);
  } else if this.IsMassive() {
    this.EnableInteraction(n"MassiveTargetTakedownLayer", false);
  }
  this.RevokeAllTickets();
  this.GetSensesComponent().ToggleComponent(false);
  this.GetBumpComponent().Toggle(false);
  this.UpdateQuickHackableState(false);
  if this.IsPerformingCallReinforcements() {
    this.HidePhoneCallDuration(gamedataStatPoolType.CallReinforcementProgress);
  }
  this.GetPuppetPS().SetWasIncapacitated(true);
  this.ProcessQuickHackQueueOnDefeat();
  CachedBoolValue.SetDirty(this.m_isActiveCached);
}

@wrapMethod(ScriptedPuppetPS)
public final const func GetValidChoices(const actions: script_ref<array<wref<ObjectAction_Record>>>, const context: script_ref<GetActionsContext>, objectActionsCallbackController: wref<gameObjectActionsCallbackController>, checkPlayerQuickHackList: Bool, choices: script_ref<array<InteractionChoice>>) -> Void {
  let player: ref<PlayerPuppet> = GetPlayer(this.GetGameInstance());
  let neuralTapRank: Int32 = -1;
  if IsDefined(player) {
    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(player.GetGame());
    if IsDefined(perkSys) { neuralTapRank = perkSys.GetPerkLevel(BNPerk.NeuralTap); }
  }
  let canAttempt: Bool = !this.m_betterNetrunningWasDirectlyBreached
    || (neuralTapRank >= 2 && this.m_betterNetrunningUnconsciousBreachUseCount < 3);

  if BetterNetrunningSettings.AllowBreachingUnconsciousNPCs() && canAttempt {

    let ownerPuppet: wref<ScriptedPuppet> = this.GetOwnerEntity() as ScriptedPuppet;
    if IsDefined(ownerPuppet) && ScriptedPuppet.IsDefeated(ownerPuppet) {

      let neuralTapOwned: Bool = neuralTapRank < 0 || neuralTapRank > 0;
      if neuralTapOwned {
        let cfg: ref<BNConfig> = BNConfig.GetInstance(this.GetGameInstance());
        if IsDefined(cfg) {
          ArrayPush(Deref(actions), TweakDBInterface.GetObjectActionRecord(cfg.GetBreachUnconsciousNPCActionID()));
        }
      }
    }
  }
  wrappedMethod(actions, context, objectActionsCallbackController, checkPlayerQuickHackList, choices);
}

@addMethod(DeviceComponentPS)
public final func IsConnectedToPhysicalAccessPoint() -> Bool {
  let sharedGameplayPS: ref<SharedGameplayPS> = this as SharedGameplayPS;
  if !IsDefined(sharedGameplayPS) {
    return false;
  }
  let apControllers: array<ref<AccessPointControllerPS>> = sharedGameplayPS.GetAccessPoints();
  return ArraySize(apControllers) > 0;
}

