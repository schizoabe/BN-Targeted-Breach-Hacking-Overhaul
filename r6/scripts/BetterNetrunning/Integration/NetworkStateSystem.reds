
module BetterNetrunning.Network

import BetterNetrunningConfig.*
import BetterNetrunning.Core.*
import BetterNetrunning.Logging.*
import BetterNetrunning.Marking.*
import BetterNetrunning.Perks.*
import BetterNetrunning.Systems.*

import GhostNET.*

@if(ModuleExists("DarkFuture.Needs"))
import DarkFuture.Needs.{DFNerveSystem, DFChangeNeedValueProps}

public abstract class HeatThresholds {
  public static func Low() -> Float  { return 0.3; }
  public static func High() -> Float { return 0.7; }
  public static func Max() -> Float  { return 1.0; }
}

public struct NetworkState {
  public let hitsRequired: Int32;
  public let hitsApplied:  Int32;
  public let globalBonus:  Int32;
  public let isDefeated:   Bool;
}

public abstract class NetworkStateUtils {

  public static func EnsureDeviceICERolled(sharedPS: ref<SharedGameplayPS>, gi: GameInstance) -> Void {
    if !IsDefined(sharedPS) || sharedPS.m_bnIceHitsRequired > 0 { return; }
    sharedPS.m_bnIceHitsRequired = NetworkStateUtils.GetHeatScaledICEHits(gi);
  }

  public static func EnsureNPCICERolled(npcPS: ref<ScriptedPuppetPS>, gi: GameInstance) -> Void {
    if !IsDefined(npcPS) || npcPS.m_bnNPCIceHitsRequired > 0 { return; }
    let puppet: wref<ScriptedPuppet> = npcPS.GetOwnerEntityWeak() as ScriptedPuppet;
    if IsDefined(puppet) && NPCRarityToRank(puppet.GetNPCRarity()) >= 4 {
      npcPS.m_bnNPCIceHitsRequired = 6;
    } else {
      npcPS.m_bnNPCIceHitsRequired = NetworkStateUtils.GetHeatScaledICEHits(gi);
    }
  }

  public static func GetNetworkState(
    devicePS:     ref<ScriptableDeviceComponentPS>,
    gameInstance: GameInstance
  ) -> NetworkState {
    let state: NetworkState;
    if !IsDefined(devicePS) { return state; }
    let sharedPS: ref<SharedGameplayPS> = devicePS;
    if !IsDefined(sharedPS) { return state; }
    state.hitsRequired = sharedPS.m_bnIceHitsRequired;
    state.hitsApplied  = sharedPS.m_bnIceHitsApplied;
    state.isDefeated   = sharedPS.m_bnIceDefeated;
    let ms: ref<MarkingStateSystem> = NetworkStateUtils.GetMarkingSystem(gameInstance);
    state.globalBonus  = IsDefined(ms) ? ms.GetHeatICEBonus() : 0;
    return state;
  }

  public static func ResolveWriteTarget(
    devicePS: ref<ScriptableDeviceComponentPS>,
    gi:       GameInstance
  ) -> ref<ScriptableDeviceComponentPS> {
    let minigameBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(gi)
      .Get(GetAllBlackboardDefs().HackingMinigame);
    let breachEntity: wref<Entity> = FromVariant<wref<Entity>>(
      minigameBB.GetVariant(GetAllBlackboardDefs().HackingMinigame.Entity));
    let breachDevice: ref<Device> = breachEntity as Device;
    if IsDefined(breachDevice) {
      let breachPS: ref<ScriptableDeviceComponentPS> = breachDevice.GetDevicePS();
      if IsDefined(breachPS) {
        return breachPS;
      }
    }
    return devicePS;
  }

  public static func OnEntityMarked(
    devicePS: ref<ScriptableDeviceComponentPS>,
    gameInstance: GameInstance
  ) -> Void {

  }

