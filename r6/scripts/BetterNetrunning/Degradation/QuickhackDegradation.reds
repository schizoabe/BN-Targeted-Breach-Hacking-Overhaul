
module BetterNetrunning.Degradation

import BetterNetrunning.Core.*
import BetterNetrunning.Logging.*
import BetterNetrunning.Perks.*
import WeaponConditioning.*

public class BNQuickhackDegradationRegistrar extends ScriptableSystem {
  public func OnAttach() {
    GameInstance.GetCallbackSystem()
      .RegisterCallback(n"Session/Ready", this, n"OnSessionReady")
      .SetLifetime(CallbackLifetime.Forever);
  }

  protected cb func OnSessionReady(event: ref<GameSessionEvent>) -> Void {

    let config: ref<ExtraItemConditioningConfig> = new ExtraItemConditioningConfig();
    config.useCondition          = true;
    config.statsDisplayLocation  = ConditionStatsDisplayLocation.WeaponBar;
    config.isTierDegradable      = false;
    config.canMaintain           = false;
    config.canUpgrade            = false;
    config.maintainCostMul       = 1.0;
    config.upgradeCostMul        = 1.0;
    config.descriptionLineType   = DescriptionLineType.None;
    config.canSelfDamage         = false;
    config.decayMultiplier       = 1.0;
    config.useCustomConditionName = true;
    WeaponConditioningSystem.SetItemConditionConfig(mm_extraItemTypes.Cyberdeck, config);
    BNInfo("QuickhackDegradation", "Registered Cyberdeck (quickhack) condition tracking with Weapon Conditioning — custom name enabled");
  }
}

public abstract class BNQuickhackDegradationUtils {

  public static func GetFamily(actionId: TweakDBID) -> CName {
    let s: String = TDBID.ToStringDEBUG(actionId);
    let lvlPos: Int32 = StrFindFirst(s, "Lvl");
    if lvlPos >= 0 {
      s = StrMid(s, 0, lvlPos);
    };
    return StringToName(s);
  }

  public static func GetRankForItem(itemTdbid: TweakDBID) -> Int32 {
    let rec: ref<Item_Record> = TweakDBInterface.GetItemRecord(itemTdbid);
    if !IsDefined(rec) { return -1; };
    let quality: gamedataQuality = rec.Quality().Type();
    if Equals(quality, gamedataQuality.Common) || Equals(quality, gamedataQuality.CommonPlus)             { return 0; };
    if Equals(quality, gamedataQuality.Uncommon) || Equals(quality, gamedataQuality.UncommonPlus)         { return 1; };
    if Equals(quality, gamedataQuality.Rare) || Equals(quality, gamedataQuality.RarePlus)                 { return 2; };
    if Equals(quality, gamedataQuality.Epic) || Equals(quality, gamedataQuality.EpicPlus)                 { return 3; };
    if Equals(quality, gamedataQuality.Legendary) || Equals(quality, gamedataQuality.LegendaryPlus)       { return 4; };
    if Equals(quality, gamedataQuality.LegendaryPlusPlus)                                                 { return 5; };
    return -1;
  }

  private static func GetAverageUsesForRank(rank: Int32) -> Int32 {
    if rank == 0 { return 3;  };
    if rank == 1 { return 5;  };
    if rank == 2 { return 6;  };
    if rank == 3 { return 7;  };
    if rank == 4 { return 10; };
    if rank == 5 { return 15; };
    return 0;
  }

  public static func IsTracked(rank: Int32) -> Bool {
    return BNQuickhackDegradationUtils.GetAverageUsesForRank(rank) > 0;
  }

  private static func GetBaseDecayPerUse(rank: Int32) -> Float {
    let avgUses: Int32 = BNQuickhackDegradationUtils.GetAverageUsesForRank(rank);
    if avgUses <= 0 { return 0.0; };
    return 100.0 / Cast<Float>(avgUses);
  }

  private static func GetObfuscationSkipChancePercent(perkRank: Int32) -> Int32 {
    if perkRank == 1 { return 10; };
    if perkRank == 2 { return 30; };
    if perkRank == 3 { return 50; };
    return 0;
  }

