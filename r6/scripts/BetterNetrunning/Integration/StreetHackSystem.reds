
module BetterNetrunning.Integration

import BetterNetrunning.Core.*
import BetterNetrunning.Logging.*
import BetterNetrunning.Marking.*
import BetterNetrunning.Perks.*
import BetterNetrunningConfig.*

public class StreetHackSystem extends ScriptableSystem {

  persistent let m_activeZoneName:   CName;
  persistent let m_activeZoneScope:  Int32;
  persistent let m_activeZoneExpiry: Float;

  persistent let m_attemptZoneName:    CName;
  persistent let m_attemptZoneScope:   Int32;
  persistent let m_attemptIceRequired: Int32;
  persistent let m_attemptIceApplied:  Int32;

  public static func GetInstance(gameInstance: GameInstance) -> ref<StreetHackSystem> {
    return GameInstance.GetScriptableSystemsContainer(gameInstance).Get(n"BetterNetrunning.Integration.StreetHackSystem") as StreetHackSystem;
  }

  public static func IsPositionHacked(gameInstance: GameInstance, pos: Vector4) -> Bool {
    let ms: ref<MarkingStateSystem> = GameInstance.GetScriptableSystemsContainer(gameInstance)
        .Get(BNConstants.CLASS_MARKING_STATE_SYSTEM()) as MarkingStateSystem;
    if IsDefined(ms) && ms.IsPositionNullHacked(pos) {
      return true;
    }

    if StreetHackSystem.IsPositionOverclockHacked(gameInstance, pos) {
      return true;
    }

    let cfg: ref<BNConfig> = BNConfig.GetInstance(gameInstance);
    if IsDefined(cfg) && cfg.streetHackDebugEnabled {
      return StreetHackSystem.MatchesZone(gameInstance, pos, BNStreetScope.Street, "Bradbury Street");
    }

    let sys: ref<StreetHackSystem> = StreetHackSystem.GetInstance(gameInstance);
    if !IsDefined(sys) || !sys.IsActiveZoneValid(gameInstance) {
      return false;
    }

    let scope: BNStreetScope = IntEnum<BNStreetScope>(sys.m_activeZoneScope);
    return StreetHackSystem.MatchesZone(gameInstance, pos, scope, NameToString(sys.m_activeZoneName));
  }

  private func IsActiveZoneValid(gameInstance: GameInstance) -> Bool {
    if this.m_activeZoneExpiry <= 0.0 {
      return false;
    }
    return TimeUtils.GetCurrentTimestamp(gameInstance) < this.m_activeZoneExpiry;
  }