  public static func OnBreachEntered(
    sharedPS: ref<SharedGameplayPS>,
    gameInstance: GameInstance
  ) -> Void {
    NetworkStateUtils.EnsureDeviceICERolled(sharedPS, gameInstance);

    if IsDefined(sharedPS) {
      let ms: ref<MarkingStateSystem> = NetworkStateUtils.GetMarkingSystem(gameInstance);
      if IsDefined(ms) {
        ms.RecordBreachICEState(sharedPS.m_bnIceHitsRequired, sharedPS.m_bnIceHitsApplied);
        let owner: wref<GameObject> = sharedPS.GetOwnerEntityWeak() as GameObject;
        let deviceName: String = s"";
        if IsDefined(owner) {
          let key: String = owner.GetDisplayName();
          deviceName = NotEquals(key, s"") ? GetLocalizedText(key) : s"";
        }
        ms.RecordBreachDeviceName(deviceName);
      }
    }
  }

  @if(ModuleExists("DarkFuture.Needs"))
  public static func OnBreachFailed(
    devicePS: ref<ScriptableDeviceComponentPS>,
    gameInstance: GameInstance
  ) -> Void {
    let ms: ref<MarkingStateSystem> = NetworkStateUtils.GetMarkingSystem(gameInstance);
    if IsDefined(ms) {
      ms.AddSessionHeat(0.50);
      BNInfo("NetworkState", "Breach failed — session heat +0.50");
    }
    let dfSys = DFNerveSystem.Get();
    if IsDefined(dfSys) { dfSys.ChangeNeedValue(-5.0); };
  }

  @if(!ModuleExists("DarkFuture.Needs"))
  public static func OnBreachFailed(
    devicePS: ref<ScriptableDeviceComponentPS>,
    gameInstance: GameInstance
  ) -> Void {
    let ms: ref<MarkingStateSystem> = NetworkStateUtils.GetMarkingSystem(gameInstance);
    if IsDefined(ms) {
      ms.AddSessionHeat(0.50);
      BNInfo("NetworkState", "Breach failed — session heat +0.50");
    }
  }

  public static func ApplyIcepickEffect(
    devicePS:     ref<ScriptableDeviceComponentPS>,
    gameInstance: GameInstance,
    hits:         Int32
  ) -> Void {
    let sharedPS: ref<SharedGameplayPS> = devicePS;
    if !IsDefined(sharedPS) { return; }

    let ms: ref<MarkingStateSystem> = NetworkStateUtils.GetMarkingSystem(gameInstance);
    let globalBonus: Int32 = IsDefined(ms) ? ms.GetHeatICEBonus() : 0;

    if hits > 0 {

      NetworkStateUtils.EnsureDeviceICERolled(sharedPS, gameInstance);
      let effective: Int32 = sharedPS.m_bnIceHitsRequired + globalBonus;
      sharedPS.m_bnIceHitsApplied += hits;
      if sharedPS.m_bnIceHitsApplied > effective {
        sharedPS.m_bnIceHitsApplied = effective;
      }
      if sharedPS.m_bnIceHitsApplied >= effective {
        sharedPS.m_bnIceDefeated = true;
      }
      BNInfo("NetworkState",
        "ICE hits: " + ToString(sharedPS.m_bnIceHitsApplied)
        + "/" + ToString(effective)
        + " (base=" + ToString(sharedPS.m_bnIceHitsRequired)
        + " +bonus=" + ToString(globalBonus) + ")"
        + (sharedPS.m_bnIceDefeated ? " [DEFEATED]" : ""));
    }

    if IsDefined(ms) {
      let effective: Int32 = sharedPS.m_bnIceHitsRequired + globalBonus;
      ms.RecordBreachICEState(effective, sharedPS.m_bnIceHitsApplied);
    }
  }