  private static func GetObfuscationPerkRank(gi: GameInstance) -> Int32 {
    let perkSys: ref<BNPerkSystem> = BNPerkSystem.GetInstance(gi);
    if !IsDefined(perkSys) { return 0; };
    return perkSys.GetPerkLevel(BNPerk.ObfuscationProtocol);
  }

  private static func GetRarityMultiplier(puppet: ref<ScriptedPuppet>) -> Float {
    if !IsDefined(puppet) { return 1.0; };
    let rarity: gamedataNPCRarity = puppet.GetNPCRarity();
    if Equals(rarity, gamedataNPCRarity.Trash)  { return 0.5;  };
    if Equals(rarity, gamedataNPCRarity.Weak)   { return 0.75; };
    if Equals(rarity, gamedataNPCRarity.Normal) { return 1.0;  };
    if Equals(rarity, gamedataNPCRarity.Rare)   { return 1.25; };
    if Equals(rarity, gamedataNPCRarity.Officer){ return 1.25; };
    if Equals(rarity, gamedataNPCRarity.Elite)  { return 1.5;  };
    if Equals(rarity, gamedataNPCRarity.MaxTac) { return 1.75; };
    if Equals(rarity, gamedataNPCRarity.Boss)   { return 2.0;  };
    return 1.0;
  }

  public static func RollDecay(rank: Int32, target: ref<ScriptedPuppet>) -> Float {
    let base: Float = BNQuickhackDegradationUtils.GetBaseDecayPerUse(rank);
    if base <= 0.0 { return 0.0; };

    if IsDefined(target) {
      let skipChance: Int32 = BNQuickhackDegradationUtils.GetObfuscationSkipChancePercent(
        BNQuickhackDegradationUtils.GetObfuscationPerkRank(target.GetGame()));
      if skipChance > 0 && RandRange(0, 100) < skipChance { return 0.0; };
    };

    let rarityMul: Float = BNQuickhackDegradationUtils.GetRarityMultiplier(target);
    let jitter: Float = RandRangeF(0.8, 1.2);
    return base * rarityMul * jitter;
  }

  public static func FindInstalledItemForFamily(gi: GameInstance, player: ref<PlayerPuppet>, family: CName) -> ItemID {
    let cyberdeckId: ItemID = EquipmentSystem.GetData(player).GetActiveItem(gamedataEquipmentArea.SystemReplacementCW);
    if !ItemID.IsValid(cyberdeckId) { return ItemID.None(); };

    let slots: array<SPartSlots> = ItemModificationSystem.GetAllSlots(player, cyberdeckId);
    let i: Int32 = 0;
    while i < ArraySize(slots) {
      if ItemID.IsValid(slots[i].installedPart) {
        let actions: array<TweakDBID> = FromVariant<array<TweakDBID>>(TweakDBInterface.GetFlat(ItemID.GetTDBID(slots[i].installedPart) + t".objectActions"));
        let j: Int32 = 0;
        while j < ArraySize(actions) {
          if Equals(BNQuickhackDegradationUtils.GetFamily(actions[j]), family) {
            return slots[i].installedPart;
          };
          j += 1;
        };
      };
      i += 1;
    };
    return ItemID.None();
  }

  public static func IsActualQuickhackItem(itemTdbid: TweakDBID) -> Bool {
    let actions: array<TweakDBID> = FromVariant<array<TweakDBID>>(TweakDBInterface.GetFlat(itemTdbid + t".objectActions"));
    let i: Int32 = 0;
    while i < ArraySize(actions) {
      if StrBeginsWith(TDBID.ToStringDEBUG(actions[i]), "QuickHack.") {
        return true;
      };
      i += 1;
    };
    return false;
  }

