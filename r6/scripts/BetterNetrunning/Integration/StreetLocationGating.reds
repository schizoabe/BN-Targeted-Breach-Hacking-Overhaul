
module BetterNetrunning.Integration

@if(ModuleExists("StreetLogger.System"))
import StreetLogger.System.*

@if(ModuleExists("StreetLogger.System"))
import StreetLogger.Data.*

public enum BNStreetScope {
  Crossroad  = 0,
  Street     = 1,
  SubDistrict = 2,
  District   = 3
}

public struct BNStreetLocation {
  public let crossroad: String;
  public let streetName: String;
  public let subDistrict: String;
  public let district: String;
}

@if(ModuleExists("StreetLogger.System"))
public static func BN_GetLocationAtPosition(gameInstance: GameInstance, pos: Vector4) -> BNStreetLocation {
  let result: BNStreetLocation;
  let sys: ref<StreetLocationSystem> = StreetLocationSystem.GetInstance(gameInstance);
  if !IsDefined(sys) {
    return result;
  }
  let data: StreetLocationData = sys.GetLocationAtPosition(pos);
  result.crossroad   = data.crossroad;
  result.streetName  = data.streetName;
  result.subDistrict = data.subDistrict;
  result.district     = data.district;
  return result;
}

@if(!ModuleExists("StreetLogger.System"))
public static func BN_GetLocationAtPosition(gameInstance: GameInstance, pos: Vector4) -> BNStreetLocation {
  let result: BNStreetLocation;
  return result;
}

public static func BN_GetLocationField(location: BNStreetLocation, scope: BNStreetScope) -> String {
  switch scope {
    case BNStreetScope.Crossroad:   return location.crossroad;
    case BNStreetScope.Street:      return location.streetName;
    case BNStreetScope.SubDistrict: return location.subDistrict;
    default:                        return location.district;
  }
}

public static func BN_IsUnresolvedStreetName(name: String) -> Bool {
  return Equals(name, "Off-Road") || Equals(name, "Unknown") || Equals(name, "Indoor") || Equals(name, "");
}

@if(ModuleExists("StreetLogger.System"))
public static func BN_GetNearbyStreetsFlatXY(gameInstance: GameInstance, pos: Vector4, radius: Float) -> array<String> {
  let result: array<String>;
  let segments: array<ref<StreetSegment>> = StreetRegistry.GetAllStreets();
  let i: Int32 = 0;
  while i < ArraySize(segments) {
    if !ArrayContains(result, segments[i].streetName) {
      let nodes: array<Vector4> = segments[i].nodes;
      let j: Int32 = 0;
      while j < ArraySize(nodes) - 1 {
        if BN_DistanceToSegmentXY(pos, nodes[j], nodes[j + 1]) <= radius {
          ArrayPush(result, segments[i].streetName);
          break;
        }
        j += 1;
      }
    }
    i += 1;
  }
  return result;
}

@if(!ModuleExists("StreetLogger.System"))
public static func BN_GetNearbyStreetsFlatXY(gameInstance: GameInstance, pos: Vector4, radius: Float) -> array<String> {
  let result: array<String>;
  return result;
}

public static func BN_DistanceToSegmentXY(p: Vector4, a: Vector4, b: Vector4) -> Float {
  let abX: Float = b.X - a.X;
  let abY: Float = b.Y - a.Y;
  let apX: Float = p.X - a.X;
  let apY: Float = p.Y - a.Y;
  let abLenSq: Float = abX * abX + abY * abY;
  let t: Float = abLenSq > 0.0001 ? ClampF((apX * abX + apY * abY) / abLenSq, 0.0, 1.0) : 0.0;
  let closestX: Float = a.X + t * abX;
  let closestY: Float = a.Y + t * abY;
  let dx: Float = p.X - closestX;
  let dy: Float = p.Y - closestY;
  return SqrtF(dx * dx + dy * dy);
}

@if(ModuleExists("StreetLogger.System"))
public static func BN_GetAllStreetNames(gameInstance: GameInstance) -> array<String> {
  let result: array<String>;
  let segments: array<ref<StreetSegment>> = StreetRegistry.GetAllStreets();
  let i: Int32 = 0;
  while i < ArraySize(segments) {
    if !Equals(segments[i].streetName, "") && !ArrayContains(result, segments[i].streetName) {
      ArrayPush(result, segments[i].streetName);
    }
    i += 1;
  }
  return result;
}

@if(!ModuleExists("StreetLogger.System"))
public static func BN_GetAllStreetNames(gameInstance: GameInstance) -> array<String> {
  let result: array<String>;
  return result;
}

@if(ModuleExists("StreetLogger.System"))
public static func BN_GetAllSubDistrictNames(gameInstance: GameInstance) -> array<String> {
  let result: array<String>;
  let segments: array<ref<StreetSegment>> = StreetRegistry.GetAllStreets();
  let i: Int32 = 0;
  while i < ArraySize(segments) {

    if !Equals(segments[i].subDistrict, "Unknown") && !Equals(segments[i].subDistrict, "")
      && !ArrayContains(result, segments[i].subDistrict) {
      ArrayPush(result, segments[i].subDistrict);
    }
    i += 1;
  }
  return result;
}

@if(!ModuleExists("StreetLogger.System"))
public static func BN_GetAllSubDistrictNames(gameInstance: GameInstance) -> array<String> {
  let result: array<String>;
  return result;
}

public static func BN_GetAllDistrictNames(gameInstance: GameInstance) -> array<String> {
  let result: array<String>;
  ArrayPush(result, "City Center");
  ArrayPush(result, "Watson");
  ArrayPush(result, "Westbrook");
  ArrayPush(result, "Heywood");
  ArrayPush(result, "Pacifica");
  ArrayPush(result, "Santo Domingo");
  ArrayPush(result, "Badlands");
  return result;
}

public static func BN_GetAllNamesForScope(gameInstance: GameInstance, scope: BNStreetScope) -> array<String> {
  let names: array<String>;
  if Equals(scope, BNStreetScope.Street) {
    names = BN_GetAllStreetNames(gameInstance);
  } else if Equals(scope, BNStreetScope.SubDistrict) {
    names = BN_GetAllSubDistrictNames(gameInstance);
  } else if Equals(scope, BNStreetScope.District) {
    names = BN_GetAllDistrictNames(gameInstance);
  }

  BN_SortStringsAlphabetically(names);
  return names;
}

public static func BN_SortStringsAlphabetically(names: script_ref<array<String>>) -> Void {
  let n: Int32 = ArraySize(Deref(names));
  let i: Int32 = 1;
  while i < n {
    let current: String = Deref(names)[i];
    let j: Int32 = i - 1;
    while j >= 0 && StrCmp(Deref(names)[j], current) > 0 {
      Deref(names)[j + 1] = Deref(names)[j];
      j -= 1;
    }
    Deref(names)[j + 1] = current;
    i += 1;
  }
}
