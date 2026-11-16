
module BetterNetrunning.Core

import BetterNetrunning.Logging.*
import BetterNetrunning.Marking.*
import BetterNetrunning.Perks.*

public class BNIceLoopCallbacks extends IScriptable {

  public func OnBeforeLaunch(gi: GameInstance, isFinishBoard: Bool) -> Void {}

  public func OnCleared(gi: GameInstance) -> Bool { return false; }

  public func OnLost(gi: GameInstance) -> Void {}

  public func OnExited(gi: GameInstance) -> Void {}

  public func OnProgressChanged(gi: GameInstance, hitsApplied: Int32, hitsRequired: Int32) -> Void {}
}

public class BNIceLoopEngine {

  public static func HeatMaxThreshold() -> Float { return 0.95; }

  public static func BuildProgramList(gi: GameInstance, isFinishBoard: Bool) -> array<TweakDBID> {
    let list: array<TweakDBID>;

    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gi);
    let hasPurge: Bool = IsDefined(perkSys) && perkSys.GetPerkLevel(BNPerk.Purge) > 0;
    let hasSunder: Bool = IsDefined(perkSys) && perkSys.GetPerkLevel(BNPerk.Sunder) > 0;

    if !isFinishBoard {
      ArrayPush(list, t"MinigameProgram.BNIceLoop_Fracture");
    }
    if hasPurge {
      ArrayPush(list, t"MinigameProgram.BNIceLoop_Purge");
    }
    if !isFinishBoard && hasSunder {
      ArrayPush(list, t"MinigameProgram.BNIceLoop_Sunder");
    }
    if isFinishBoard {
      ArrayPush(list, t"MinigameProgram.BNIceLoop_GainAccess");
    }
    ArrayPush(list, t"MinigameProgram.BNIceLoop_Exit");
    return list;
  }
}

public class BNIceLoopSucceeded extends BNHackResultCallback {
  public let session: wref<BNIceLoopSession>;
  public func Execute() -> Void {
    if IsDefined(this.session) { this.session.OnBoardSucceeded(); }
  }
}

public class BNIceLoopFailed extends BNHackResultCallback {
  public let session: wref<BNIceLoopSession>;
  public func Execute() -> Void {
    if IsDefined(this.session) { this.session.OnBoardFailed(); }
  }
}

public class BNIceLoopReopenCallback extends DelayCallback {
  public let session: wref<BNIceLoopSession>;
  public func Call() -> Void {
    if IsDefined(this.session) { this.session.OnScheduledRelaunch(); }
  }
}

public class BNIceLoopDirector extends ScriptableSystem {
  public let activeSession: ref<BNIceLoopSession>;

  public static func GetInstance(gi: GameInstance) -> ref<BNIceLoopDirector> {
    return GameInstance.GetScriptableSystemsContainer(gi).Get(n"BetterNetrunning.Core.BNIceLoopDirector") as BNIceLoopDirector;
  }
}

public class BNIceLoopSession extends IScriptable {
  private let m_hitsRequired:  Int32;
  private let m_hitsApplied:   Int32;
  private let m_breakBoard:    TweakDBID;
  private let m_finishBoard:   TweakDBID;
  private let m_finishDaemon:  TweakDBID;
  private let m_networkName:   String;
  private let m_requester:     wref<GameObject>;
  private let m_gameInstance:  GameInstance;
  private let m_callbacks:     ref<BNIceLoopCallbacks>;
  private let m_listener:      ref<BNHackResultListener>;
  private let m_active:        Bool;

  public func IsActive() -> Bool { return this.m_active; }

  public func Start(
    gi: GameInstance,
    requester: wref<GameObject>,
    hitsRequired: Int32,
    initialHitsApplied: Int32,
    breakBoard: TweakDBID,
    finishBoard: TweakDBID,
    finishDaemon: TweakDBID,
    networkName: String,
    callbacks: ref<BNIceLoopCallbacks>
  ) -> Bool {
    if this.m_active {
      BNWarn("IceLoopEngine", "Start: session already active — ignoring");
      return false;
    }
    if !IsDefined(requester) {
      BNError("IceLoopEngine", "Start: requester not defined");
      return false;
    }

    this.m_gameInstance = gi;
    this.m_requester     = requester;
    this.m_hitsRequired   = hitsRequired > 0 ? hitsRequired : 1;
    this.m_hitsApplied    = initialHitsApplied > 0 ? initialHitsApplied : 0;
    if this.m_hitsApplied > this.m_hitsRequired { this.m_hitsApplied = this.m_hitsRequired; }
    this.m_breakBoard     = breakBoard;
    this.m_finishBoard    = finishBoard;
    this.m_finishDaemon   = finishDaemon;
    this.m_networkName    = networkName;
    this.m_callbacks      = callbacks;
    this.m_active         = true;

    BNInfo("IceLoopEngine", "Start: \"" + networkName + "\" — ICE pool "
      + ToString(this.m_hitsApplied) + "/" + ToString(this.m_hitsRequired));
    return this.LaunchBoardNow();
  }

  private func LaunchBoardNow() -> Bool {
    let isFinish: Bool = this.m_hitsApplied >= this.m_hitsRequired;
    let board: TweakDBID = isFinish ? this.m_finishBoard : this.m_breakBoard;

    if IsDefined(this.m_callbacks) {
      this.m_callbacks.OnBeforeLaunch(this.m_gameInstance, isFinish);
    }

    let succeeded: ref<BNIceLoopSucceeded> = new BNIceLoopSucceeded();
    succeeded.session = this;
    let failed: ref<BNIceLoopFailed> = new BNIceLoopFailed();
    failed.session = this;

    this.m_listener = new BNHackResultListener();
    this.m_listener.successCB = succeeded;
    this.m_listener.failCB    = failed;
    this.m_listener.Arm(this.m_gameInstance);

    let launched: Bool = BNNativeBreachLauncher.Launch(this.m_gameInstance, this.m_requester, board, this.m_networkName);
    if !launched {
      BNWarn("IceLoopEngine", "LaunchBoardNow: Launch failed — ending session");
      this.EndSession();
    }
    return launched;
  }