  public static func ApplyIcepickEffectNPC(
    npcPS:        ref<ScriptedPuppetPS>,
    gameInstance: GameInstance,
    hits:         Int32
  ) -> Void {
    if !IsDefined(npcPS) { return; }

    let ms: ref<MarkingStateSystem> = NetworkStateUtils.GetMarkingSystem(gameInstance);
    let globalBonus: Int32 = IsDefined(ms) ? ms.GetHeatICEBonus() : 0;

    if hits > 0 {
      NetworkStateUtils.EnsureNPCICERolled(npcPS, gameInstance);
      let effective: Int32 = npcPS.m_bnNPCIceHitsRequired + globalBonus;
      npcPS.m_bnNPCIceHitsApplied += hits;
      if npcPS.m_bnNPCIceHitsApplied > effective {
        npcPS.m_bnNPCIceHitsApplied = effective;
      }
      if npcPS.m_bnNPCIceHitsApplied >= effective {
        npcPS.m_bnNPCIceDefeated = true;
      }
      BNInfo("NetworkState",
        "NPC ICE hits: " + ToString(npcPS.m_bnNPCIceHitsApplied)
        + "/" + ToString(effective)
        + " (base=" + ToString(npcPS.m_bnNPCIceHitsRequired)
        + " +bonus=" + ToString(globalBonus) + ")"
        + (npcPS.m_bnNPCIceDefeated ? " [DEFEATED]" : ""));
    }
  }

  public static func RollDataMineType() -> Int32 {
    let roll: Int32 = RandRange(0, 100);
    return roll < 50 ? 0 : (roll < 62 ? 1 : (roll < 75 ? 2 : (roll < 87 ? 3 : 4)));
  }

  public static func ShowDataMineNotification(gameInstance: GameInstance, dataType: Int32, amount: Int32) -> Void {
    let typeKey: CName;
    if dataType == 0      { typeKey = n"Better-Netrunning-DataMine-Type-0"; }
    else { if dataType == 1 { typeKey = n"Better-Netrunning-DataMine-Type-1"; }
    else { if dataType == 2 { typeKey = n"Better-Netrunning-DataMine-Type-2"; }
    else { if dataType == 3 { typeKey = n"Better-Netrunning-DataMine-Type-3"; }
    else                     { typeKey = n"Better-Netrunning-DataMine-Type-4"; }; }; }; }

    let text: String;
    if amount <= 0 {
      text = GetLocalizedTextByKey(n"Better-Netrunning-DataMine-Notify-Empty");
    } else {
      text = GetLocalizedTextByKey(n"Better-Netrunning-DataMine-Notify-Gained")
        + ToString(amount) + " " + GetLocalizedTextByKey(typeKey)
        + GetLocalizedTextByKey(n"Better-Netrunning-DataMine-Notify-GhostNET");
    }

    let msg: SimpleScreenMessage;
    msg.isShown  = true;
    msg.duration = 4.0;
    msg.message  = text;
    let bb: ref<IBlackboard> = GameInstance.GetBlackboardSystem(gameInstance).Get(GetAllBlackboardDefs().UI_Notifications);
    if IsDefined(bb) {
      bb.SetVariant(GetAllBlackboardDefs().UI_Notifications.WarningMessage, ToVariant(msg), true);
    }
  }

  public static func ShowDaemonUploadCapNotification(gameInstance: GameInstance) -> Void {
    let msg: SimpleScreenMessage;
    msg.isShown  = true;
    msg.duration = 4.0;
    msg.message  = GetLocalizedTextByKey(n"Better-Netrunning-DaemonUploadCap-Notify")
      + ToString(BetterNetrunningSettings.BreachPenaltyDurationMinutes())
      + GetLocalizedTextByKey(n"Better-Netrunning-DaemonUploadCap-Notify-Suffix");
    let bb: ref<IBlackboard> = GameInstance.GetBlackboardSystem(gameInstance).Get(GetAllBlackboardDefs().UI_Notifications);
    if IsDefined(bb) {
      bb.SetVariant(GetAllBlackboardDefs().UI_Notifications.WarningMessage, ToVariant(msg), true);
    }
  }