  public static func FindSpareItemForFamily(gi: GameInstance, player: ref<PlayerPuppet>, family: CName) -> ItemID {
    let ts: ref<TransactionSystem> = GameInstance.GetTransactionSystem(gi);
    let items: array<wref<gameItemData>>;
    ts.GetItemList(player, items);
    let i: Int32 = 0;
    while i < ArraySize(items) {
      let itemData: wref<gameItemData> = items[i];
      if IsDefined(itemData) {
        let candidateID: ItemID = itemData.GetID();
        let actions: array<TweakDBID> = FromVariant<array<TweakDBID>>(TweakDBInterface.GetFlat(ItemID.GetTDBID(candidateID) + t".objectActions"));
        let j: Int32 = 0;
        while j < ArraySize(actions) {
          if Equals(BNQuickhackDegradationUtils.GetFamily(actions[j]), family) {
            return candidateID;
          };
          j += 1;
        };
      };
      i += 1;
    };
    return ItemID.None();
  }

  public static func RemoveInstalledItem(gi: GameInstance, player: ref<PlayerPuppet>, targetItemID: ItemID, family: CName) -> Void {
    let cyberdeckId: ItemID = EquipmentSystem.GetData(player).GetActiveItem(gamedataEquipmentArea.SystemReplacementCW);
    if !ItemID.IsValid(cyberdeckId) { return; };

    let itemModSys: ref<ItemModificationSystem> = GameInstance.GetScriptableSystemsContainer(gi)
      .Get(n"ItemModificationSystem") as ItemModificationSystem;
    if !IsDefined(itemModSys) { return; };

    let slots: array<SPartSlots> = ItemModificationSystem.GetAllSlots(player, cyberdeckId);
    let i: Int32 = 0;
    while i < ArraySize(slots) {
      if ItemID.IsValid(slots[i].installedPart) && slots[i].installedPart == targetItemID {
        let vacatedSlot: TweakDBID = slots[i].slotID;

        itemModSys.RemoveItemPart(player, cyberdeckId, vacatedSlot, true);
        GameInstance.GetTransactionSystem(gi).RemoveItem(player, targetItemID, 1);

        let spareItemID: ItemID = BNQuickhackDegradationUtils.FindSpareItemForFamily(gi, player, family);
        if ItemID.IsValid(spareItemID) {
          itemModSys.InstallItemPart(player, cyberdeckId, spareItemID, vacatedSlot);
          BNInfo("QuickhackDegradation", NameToString(family) + " auto-reslotted a spare copy into the vacated slot");
        };
        return;
      };
      i += 1;
    };
  }
}

@wrapMethod(ScriptedPuppet)
protected cb func OnUploadProgressStateChanged(evt: ref<UploadProgramProgressEvent>) -> Bool {
  if Equals(evt.state, EUploadProgramState.COMPLETED) && Equals(evt.progressBarContext, EProgressBarContext.QuickHack) {
    let action = evt.action;
    if IsDefined(action) {
      let executor: ref<GameObject> = action.GetExecutor();
      if IsDefined(executor) && executor.IsPlayer() {
        let player: ref<PlayerPuppet> = executor as PlayerPuppet;
        let gi: GameInstance = this.GetGame();
        let family: CName = BNQuickhackDegradationUtils.GetFamily(action.GetObjectActionID());
        let installedItemID: ItemID = BNQuickhackDegradationUtils.FindInstalledItemForFamily(gi, player, family);
        if ItemID.IsValid(installedItemID) {
          let itemTdbid: TweakDBID = ItemID.GetTDBID(installedItemID);
          let rank: Int32 = BNQuickhackDegradationUtils.GetRankForItem(itemTdbid);
          if rank >= 0 {
            let decay: Float = BNQuickhackDegradationUtils.RollDecay(rank, this);
            if decay > 0.0 {

              let statsSystem: ref<StatsSystem> = GameInstance.GetStatsSystem(gi);
              let objID: StatsObjectID = Cast<StatsObjectID>(installedItemID);
              let current: Float = GetCondition(statsSystem, objID);
              let newCondition: Float = current - decay;
              if newCondition < 0.0 { newCondition = 0.0; };
              SetCondition(statsSystem, objID, newCondition);
              BNInfo("QuickhackDegradation", NameToString(family) + " [" + ToString(rank) + "] decayed " + ToString(decay) + " -> condition " + ToString(newCondition));
              if newCondition <= 0.0 {
                BNQuickhackDegradationUtils.RemoveInstalledItem(gi, player, installedItemID, family);
                BNInfo("QuickhackDegradation", NameToString(family) + " fully patched and removed from cyberdeck");
              };
            };
          };
        };
      };
    };
  };
  return wrappedMethod(evt);
}