  private func ScheduleNextBoard() -> Void {
    let cb: ref<BNIceLoopReopenCallback> = new BNIceLoopReopenCallback();
    cb.session = this;
    GameInstance.GetDelaySystem(this.m_gameInstance).DelayCallback(cb, 0.5, false);
  }

  public func OnScheduledRelaunch() -> Void {
    if !this.m_active { return; }
    this.LaunchBoardNow();
  }

  private func EndSession() -> Void {
    this.m_active   = false;
    this.m_listener  = null;
  }

  private func ApplyHits(hits: Int32) -> Void {
    this.m_hitsApplied += hits;
    if this.m_hitsApplied > this.m_hitsRequired {
      this.m_hitsApplied = this.m_hitsRequired;
    }
  }

  private func GetMarking(gi: GameInstance) -> ref<MarkingStateSystem> {
    return GameInstance.GetScriptableSystemsContainer(gi).Get(BNConstants.CLASS_MARKING_STATE_SYSTEM()) as MarkingStateSystem;
  }

  public func OnBoardSucceeded() -> Void {
    if !this.m_active { return; }
    let gi: GameInstance = this.m_gameInstance;

    let minigameBB: ref<IBlackboard> = GameInstance.GetBlackboardSystem(gi).Get(GetAllBlackboardDefs().HackingMinigame);
    let activePrograms: array<TweakDBID> = FromVariant<array<TweakDBID>>(
      minigameBB.GetVariant(GetAllBlackboardDefs().HackingMinigame.ActivePrograms));

    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gi);
    let iceAnalystBonus: Int32 = IsDefined(perkSys) ? perkSys.GetPerkLevel(BNPerk.ICEAnalyst) : 0;
    let ms: ref<MarkingStateSystem> = this.GetMarking(gi);

    let gainedAccess: Bool = false;
    let exited: Bool = false;

    let i: Int32 = 0;
    while i < ArraySize(activePrograms) {
      let pid: TweakDBID = activePrograms[i];

      if Equals(pid, BNConstants.PROGRAM_BN_ICEPICK_V1()) {
        let hits: Int32 = 2 + iceAnalystBonus + RandRange(0, 4);
        this.ApplyHits(hits);
        if IsDefined(ms) { ms.AddSessionHeat(0.20); }
        BNInfo("IceLoopEngine", "Fracture — " + ToString(hits) + " ICE hits, heat +0.20");

      } else if Equals(pid, BNConstants.PROGRAM_BN_ICEPICK_V2()) {
        if IsDefined(ms) { ms.AddSessionHeat(-0.50); }
        BNInfo("IceLoopEngine", "Purge — heat -0.50");

      } else if Equals(pid, BNConstants.PROGRAM_BN_ICEPICK_V3()) {
        let hits: Int32 = 5 + iceAnalystBonus + RandRange(0, 4);
        this.ApplyHits(hits);
        BNInfo("IceLoopEngine", "Sunder — " + ToString(hits) + " ICE hits, no heat change");

      } else if Equals(pid, BNConstants.PROGRAM_BN_EXIT_PROTOCOL()) {
        exited = true;

      } else if Equals(pid, this.m_finishDaemon) {
        gainedAccess = true;
      }
      i += 1;
    }

    BNInfo("IceLoopEngine", "Board resolved — ICE " + ToString(this.m_hitsApplied) + "/" + ToString(this.m_hitsRequired)
      + ", heat=" + ToString(IsDefined(ms) ? ms.GetSessionHeat() : -1.0));

    if IsDefined(this.m_callbacks) {
      this.m_callbacks.OnProgressChanged(gi, this.m_hitsApplied, this.m_hitsRequired);
    }

    if gainedAccess {
      let keepLooping: Bool = false;
      if IsDefined(this.m_callbacks) { keepLooping = this.m_callbacks.OnCleared(gi); }
      if !keepLooping {
        this.EndSession();
        return;
      }

    }
    if exited {
      this.EndSession();
      if IsDefined(this.m_callbacks) { this.m_callbacks.OnExited(gi); }
      return;
    }
    if IsDefined(ms) && ms.GetSessionHeat() >= BNIceLoopEngine.HeatMaxThreshold() {
      BNInfo("IceLoopEngine", "Heat maxed — ending loop, Counter-Breach handoff");
      this.EndSession();
      if IsDefined(this.m_callbacks) { this.m_callbacks.OnLost(gi); }
      return;
    }
    this.ScheduleNextBoard();
  }

  public func OnBoardFailed() -> Void {
    if !this.m_active { return; }
    let gi: GameInstance = this.m_gameInstance;
    let ms: ref<MarkingStateSystem> = this.GetMarking(gi);
    if IsDefined(ms) { ms.AddSessionHeat(0.50); }
    BNInfo("IceLoopEngine", "Board failed — heat +0.50 (heat="
      + ToString(IsDefined(ms) ? ms.GetSessionHeat() : -1.0) + ")");

    if IsDefined(ms) && ms.GetSessionHeat() >= BNIceLoopEngine.HeatMaxThreshold() {
      BNInfo("IceLoopEngine", "Heat maxed — ending loop, Counter-Breach handoff");
      this.EndSession();
      if IsDefined(this.m_callbacks) { this.m_callbacks.OnLost(gi); }
      return;
    }
    this.ScheduleNextBoard();
  }
}