  private static func IsPositionOverclockHacked(gameInstance: GameInstance, pos: Vector4) -> Bool {
    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gameInstance);
    let rank: Int32 = IsDefined(perkSys) ? perkSys.GetPerkLevel(BNPerk.OverclockPulse) : 0;
    if rank <= 0 {
      return false;
    }
    let player: ref<PlayerPuppet> = GetPlayer(gameInstance);
    if !IsDefined(player) || !QuickHackableHelper.IsOverclockedStateActive(player) {
      return false;
    }
    return Vector4.Distance(player.GetWorldPosition(), pos) <= BNConstants.OVERCLOCK_PULSE_RADIUS(rank);
  }

  private static func MatchesZone(gameInstance: GameInstance, pos: Vector4, scope: BNStreetScope, zoneName: String) -> Bool {
    let location: BNStreetLocation = BN_GetLocationAtPosition(gameInstance, pos);
    let fieldValue: String = BN_GetLocationField(location, scope);

    if Equals(fieldValue, zoneName) {
      BNInfo("StreetHack", "Position resolved to hacked zone \"" + fieldValue + "\" — unlocking");
      return true;
    }

    let isFineScope: Bool = Equals(scope, BNStreetScope.Crossroad) || Equals(scope, BNStreetScope.Street);
    if isFineScope && BN_IsUnresolvedStreetName(fieldValue) {
      let cfg: ref<BNConfig> = BNConfig.GetInstance(gameInstance);
      let radius: Float = IsDefined(cfg) ? Cast<Float>(cfg.streetHackFallbackRadiusMeters) : 50.0;
      let nearby: array<String> = BN_GetNearbyStreetsFlatXY(gameInstance, pos, radius);
      if ArrayContains(nearby, zoneName) {
        BNInfo("StreetHack", "Position unresolved (\"" + fieldValue + "\") but \"" + zoneName + "\" is within " + ToString(radius) + "m — unlocking");
        return true;
      }
      BNInfo("StreetHack", "No match — position unresolved (\"" + fieldValue + "\"), \"" + zoneName
        + "\" not among " + ToString(ArraySize(nearby)) + " nearby street(s) within " + ToString(radius) + "m");
      return false;
    }

    BNInfo("StreetHack", "No match — position resolved to \"" + fieldValue + "\" at scope " + ToString(EnumInt(scope))
      + ", zone is \"" + zoneName + "\"");
    return false;
  }

  private func RollZoneIceRequired(scope: Int32, name: String) -> Int32 {
    let base: Int32;
    if scope == 1 {
      let v: Int32 = 12 + RandRange(-6, 7);
      base = v > 1 ? v : 1;
    } else { if scope == 2 {
      let v: Int32 = 20 + RandRange(-4, 5);
      base = v > 1 ? v : 1;
    } else {

      base = StreetHackSystem.GetDistrictBaseIce(name);
    }; };

    return base * 2;
  }

  private static func GetDistrictBaseIce(name: String) -> Int32 {
    if Equals(name, "City Center")   { return 35; }
    if Equals(name, "Watson")        { return 30; }
    if Equals(name, "Westbrook")     { return 28; }
    if Equals(name, "Heywood")       { return 25; }
    if Equals(name, "Pacifica")      { return 32; }
    if Equals(name, "Santo Domingo") { return 20; }
    if Equals(name, "Badlands")      { return 15; }
    return 25;
  }

  public func GetAttemptIceRequired(name: String, scope: Int32) -> Int32 {
    if !Equals(NameToString(this.m_attemptZoneName), name) || this.m_attemptZoneScope != scope {
      return 0;
    }
    return this.m_attemptIceRequired;
  }

  public func GetAttemptIceApplied(name: String, scope: Int32) -> Int32 {
    if !Equals(NameToString(this.m_attemptZoneName), name) || this.m_attemptZoneScope != scope {
      return 0;
    }
    return this.m_attemptIceApplied;
  }

  public func RollFreshAttemptIce(name: String, scope: Int32) -> Int32 {
    let required: Int32 = this.RollZoneIceRequired(scope, name);
    this.m_attemptZoneName    = StringToName(name);
    this.m_attemptZoneScope   = scope;
    this.m_attemptIceRequired = required;
    this.m_attemptIceApplied  = 0;
    return required;
  }

  public func SetAttemptIceApplied(name: String, scope: Int32, applied: Int32) -> Void {
    if !Equals(NameToString(this.m_attemptZoneName), name) || this.m_attemptZoneScope != scope {
      return;
    }
    this.m_attemptIceApplied = applied;
  }

  public func ResetAttemptIce() -> Void {
    this.m_attemptIceRequired = 0;
    this.m_attemptIceApplied  = 0;
  }

  public func CanTargetScope(gi: GameInstance, scope: Int32) -> Bool {
    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gi);
    let rank: Int32 = IsDefined(perkSys) ? perkSys.GetPerkLevel(BNPerk.StreetAccess) : 0;
    if scope == 1 { return rank >= 1; }
    if scope == 2 { return rank >= 2; }
    if scope == 3 { return rank >= 3; }
    return false;
  }

  public func GetZoneDurationHours(gi: GameInstance) -> Float {
    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gi);
    let rank: Int32 = IsDefined(perkSys) ? perkSys.GetPerkLevel(BNPerk.StreetDuration) : 0;
    if rank >= 3 { return 12.0; }
    if rank == 2 { return 6.0; }
    if rank == 1 { return 3.0; }
    return 1.0;
  }

  private func GetScopeActivationHeatCost(scope: Int32) -> Float {
    if scope == 1 { return 0.10; }
    if scope == 2 { return 0.20; }
    return 0.35;
  }

  public func ActivateZone(gi: GameInstance, name: String, scope: Int32) -> Void {
    this.m_activeZoneName  = StringToName(name);
    this.m_activeZoneScope = scope;
    let hours: Float = this.GetZoneDurationHours(gi);
    this.m_activeZoneExpiry = TimeUtils.GetCurrentTimestamp(gi) + hours * 3600.0;

    this.ResetAttemptIce();

    let ms: ref<MarkingStateSystem> = GameInstance.GetScriptableSystemsContainer(gi)
      .Get(BNConstants.CLASS_MARKING_STATE_SYSTEM()) as MarkingStateSystem;
    if IsDefined(ms) {
      ms.AddSessionHeat(this.GetScopeActivationHeatCost(scope));
    }

    BNInfo("StreetHack", "Zone activated: \"" + name + "\" (scope=" + ToString(scope) + "), expires in " + ToString(hours) + "h");
  }

  public func GetActiveZoneRemainingSeconds(gi: GameInstance) -> Float {
    if !this.IsActiveZoneValid(gi) {
      return 0.0;
    }
    return this.m_activeZoneExpiry - TimeUtils.GetCurrentTimestamp(gi);
  }

  public func GetActiveZoneName() -> String { return NameToString(this.m_activeZoneName); }
  public func GetActiveZoneScope() -> Int32 { return this.m_activeZoneScope; }
  public func HasActiveZone(gi: GameInstance) -> Bool { return this.IsActiveZoneValid(gi); }

  public func GetBreakBoard(gi: GameInstance, scope: Int32) -> TweakDBID {
    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gi);
    let hasPurge: Bool = IsDefined(perkSys) && perkSys.GetPerkLevel(BNPerk.Purge) > 0;
    let hasSunder: Bool = IsDefined(perkSys) && perkSys.GetPerkLevel(BNPerk.Sunder) > 0;
    let suffix: String = hasPurge && hasSunder ? "" : hasPurge ? "_FP" : hasSunder ? "_FS" : "_F";
    if scope == 1 { return TDBID.Create("CustomHackingSystemMinigame.BNIceLoop_Street_Street_Break" + suffix); }
    if scope == 2 { return TDBID.Create("CustomHackingSystemMinigame.BNIceLoop_Street_SubDistrict_Break" + suffix); }
    return TDBID.Create("CustomHackingSystemMinigame.BNIceLoop_Street_District_Break" + suffix);
  }

  public func GetFinishBoard(gi: GameInstance, scope: Int32) -> TweakDBID {
    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gi);
    let hasPurge: Bool = IsDefined(perkSys) && perkSys.GetPerkLevel(BNPerk.Purge) > 0;
    let suffix: String = hasPurge ? "" : "_NoPurge";
    if scope == 1 { return TDBID.Create("CustomHackingSystemMinigame.BNIceLoop_Street_Street_Finish" + suffix); }
    if scope == 2 { return TDBID.Create("CustomHackingSystemMinigame.BNIceLoop_Street_SubDistrict_Finish" + suffix); }
    return TDBID.Create("CustomHackingSystemMinigame.BNIceLoop_Street_District_Finish" + suffix);
  }

  public func LaunchStreetHackMinigameEx(
    gi: GameInstance,
    requester: wref<GameObject>,
    name: String,
    scope: Int32,
    callbacks: ref<BNIceLoopCallbacks>
  ) -> Bool {
    let director: ref<BNIceLoopDirector> = BNIceLoopDirector.GetInstance(gi);
    if !IsDefined(director) { return false; }
    if IsDefined(director.activeSession) && director.activeSession.IsActive() { return false; }
    if !this.CanTargetScope(gi, scope) { return false; }

    let hitsRequired: Int32 = this.GetAttemptIceRequired(name, scope);
    let hitsApplied: Int32;
    if hitsRequired > 0 {
      hitsApplied = this.GetAttemptIceApplied(name, scope);
    } else {
      hitsRequired = this.RollFreshAttemptIce(name, scope);
      hitsApplied  = 0;
    }

    let breakBoard: TweakDBID   = this.GetBreakBoard(gi, scope);
    let finishBoard: TweakDBID  = this.GetFinishBoard(gi, scope);
    let finishDaemon: TweakDBID = t"MinigameAction.BN_GainAccess";
    let networkName: String     = GetLocalizedTextByKey(n"Better-Netrunning-StreetHack-NetworkNamePrefix") + name;

    director.activeSession = new BNIceLoopSession();
    return director.activeSession.Start(gi, requester, hitsRequired, hitsApplied, breakBoard, finishBoard, finishDaemon, networkName, callbacks);
  }
}
