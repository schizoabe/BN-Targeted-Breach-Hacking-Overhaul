
module BetterNetrunning.UI

import BetterNetrunning.Core.*
import BetterNetrunning.Logging.*
import BetterNetrunning.Marking.*

@if(ModuleExists("RedWindows"))
import RedWindows.*

@if(ModuleExists("RedWindows"))
public class BNScoutTick extends DelayCallback {
  public let sys: wref<BNScoutSystem>;
  public func Call() -> Void {
    if IsDefined(this.sys) { this.sys.OnScoutTick(); }
  }
}

@if(ModuleExists("RedWindows"))
public class BNScoutSystem extends ScriptableSystem {

  private func OnAttach() -> Void {
    let cb: ref<BNScoutTick> = new BNScoutTick();
    cb.sys = this;
    GameInstance.GetDelaySystem(this.GetGameInstance()).DelayCallback(cb, 0.5, false);
  }

  public func OnScoutTick() -> Void {
    let gi: GameInstance = this.GetGameInstance();
    BNScoutWindow.Update(gi);
    let cb: ref<BNScoutTick> = new BNScoutTick();
    cb.sys = this;
    GameInstance.GetDelaySystem(gi).DelayCallback(cb, 0.5, false);
  }
}

@if(ModuleExists("RedWindows"))
public abstract class BNScoutWindow {

  public static func Update(gi: GameInstance) -> Void {
    let win: ref<RWWindow> = RedWindowsAPI.Window(gi, n"BN.Scout", "NETWORK SCOUT");
    if !IsDefined(win) { return; }

    win.minW = 520.0;
    win.SetOverlayOnly(true);

    let mss: ref<MarkingStateSystem> =
      GameInstance.GetScriptableSystemsContainer(gi)
        .Get(BNConstants.CLASS_MARKING_STATE_SYSTEM()) as MarkingStateSystem;
    if !IsDefined(mss) { return; }

    let heatBonus: Int32 = mss.GetHeatICEBonus();

    let headers: array<String> = ["TARGET", "ICE LEVEL", "STATUS"];
    let widths:  array<Float>  = [200.0, 130.0, 150.0];
    let rights:  array<Bool>   = [false, false, false];
    let cells:   array<String>;
    let rowCount: Int32 = 0;

    for entry in mss.GetMarkedRootEntries() {
      let req: Int32 = entry.iceHitsRequired;
      let app: Int32 = 0;
      let def: Bool  = false;
      let device: ref<Device> = GameInstance.FindEntityByID(gi, entry.entityID) as Device;
      if IsDefined(device) {
        let ps: ref<ScriptableDeviceComponentPS> = device.GetDevicePS();
        if IsDefined(ps) {
          app = ps.m_bnIceHitsApplied;
          if req == 0 { req = ps.m_bnIceHitsRequired; }
          def = ps.m_bnIceDefeated;
        }
      } else {
        let veh: ref<VehicleObject> = GameInstance.FindEntityByID(gi, entry.entityID) as VehicleObject;
        if IsDefined(veh) {
          let vps: ref<SharedGameplayPS> = veh.GetVehiclePS();
          if IsDefined(vps) {
            app = vps.m_bnIceHitsApplied;
            if req == 0 { req = vps.m_bnIceHitsRequired; }
            def = vps.m_bnIceDefeated;
          }
        }
      }
      ArrayPush(cells, entry.displayName + "|" + ICEDiagnosticUtils.GetTierLabel(req) + "|" + (def ? "FULLY COMPROMISED" : ICEDiagnosticUtils.GetStatusLabel(app, req + heatBonus)));
      rowCount += 1;
    }

    for entry in mss.GetMarkedNPCEntries() {
      let req: Int32 = entry.iceHitsRequired;
      let app: Int32 = 0;
      let def: Bool  = false;
      let npc: ref<ScriptedPuppet> = GameInstance.FindEntityByID(gi, entry.entityID) as ScriptedPuppet;
      if IsDefined(npc) {
        let ps: ref<ScriptedPuppetPS> = npc.GetPuppetPS() as ScriptedPuppetPS;
        if IsDefined(ps) {
          app = ps.m_bnNPCIceHitsApplied;
          if req == 0 { req = ps.m_bnNPCIceHitsRequired; }
          def = ps.m_bnNPCIceDefeated;
        }
      }
      ArrayPush(cells, entry.displayName + "|" + ICEDiagnosticUtils.GetTierLabel(req) + "|" + (def ? "FULLY COMPROMISED" : ICEDiagnosticUtils.GetStatusLabel(app, req + heatBonus)));
      rowCount += 1;
    }

    for entry in mss.GetMarkedCameraEntries() {
      let req: Int32 = entry.iceHitsRequired;
      let app: Int32 = 0;
      let def: Bool  = false;
      let device: ref<Device> = GameInstance.FindEntityByID(gi, entry.entityID) as Device;
      if IsDefined(device) {
        let ps: ref<ScriptableDeviceComponentPS> = device.GetDevicePS();
        if IsDefined(ps) {
          app = ps.m_bnIceHitsApplied;
          if req == 0 { req = ps.m_bnIceHitsRequired; }
          def = ps.m_bnIceDefeated;
        }
      }
      ArrayPush(cells, entry.displayName + "|" + ICEDiagnosticUtils.GetTierLabel(req) + "|" + (def ? "FULLY COMPROMISED" : ICEDiagnosticUtils.GetStatusLabel(app, req + heatBonus)));
      rowCount += 1;
    }

    for entry in mss.GetMarkedDefenseEntries() {
      let req: Int32 = entry.iceHitsRequired;
      let app: Int32 = 0;
      let def: Bool  = false;
      let device: ref<Device> = GameInstance.FindEntityByID(gi, entry.entityID) as Device;
      if IsDefined(device) {
        let ps: ref<ScriptableDeviceComponentPS> = device.GetDevicePS();
        if IsDefined(ps) {
          app = ps.m_bnIceHitsApplied;
          if req == 0 { req = ps.m_bnIceHitsRequired; }
          def = ps.m_bnIceDefeated;
        }
      }
      ArrayPush(cells, entry.displayName + "|" + ICEDiagnosticUtils.GetTierLabel(req) + "|" + (def ? "FULLY COMPROMISED" : ICEDiagnosticUtils.GetStatusLabel(app, req + heatBonus)));
      rowCount += 1;
    }

    if !win.IsVisible() && rowCount > 0 { win.Show(); }

    if rowCount == 0 {
      ArrayPush(cells, "— NO MARKED TARGETS —" + "|" + "—" + "|" + "—");
    }

    win.Table(n"scoutTbl", headers, cells, -1, 8);
    win.SetTableColumns(n"scoutTbl", widths, rights);
  }
}