@addMethod(NewItemTooltipDetailsStatsModule)
private final func BNQHD_SuppressNonQuickhackRow(statsManager: wref<UIInventoryItemStatsManager>) -> Void {
  if !IsDefined(statsManager) || !IsDefined(statsManager.m_gameItemData) { return; };
  let itemData: wref<gameItemData> = statsManager.m_gameItemData;
  if !Equals(itemData.GetItemType(), gamedataItemType.Prt_Program) { return; };
  if BNQuickhackDegradationUtils.IsActualQuickhackItem(ItemID.GetTDBID(itemData.GetID())) { return; };

  let container: ref<inkWidget> = inkWidgetRef.Get(this.m_statsContainer);
  let compound: ref<inkCompoundWidget> = container as inkCompoundWidget;
  if !IsDefined(compound) { return; };
  let n: Int32 = compound.GetNumChildren();
  if n <= 0 { return; };
  let lastChild: ref<inkWidget> = compound.GetWidgetByIndex(n - 1);
  if IsDefined(lastChild) { lastChild.SetVisible(false); };
}

@wrapMethod(NewItemTooltipDetailsStatsModule)
public func NEW_Update(data: wref<UIInventoryItem>) -> Void {
  wrappedMethod(data);
  this.BNQHD_SuppressNonQuickhackRow(data.GetStatsManager());
}
@wrapMethod(NewItemTooltipDetailsStatsModule)
public func Update(data: ref<MinimalItemTooltipData>) -> Void {
  wrappedMethod(data);
  this.BNQHD_SuppressNonQuickhackRow(data.GetStatsManager());
}

@wrapMethod(ItemTooltipCommonController)
protected func UpdateLayout() -> Void {
  wrappedMethod();
  if Equals(this.m_data.itemType, gamedataItemType.Prt_Program) && !BNQuickhackDegradationUtils.IsActualQuickhackItem(this.m_data.itemTweakID) {
    inkWidgetRef.SetVisible(this.m_itemCyberwareContainer, false);
  };
}
@wrapMethod(NewItemTooltipCommonController)
protected func UpdateLayout() -> Void {
  wrappedMethod();
  if Equals(this.m_data.itemType, gamedataItemType.Prt_Program) && !BNQuickhackDegradationUtils.IsActualQuickhackItem(this.m_data.itemTweakID) {
    inkWidgetRef.SetVisible(this.m_itemWeaponBarsContainer, false);
  };
}

@addMethod(CyberdeckTooltip)
private final func BNQHD_SuppressNonQuickhackBar() -> Void {
  let root: wref<inkCompoundWidget> = this.GetRootCompoundWidget();
  if !IsDefined(root) { return; };
  let section: wref<inkWidget> = root.GetWidgetByPathName(n"contentWrapper/contentFlexWrapper/categoriesWrapper/ICF_Condition");
  if IsDefined(section) { section.SetVisible(false); };
}
@wrapMethod(CyberdeckTooltip)
public func Show() -> Void {
  wrappedMethod();
  let itemTdbid: TweakDBID;
  let isResolved: Bool = false;
  if IsDefined(this.m_data) {
    itemTdbid = ItemID.GetTDBID(InventoryItemData.GetID(this.m_data.inventoryItemData));
    isResolved = true;
  } else if IsDefined(this.m_itemData) {
    itemTdbid = this.m_itemData.GetTweakDBID();
    isResolved = true;
  };
  if isResolved {
    let rec: ref<Item_Record> = TweakDBInterface.GetItemRecord(itemTdbid);
    if IsDefined(rec) && Equals(rec.ItemType().Type(), gamedataItemType.Prt_Program) && !BNQuickhackDegradationUtils.IsActualQuickhackItem(itemTdbid) {
      this.BNQHD_SuppressNonQuickhackBar();
    };
  };
}

