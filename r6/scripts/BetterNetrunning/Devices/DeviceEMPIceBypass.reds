
module BetterNetrunning.Devices

import BetterNetrunning.Network.*
import BetterNetrunning.Core.*
import BetterNetrunning.Marking.*
import BetterNetrunning.Utils.*

@if(ModuleExists("AmmoExpanded"))
import AmmoExpanded.*

private static func TryAutoUnlockDevice(device: ref<Device>, devicePS: ref<ScriptableDeviceComponentPS>, gi: GameInstance) -> Void {
  if !devicePS.m_bnIceDefeated || devicePS.IsBreached() { return; };

  let targetType: TargetType = DaemonFilterUtils.IsCamera(devicePS)
    ? TargetType.Camera
    : (DaemonFilterUtils.IsTurret(devicePS) ? TargetType.Turret : TargetType.Basic);
  let persistency: ref<GamePersistencySystem> = GameInstance.GetPersistencySystem(gi);
  TargetedBreachUtils.UnlockDevice(device, targetType, TimeUtils.GetCurrentTimestamp(gi), persistency);
}

@wrapMethod(InteractiveDevice)
protected cb func OnEMPHitEvent(evt: ref<EMPHitEvent>) -> Bool {
  let result: Bool = wrappedMethod(evt);

  let devicePS: ref<ScriptableDeviceComponentPS> = this.GetDevicePS();
  if !IsDefined(devicePS) { return result; };

  if RandRange(0, 100) >= BNConstants.EMP_ICE_BYPASS_CHANCE_PERCENT() { return result; };

  NetworkStateUtils.ApplyIcepickEffect(devicePS, this.GetGame(), 999);
  TryAutoUnlockDevice(this, devicePS, this.GetGame());

  return result;
}

@if(ModuleExists("AmmoExpanded"))
@wrapMethod(Device)
protected cb func OnHitEvent(hit: ref<gameHitEvent>) -> Bool {
  let result: Bool = wrappedMethod(hit);

  let devicePS: ref<ScriptableDeviceComponentPS> = this.GetDevicePS();
  if !IsDefined(devicePS) { return result; };

  let shooter: ref<GameObject> = hit.attackData.GetInstigator();
  let weapon: ref<WeaponObject> = hit.attackData.GetWeapon();
  if !IsDefined(shooter) || !IsDefined(weapon) { return result; };

  let system: ref<AERoundSystem> = AERoundSystem.Get(this.GetGame());
  if !IsDefined(system) { return result; };

  let cal: ref<AECaliber> = system.Table().ForWeapon(weapon.GetItemID());
  if !IsDefined(cal) { return result; };

  let round: TweakDBID = AEHit.RoundOf(shooter, weapon);
  if !TDBID.IsValid(round) || NotEquals(cal.Element(round), "EMP") { return result; };

  if RandRange(0, 100) >= BNConstants.EMP_ICE_BYPASS_CHANCE_PERCENT() { return result; };

  NetworkStateUtils.ApplyIcepickEffect(devicePS, this.GetGame(), 999);
  TryAutoUnlockDevice(this, devicePS, this.GetGame());

  return result;
}