  public static func TriggerDeviceLockAndICERebuild(sharedPS: ref<SharedGameplayPS>, gameInstance: GameInstance, reason: String) -> Void {
    if !IsDefined(sharedPS) { return; }

    sharedPS.m_betterNetrunningAPBreachFailedTimestamp = TimeUtils.GetCurrentTimestamp(gameInstance);
    sharedPS.m_betterNetrunningDaemonUploadCount = 0;
    sharedPS.m_betterNetrunningUnlockTimestampBasic   = 0.0;
    sharedPS.m_betterNetrunningUnlockTimestampCameras = 0.0;
    sharedPS.m_betterNetrunningUnlockTimestampTurrets = 0.0;
    sharedPS.m_betterNetrunningUnlockTimestampNPCs    = 0.0;
    sharedPS.m_bnIceDefeated     = false;
    sharedPS.m_bnIceHitsApplied  = 0;
    sharedPS.m_bnIceHitsRequired = 0;

    NetworkStateUtils.ShowDaemonUploadCapNotification(gameInstance);
    BNInfo("DaemonUploadCap", "Device locked (" + reason + ") — locked for "
      + ToString(BetterNetrunningSettings.BreachPenaltyDurationMinutes())
      + "m, ICE/subnet reset for reroll");
  }

  public static func GrantNetrunnerXP(gameInstance: GameInstance, targetID: EntityID) -> Void {
    RPGManager.GiveReward(gameInstance, t"RPGActionRewards.Hacking", Cast<StatsObjectID>(targetID));
  }

  public static func OnDaemonsCompleted(
    activePrograms: array<TweakDBID>,
    devicePS:       ref<ScriptableDeviceComponentPS>,
    gameInstance:   GameInstance
  ) -> Void {
    let writeTarget: ref<ScriptableDeviceComponentPS> =
      NetworkStateUtils.ResolveWriteTarget(devicePS, gameInstance);

    let ms: ref<MarkingStateSystem> = NetworkStateUtils.GetMarkingSystem(gameInstance);

    if IsDefined(devicePS) {
      let xpEntity: wref<GameObject> = devicePS.GetOwnerEntityWeak() as GameObject;
      if IsDefined(xpEntity) {
        NetworkStateUtils.GrantNetrunnerXP(gameInstance, xpEntity.GetEntityID());
      }
    }

    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gameInstance);
    let iceAnalystBonus: Int32 = IsDefined(perkSys) ? perkSys.GetPerkLevel(BNPerk.ICEAnalyst) : 0;

    let hideWasActive: Bool = IsDefined(ms) && ms.GetHidePresenceTimer() > 0.0;

    let uploadHits: Int32 = 0;

