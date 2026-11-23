
module BetterNetrunning.Core

import BetterNetrunning.Core.*

public abstract class TimeUtils {

    public static func GetCurrentTimestamp(gameInstance: GameInstance) -> Float {
        let gt: GameTime = GameInstance.GetTimeSystem(gameInstance).GetGameTime();
        return Cast<Float>(GameTime.Days(gt)) * 86400.0
            + Cast<Float>(GameTime.Hours(gt)) * 3600.0
            + Cast<Float>(GameTime.Minutes(gt)) * 60.0
            + Cast<Float>(GameTime.Seconds(gt));
    }

    public static func SetDeviceUnlockTimestamp(
        sharedPS: ref<SharedGameplayPS>,
        TargetType: TargetType,
        timestamp: Float
    ) -> Void {
        switch TargetType {
            case TargetType.NPC:
                sharedPS.m_betterNetrunningUnlockTimestampNPCs = timestamp;
                break;
            case TargetType.Camera:
                sharedPS.m_betterNetrunningUnlockTimestampCameras = timestamp;
                break;
            case TargetType.Turret:
                sharedPS.m_betterNetrunningUnlockTimestampTurrets = timestamp;
                break;
            default:
                sharedPS.m_betterNetrunningUnlockTimestampBasic = timestamp;
                break;
        }
    }
}
