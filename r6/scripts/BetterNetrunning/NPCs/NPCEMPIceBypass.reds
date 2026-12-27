
module BetterNetrunning.NPCs

import BetterNetrunning.Network.*
import BetterNetrunning.Core.*
import BetterNetrunning.Marking.*

private static func TryAutoUnlockNPC(npc: ref<ScriptedPuppet>, npcPS: ref<ScriptedPuppetPS>, gi: GameInstance) -> Void {
  if !npcPS.m_bnNPCIceDefeated || npcPS.BN_IsRawQuickHacksExposed() { return; };

  let persistency: ref<GamePersistencySystem> = GameInstance.GetPersistencySystem(gi);
  TargetedBreachUtils.UnlockNPC(npc, TimeUtils.GetCurrentTimestamp(gi), persistency, npc.GetEntityID());
}

@wrapMethod(ScriptedPuppet)
protected cb func OnStatusEffectApplied(evt: ref<ApplyStatusEffectEvent>) -> Bool {
  let result: Bool = wrappedMethod(evt);

  let statusType: gamedataStatusEffectType = evt.staticData.StatusEffectType().Type();
  let isEmp: Bool = Equals(statusType, gamedataStatusEffectType.EMP)
    || Equals(statusType, gamedataStatusEffectType.Electrocuted)
    || evt.staticData.GameplayTagsContains(n"CyberwareMalfunction");
  if !isEmp { return result; };

  if RandRange(0, 100) >= BNConstants.EMP_ICE_BYPASS_CHANCE_PERCENT() { return result; };

  let npcPS: ref<ScriptedPuppetPS> = this.GetPuppetPS() as ScriptedPuppetPS;
  if !IsDefined(npcPS) { return result; };

  NetworkStateUtils.ApplyIcepickEffectNPC(npcPS, this.GetGame(), 999);
  TryAutoUnlockNPC(this, npcPS, this.GetGame());

  return result;
}