    let i: Int32 = 0;
    while i < ArraySize(activePrograms) {
      let pid: TweakDBID = activePrograms[i];

      if BNConstants.IsDaemonUploadCapTracked(pid) {
        uploadHits += 1;
      }

      if Equals(pid, BNConstants.PROGRAM_BN_ICEPICK_V1()) {
        let v1Hits: Int32 = 2 + iceAnalystBonus + RandRange(0, 4);
        NetworkStateUtils.ApplyIcepickEffect(writeTarget, gameInstance, v1Hits);
        if IsDefined(ms) { ms.AddSessionHeat(0.2); }
        BNInfo("NetworkState", "IcepickV1 (Fracture) — " + ToString(v1Hits) + " ICE hits, session heat +0.20");

      } else if Equals(pid, BNConstants.PROGRAM_BN_ICEPICK_V2()) {
        NetworkStateUtils.ApplyIcepickEffect(writeTarget, gameInstance, 0);
        if IsDefined(ms) { ms.AddSessionHeat(-0.5); }
        BNInfo("NetworkState", "IcepickV2 (Purge) — session heat -0.50");

      } else if Equals(pid, BNConstants.PROGRAM_BN_ICEPICK_V3()) {
        let v3Hits: Int32 = 5 + iceAnalystBonus + RandRange(0, 4);
        NetworkStateUtils.ApplyIcepickEffect(writeTarget, gameInstance, v3Hits);
        BNInfo("NetworkState", "IcepickV3 (Sunder) — " + ToString(v3Hits) + " ICE hits, no heat change");

      } else if Equals(pid, t"MinigameAction.NetworkLowerICEMedium") {

        let legacyHits: Int32 = 2 + RandRange(0, 4);
        NetworkStateUtils.ApplyIcepickEffect(writeTarget, gameInstance, legacyHits);
        if IsDefined(ms) { ms.AddSessionHeat(0.2); }
        BNInfo("NetworkState", "Vanilla Icepick — legacy, treated as V1: " + ToString(legacyHits) + " ICE hits");

      } else if Equals(pid, BNConstants.PROGRAM_UNLOCK_QUICKHACKS())
             || Equals(pid, BNConstants.PROGRAM_UNLOCK_NPC_QUICKHACKS())
             || Equals(pid, BNConstants.PROGRAM_UNLOCK_CAMERA_QUICKHACKS())
             || Equals(pid, BNConstants.PROGRAM_UNLOCK_TURRET_QUICKHACKS()) {
        if IsDefined(ms) { ms.AddSessionHeat(0.05); }

      } else if Equals(pid, BNConstants.PROGRAM_HIDE_PRESENCE()) {

        let ghostRunRank: Int32 = IsDefined(perkSys) ? perkSys.GetPerkLevel(BNPerk.GhostRun) : 0;
        let ghostRunBonus: Float = ghostRunRank >= 2 ? 60.0 : (ghostRunRank >= 1 ? 30.0 : 0.0);
        if IsDefined(ms) {
          ms.AddSessionHeat(-1.0);
          ms.SetHidePresenceTimer(60.0 + ghostRunBonus);
        }
        BNInfo("NetworkState", "Hide Presence — heat zeroed, suppressed for " + ToString(Cast<Int32>(60.0 + ghostRunBonus)) + "s");

      } else if Equals(pid, BNConstants.PROGRAM_DISARM_ICE()) {

        let iceBreakerRank: Int32 = IsDefined(perkSys) ? perkSys.GetPerkLevel(BNPerk.IceBreaker) : 0;
        let iceBreakerBonus: Float = iceBreakerRank >= 2 ? 60.0 : (iceBreakerRank >= 1 ? 30.0 : 0.0);
        if IsDefined(ms) {
          ms.SetDisarmICETimer(60.0 + iceBreakerBonus);

          let apEntity: wref<GameObject> = devicePS.GetOwnerEntityWeak() as GameObject;
          if IsDefined(apEntity) { ms.SetNullOrigin(apEntity.GetWorldPosition()); }
        }
        BNInfo("NetworkState", "Disarm ICE — subnet gate bypassed for " + ToString(Cast<Int32>(60.0 + iceBreakerBonus)) + "s, radius-unlocked within " + ToString(Cast<Int32>(BNConstants.NULL_RADIUS())) + "m of the access point");

      } else if Equals(pid, BNConstants.PROGRAM_SIGNAL_NOISE()) {
        if IsDefined(ms) { ms.SetSignalNoiseTimer(60.0); }
        BNInfo("NetworkState", "Signal Noise — per-mark heat tick halved for 60s");

      } else if Equals(pid, BNConstants.PROGRAM_BN_OFFLOAD_PROTOCOL()) {
        let player: ref<PlayerPuppet> = GetPlayer(gameInstance);
        if IsDefined(player) {
          let offloadRank: Int32 = IsDefined(perkSys) ? perkSys.GetPerkLevel(BNPerk.OffloadProtocol) : 1;
          let offloadGain: Float = offloadRank >= 3 ? 6.0 : (offloadRank >= 2 ? 4.0 : 2.0);
          let statPoolSys: ref<StatPoolsSystem> = GameInstance.GetStatPoolsSystem(gameInstance);
          let playerID: StatsObjectID = Cast<StatsObjectID>(player.GetEntityID());

          let currentRAM: Float = statPoolSys.GetStatPoolValue(playerID, gamedataStatPoolType.Memory, false);
          statPoolSys.RequestSettingStatPoolValue(playerID, gamedataStatPoolType.Memory, currentRAM + offloadGain, player, false);
          BNInfo("NetworkState", "Offload Protocol r" + ToString(offloadRank) + " — RAM +" + ToString(Cast<Int32>(offloadGain)) + " (was " + ToString(currentRAM) + ")");
        }

      } else if Equals(pid, BNConstants.PROGRAM_BN_DATAMINE()) {

        let ghostNET: ref<GhostNETSystem> = GhostNETSystem.GetInstance(gameInstance);
        if IsDefined(ghostNET) {
          let dataType: Int32 = NetworkStateUtils.RollDataMineType();
          let amount: Int32 = RandRange(0, 4);
          ghostNET.GrantDataMine(dataType, amount);
          BNInfo("NetworkState", "DataMine — granted " + ToString(amount) + " type=" + ToString(dataType));

          NetworkStateUtils.ShowDataMineNotification(gameInstance, dataType, amount);
        }
      }

      i += 1;
    }

