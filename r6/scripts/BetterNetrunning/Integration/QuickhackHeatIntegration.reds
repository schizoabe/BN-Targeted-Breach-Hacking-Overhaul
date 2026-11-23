
module BetterNetrunning.Integration

import BetterNetrunning.Core.*
import BetterNetrunning.Logging.*
import BetterNetrunning.Marking.*
import BetterNetrunning.Degradation.*
import WeaponConditioning.*

@wrapMethod(ScriptableDeviceAction)
public func CompleteAction(gameInstance: GameInstance) -> Void {
  wrappedMethod(gameInstance);

  if !this.IsQuickHack() { return; }

  let player: ref<PlayerPuppet> = GetPlayer(gameInstance);
  if !IsDefined(player) { return; }
  let executor: ref<GameObject> = this.GetExecutor();
  if !IsDefined(executor) { return; }
  if !Equals(executor.GetEntityID(), player.GetEntityID()) { return; }

  let ms: ref<MarkingStateSystem> = GameInstance.GetScriptableSystemsContainer(gameInstance)
    .Get(BNConstants.CLASS_MARKING_STATE_SYSTEM()) as MarkingStateSystem;
  if !IsDefined(ms) { return; }

  if ms.IsApBreachFinalizing() { return; }

  if ms.GetHidePresenceTimer() > 0.0 {
    BNDebug("QuickhackHeat", "Quickhack heat suppressed — Hide Presence active");
    return;
  }

  let heat: Float = 0.05;

  if ms.GetSignalNoiseTimer() > 0.0 {
    heat *= 0.5;
    BNDebug("QuickhackHeat", "Signal Noise active — quickhack heat halved");
  }

  let family: CName = BNQuickhackDegradationUtils.GetFamily(this.GetObjectActionID());
  let installedItemID: ItemID = BNQuickhackDegradationUtils.FindInstalledItemForFamily(gameInstance, player, family);
  if ItemID.IsValid(installedItemID) {
    let rank: Int32 = BNQuickhackDegradationUtils.GetRankForItem(ItemID.GetTDBID(installedItemID));
    if rank >= 0 {

      let heatStatsSystem: ref<StatsSystem> = GameInstance.GetStatsSystem(gameInstance);
      let condition: Float = GetCondition(heatStatsSystem, Cast<StatsObjectID>(installedItemID));
      let wear: Float = 1.0 - (condition / 100.0);
      let conditionMultiplier: Float = 1.0 + wear * 2.0;
      heat *= conditionMultiplier;
      BNDebug("QuickhackHeat", "Condition " + ToString(condition) + "% -> heat x" + ToString(conditionMultiplier));
    };
  };

  ms.AddSessionHeat(heat);
  BNInfo("QuickhackHeat", "Quickhack used — heat +" + ToString(heat));
}
