
module BetterNetrunning.Perks

import BetterNetrunning.Core.*
import BetterNetrunning.Logging.*

public enum BNPerk {

  ColdTrace        = 0,
  NeuralTap        = 1,
  SubnetSpecialist = 2,
  ICEAnalyst       = 3,
  IntrusionSuite   = 4,
  GhostRun         = 5,
  TraceScrambler   = 6,
  ZeroSignature    = 7,

  DisarmICE        = 8,
  HidePresence     = 9,
  Purge            = 10,
  Sunder           = 11,
  TrackingProtocol = 12,
  IceBreaker       = 13,

  EntropyProtocol  = 14,
  CascadeProtocol  = 15,
  OffloadProtocol  = 16,

  FirewallReflect  = 17,
  FirewallBreach   = 18,

  DataMineProtocol = 19,

  StreetAccess     = 20,
  StreetDuration   = 21,

  DeepBreach       = 22,
  AdaptiveIntrusion = 23,

  OverclockPulse   = 24,

  ObfuscationProtocol = 25,

}

public abstract class BNPerkData {

  public static func GetMaxLevel(perk: BNPerk) -> Int32 {
    switch perk {
      case BNPerk.ColdTrace:        return 3;
      case BNPerk.NeuralTap:        return 2;
      case BNPerk.SubnetSpecialist: return 3;
      case BNPerk.ICEAnalyst:       return 3;
      case BNPerk.IntrusionSuite:   return 1;
      case BNPerk.GhostRun:         return 2;
      case BNPerk.TraceScrambler:   return 3;
      case BNPerk.ZeroSignature:    return 1;
      case BNPerk.DisarmICE:        return 1;
      case BNPerk.HidePresence:     return 1;
      case BNPerk.Purge:            return 1;
      case BNPerk.Sunder:           return 1;
      case BNPerk.TrackingProtocol: return 3;
      case BNPerk.IceBreaker:       return 2;
      case BNPerk.EntropyProtocol:  return 3;
      case BNPerk.CascadeProtocol:  return 1;
      case BNPerk.OffloadProtocol:  return 3;
      case BNPerk.FirewallReflect:  return 1;
      case BNPerk.FirewallBreach:   return 1;
      case BNPerk.DataMineProtocol: return 1;
      case BNPerk.StreetAccess:     return 3;
      case BNPerk.StreetDuration:   return 3;
      case BNPerk.DeepBreach:       return 2;
      case BNPerk.AdaptiveIntrusion: return 2;
      case BNPerk.OverclockPulse:   return 2;
      case BNPerk.ObfuscationProtocol: return 3;
      default:                       return 0;
    }
  }

  public static func GetName(perk: BNPerk) -> String {
    switch perk {
      case BNPerk.ColdTrace:        return "Cold Trace";
      case BNPerk.NeuralTap:        return "Neural Tap";
      case BNPerk.SubnetSpecialist: return "Subnet Specialist";
      case BNPerk.ICEAnalyst:       return "ICE Analyst";
      case BNPerk.IntrusionSuite:   return "Intrusion Suite";
      case BNPerk.GhostRun:         return "Ghost Run";
      case BNPerk.TraceScrambler:   return "Trace Scrambler";
      case BNPerk.ZeroSignature:    return "Zero Signature";
      case BNPerk.DisarmICE:        return "Disarm ICE";
      case BNPerk.HidePresence:     return "Hide Presence";
      case BNPerk.Purge:            return "Purge";
      case BNPerk.Sunder:           return "Sunder";
      case BNPerk.TrackingProtocol: return "Tracking Protocol";
      case BNPerk.IceBreaker:       return "Ice Breaker";
      case BNPerk.EntropyProtocol:  return "Entropy Protocol";
      case BNPerk.CascadeProtocol:  return "Cascade Protocol";
      case BNPerk.OffloadProtocol:  return "Offload Protocol";
      case BNPerk.FirewallReflect:  return "Firewall Reflect";
      case BNPerk.FirewallBreach:   return "Firewall Breach";
      case BNPerk.DataMineProtocol: return "DataMine Protocol";
      case BNPerk.StreetAccess:     return "Street Access";
      case BNPerk.StreetDuration:   return "Street Persistence";
      case BNPerk.DeepBreach:       return "Deep Breach";
      case BNPerk.AdaptiveIntrusion: return "Adaptive Intrusion";
      case BNPerk.OverclockPulse:   return "Overclock Pulse";
      case BNPerk.ObfuscationProtocol: return "Obfuscation Protocol";
      default:                       return "Unknown";
    }
  }