    if uploadHits > 0 {
      let cap: Int32 = BetterNetrunningSettings.DaemonUploadCap();
      let sharedPS: ref<SharedGameplayPS> = devicePS;
      let apEntityForLog: wref<GameObject> = IsDefined(devicePS) ? (devicePS.GetOwnerEntityWeak() as GameObject) : null;
      let apNameForLog: String = IsDefined(apEntityForLog) ? GetLocalizedText(apEntityForLog.GetDisplayName()) : "<unresolved>";
      if cap > 0 && IsDefined(sharedPS) {
        sharedPS.m_betterNetrunningDaemonUploadCount += uploadHits;
        BNInfo("DaemonUploadCap", "entity=" + apNameForLog + " uploadHits=" + ToString(uploadHits)
          + " newCount=" + ToString(sharedPS.m_betterNetrunningDaemonUploadCount) + "/" + ToString(cap));
        if sharedPS.m_betterNetrunningDaemonUploadCount >= cap {
          NetworkStateUtils.TriggerDeviceLockAndICERebuild(sharedPS, gameInstance, "cap reached, entity=" + apNameForLog);
        }
      }
    }

    if hideWasActive
        && IsDefined(perkSys) && perkSys.GetPerkLevel(BNPerk.ZeroSignature) > 0
        && IsDefined(ms) {
      ms.AddSessionHeat(-1.0);
      BNInfo("NetworkState", "Zero Signature — Hide Presence was active, heat reset to 0");
    }

    let minigameBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(gameInstance)
      .Get(GetAllBlackboardDefs().HackingMinigame);
    let breachEntity: wref<Entity> = FromVariant<wref<Entity>>(
      minigameBB.GetVariant(GetAllBlackboardDefs().HackingMinigame.Entity));
    let breachPuppet: ref<ScriptedPuppet> = breachEntity as ScriptedPuppet;
    if IsDefined(breachPuppet) && breachPuppet.IsIncapacitated() {
      let player: ref<PlayerPuppet> = GetPlayer(gameInstance);

      if IsDefined(player) {
        NetworkStateUtils.GrantNetrunnerXP(gameInstance, breachPuppet.GetEntityID());
      }
      let ntLevel: Int32 = IsDefined(perkSys) ? perkSys.GetPerkLevel(BNPerk.NeuralTap) : -1;
      let npcPS: ref<ScriptedPuppetPS> = breachPuppet.GetPuppetPS();
      let useCount: Int32 = IsDefined(npcPS) ? npcPS.m_betterNetrunningUnconsciousBreachUseCount : 0;
      BNInfo("NetworkState", s"Neural Tap debug — perkSys defined: \(IsDefined(perkSys)), NeuralTap level: \(ntLevel), use \(useCount)/3");
      if ntLevel < 2 || useCount >= 3 {
        if IsDefined(player) {
          StatusEffectHelper.ApplyStatusEffect(breachPuppet,
            t"BaseStatusEffect.BrainMeltQuestForceKill", player.GetEntityID());
        }
        BNInfo("NetworkState", ntLevel < 2
          ? "Neural Tap r1 — Synapse Burnout applied to unconscious NPC"
          : "Neural Tap r2 — 3rd use, portable device exhausted, Synapse Burnout applied");
      } else {
        BNInfo("NetworkState", "Neural Tap r2 — unconscious NPC spared after breach (use " + ToString(useCount) + "/3)");
      }
    }

    let anyTimerActive: Bool = IsDefined(ms)
        && (ms.GetHidePresenceTimer() > 0.0
            || ms.GetDisarmICETimer() > 0.0
            || ms.GetSignalNoiseTimer() > 0.0);
    if anyTimerActive { ms.ShowHUDPanel(); }
  }

  public static func IsSubnetAccessible(state: NetworkState) -> Bool {
    if state.hitsRequired == 0 { return true; }
    if state.isDefeated { return true; }
    return state.hitsApplied >= (state.hitsRequired + state.globalBonus);
  }

  public static func GetPropagationFailureChance(
    markingSystem: ref<MarkingStateSystem>,
    gameInstance:  GameInstance
  ) -> Float {
    if !IsDefined(markingSystem) { return 0.0; }

    if markingSystem.GetDisarmICETimer() > 0.0 || markingSystem.GetHidePresenceTimer() > 0.0 {
      return 0.0;
    }

    let heat: Float = markingSystem.GetSessionHeat();
    let heatBase: Float;
    if heat <= 0.0 {
      heatBase = 0.0;
    } else if heat < HeatThresholds.Low() {
      heatBase = 0.05;
    } else if heat < HeatThresholds.High() {
      heatBase = 0.20;
    } else {
      heatBase = 0.50;
    }

    let markPenalty: Float = 0.0;
    let markedCount: Int32 = markingSystem.GetTotalCount();
    if markedCount > 0 {
      let player: ref<PlayerPuppet> = GetPlayer(gameInstance);
      if IsDefined(player) {
        let statsSystem: ref<StatsSystem> = GameInstance.GetStatsSystem(gameInstance);
        if IsDefined(statsSystem) {
          let maxRAM: Float = statsSystem.GetStatValue(
            Cast<StatsObjectID>(player.GetEntityID()),
            gamedataStatType.Memory
          );
          if maxRAM > 0.0 {
            markPenalty = Cast<Float>(markedCount) / maxRAM * 0.25;
          }
        }
      }
    }

    let total: Float = heatBase + markPenalty;
    if total > 1.0 { total = 1.0; }

    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gameInstance);
    if IsDefined(perkSys) {
      let ssRank: Int32 = perkSys.GetPerkLevel(BNPerk.SubnetSpecialist);
      if ssRank > 0 {
        total *= (1.0 - Cast<Float>(ssRank) * 0.05);
        if total < 0.0 { total = 0.0; }
      }
    }

    return total;
  }

  public static func FormatVulnerabilityMessage(state: NetworkState, sessionHeat: Float) -> String {
    if state.hitsRequired <= 0 {
      return "ICE UNASSESSED — BREACH TO SCAN SUBNET";
    }
    if state.hitsApplied >= state.hitsRequired {
      return "ICE FULLY COMPROMISED — SUBNET ACCESS GUARANTEED";
    }
    let pct: Int32 = state.hitsApplied * 100 / state.hitsRequired;
    if pct == 0 { return "ICE INTACT — NO BREACH DETECTED"; }
    if pct < 40 { return "WEAK ICE — " + ToString(pct) + "% DEGRADED"; }
    if pct < 70 { return "INTEGRITY FAILING — " + ToString(pct) + "% DEGRADED"; }
    return "CRITICAL — ICE NEAR COLLAPSE";
  }

  private static func GetIceBonusHits(sessionHeat: Float) -> Int32 {
    if sessionHeat >= 0.7 { return 5; }
    if sessionHeat >= 0.6 { return 4; }
    if sessionHeat >= 0.5 { return 3; }
    if sessionHeat >= 0.4 { return 2; }
    if sessionHeat >= 0.3 { return 1; }
    return 0;
  }

  public static func GetHeatScaledICEHits(gi: GameInstance) -> Int32 {
    return RandRange(2, 7);
  }

  private static func GetMarkingSystem(gi: GameInstance) -> ref<MarkingStateSystem> {
    return GameInstance.GetScriptableSystemsContainer(gi)
      .Get(BNConstants.CLASS_MARKING_STATE_SYSTEM()) as MarkingStateSystem;
  }
}