  public static func ApplyDevAll(player: ref<PlayerPuppet>, toMax: Bool) -> Void {
    if !IsDefined(player) { return; }
    let i: Int32 = 0;
    while i <= 25 {
      let perk: BNPerk = IntEnum<BNPerk>(i);
      player.SetBNPerkLevel(perk, toMax ? BNPerkData.GetMaxLevel(perk) : 0);
      i += 1;
    }
  }

  public static func GetRemoteBreachICEBoard(gi: GameInstance) -> TweakDBID {
    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gi);
    if !IsDefined(perkSys) { return t"Minigame.BNRemoteBreachICEBoard_FPS"; }
    let hasPurge:  Bool = perkSys.GetPerkLevel(BNPerk.Purge)  > 0;
    let hasSunder: Bool = perkSys.GetPerkLevel(BNPerk.Sunder) > 0;
    if hasPurge && hasSunder { return t"Minigame.BNRemoteBreachICEBoard_FPS"; }
    if hasPurge              { return t"Minigame.BNRemoteBreachICEBoard_FP";  }
    if hasSunder             { return t"Minigame.BNRemoteBreachICEBoard_FS";  }
    return t"Minigame.BNRemoteBreachICEBoard_F";
  }
}

@addField(PlayerPuppetPS)
public persistent let bnPerkLevels: array<Int32>;

@addMethod(PlayerPuppet)
public func GetBNPerkLevel(perk: BNPerk) -> Int32 {
  let ps: ref<PlayerPuppetPS> = this.GetPS() as PlayerPuppetPS;
  if !IsDefined(ps) { return 0; }
  let idx: Int32 = EnumInt(perk);
  if idx < 0 || idx >= ArraySize(ps.bnPerkLevels) { return 0; }
  return ps.bnPerkLevels[idx];
}

@addMethod(PlayerPuppet)
public func SetBNPerkLevel(perk: BNPerk, level: Int32) -> Void {
  let ps: ref<PlayerPuppetPS> = this.GetPS() as PlayerPuppetPS;
  if !IsDefined(ps) { return; }
  let idx: Int32 = EnumInt(perk);
  while ArraySize(ps.bnPerkLevels) <= idx {
    ArrayPush(ps.bnPerkLevels, 0);
  }
  ps.bnPerkLevels[idx] = level;
}

@addMethod(PlayerPuppet)
public func GetBNPerkLevelInt(idx: Int32) -> Int32 {
  return this.GetBNPerkLevel(IntEnum<BNPerk>(idx));
}

@addMethod(PlayerPuppet)
public func SetBNPerkLevelInt(idx: Int32, level: Int32) -> Void {
  this.SetBNPerkLevel(IntEnum<BNPerk>(idx), level);
}

public class BNPerkSystem extends ScriptableSystem {

  public static func GetInstance(gameInstance: GameInstance) -> ref<BNPerkSystem> {
    return GameInstance.GetScriptableSystemsContainer(gameInstance)
      .Get(n"BetterNetrunning.Perks.BNPerkSystem") as BNPerkSystem;
  }

  public func GetPerkLevel(perk: BNPerk) -> Int32 {
    let player: ref<PlayerPuppet> = GetPlayer(this.GetGameInstance());
    if !IsDefined(player) { return 0; }
    return player.GetBNPerkLevel(perk);
  }

  public func GetPerkLevelInt(idx: Int32) -> Int32 {
    return this.GetPerkLevel(IntEnum<BNPerk>(idx));
  }
}
