
module BetterNetrunning.Degradation

import BetterNetrunning.Core.*
import BetterNetrunning.Logging.*
import WeaponConditioning.*

@wrapMethod(AGenericTooltipController)
public func Show() -> Void {
  wrappedMethod();
  let programCtrl: ref<ProgramTooltipController> = this as ProgramTooltipController;
  if IsDefined(programCtrl) {
    programCtrl.BNQHD_HandleUpdate(null);
  };
}

@addField(ProgramTooltipController)
private let m_bnQhdBarContainer: ref<inkCanvas>;
@addField(ProgramTooltipController)
private let m_bnQhdBarBackground: ref<inkImage>;
@addField(ProgramTooltipController)
private let m_bnQhdBarFilled: ref<inkRectangle>;
@addField(ProgramTooltipController)
private let m_bnQhdBarTitle: ref<inkText>;
@addField(ProgramTooltipController)
private let m_bnQhdBarPercentage: ref<inkText>;

@wrapMethod(ProgramTooltipController)
public func SetData(tooltipData: ref<ATooltipData>) -> Void {
  wrappedMethod(tooltipData);
  this.BNQHD_HandleUpdate(tooltipData);
}

@addMethod(ProgramTooltipController)
public final func BNQHD_HandleUpdate(tooltipData: ref<ATooltipData>) -> Void {
  let itemID: ItemID;
  if IsDefined(tooltipData) {
    let wrappedData: ref<UIInventoryItemTooltipWrapper> = tooltipData as UIInventoryItemTooltipWrapper;
    if IsDefined(wrappedData) {
      itemID = wrappedData.m_data.GetID();
    } else {
      let invData: ref<InventoryTooltipData> = tooltipData as InventoryTooltipData;
      if IsDefined(invData) {
        itemID = invData.itemID;
      };
    };
  } else {
    if IsDefined(this.m_itemData) {
      itemID = this.m_itemData.GetID();
    } else if ItemID.IsValid(this.m_data.itemID) {
      itemID = this.m_data.itemID;
    };
  };

  let patchProgress: Float = this.BNQHD_GetPatchProgress(itemID);
  if patchProgress < 0.0 {
    if IsDefined(this.m_bnQhdBarContainer) { this.m_bnQhdBarContainer.SetVisible(false); };
    return;
  };

  if !IsDefined(this.m_bnQhdBarContainer) {
    this.BNQHD_BuildBar();
  };
  if !IsDefined(this.m_bnQhdBarContainer) { return; };

  let fraction: Float = ClampF(patchProgress / 100.0, 0.0, 1.0);
  this.m_bnQhdBarFilled.SetScale(new Vector2(fraction, 1.0));
  this.m_bnQhdBarFilled.SetTintColor(this.BNQHD_GetBarColor(fraction));
  this.m_bnQhdBarPercentage.SetText(ToString(RoundF(patchProgress)) + "%");
  this.m_bnQhdBarContainer.SetVisible(true);
}

@addMethod(ProgramTooltipController)
private final func BNQHD_BuildBar() -> Void {
  let detailsWrapper: ref<inkVerticalPanel> = this.GetWidget(n"inkVerticalPanelWidget9/inkVerticalPanelWidget12/details") as inkVerticalPanel;
  if !IsDefined(detailsWrapper) { return; };
  let widthRef: ref<inkWidget> = this.GetWidget(n"inkVerticalPanelWidget9/width");
  let barWidth: Float = IsDefined(widthRef) ? widthRef.GetWidth() - 55.0 : 400.0;

  let textColor: HDRColor = new HDRColor(0.687, 0.687, 0.687, 1.0);

  this.m_bnQhdBarContainer = new inkCanvas();
  this.m_bnQhdBarContainer.SetSize(new Vector2(barWidth, 40.0));
  this.m_bnQhdBarContainer.Reparent(detailsWrapper, 0);

  this.m_bnQhdBarTitle = new inkText();
  this.m_bnQhdBarTitle.SetFontFamily("base\\gameplay\\gui\\fonts\\raj\\raj.inkfontfamily");
  this.m_bnQhdBarTitle.SetFontSize(30);
  this.m_bnQhdBarTitle.SetTintColor(textColor);
  this.m_bnQhdBarTitle.SetText(GetLocalizedTextByKey(n"Better-Netrunning-Degradation-ConditionPrefix"));
  this.m_bnQhdBarTitle.SetMargin(new inkMargin(0.0, 10.0, 0.0, 0.0));
  this.m_bnQhdBarTitle.Reparent(this.m_bnQhdBarContainer);

  this.m_bnQhdBarBackground = new inkImage();
  this.m_bnQhdBarBackground.SetAtlasResource(ResRef.FromString("base\\gameplay\\gui\\fullscreen\\common\\fullscreen_elements.inkatlas"));
  this.m_bnQhdBarBackground.SetTexturePart(n"stats_meter");
  this.m_bnQhdBarBackground.SetOpacity(0.4);
  this.m_bnQhdBarBackground.SetBrushTileType(inkBrushTileType.Horizontal);
  this.m_bnQhdBarBackground.SetSize(new Vector2(barWidth, 6.0));
  this.m_bnQhdBarBackground.SetMargin(new inkMargin(0.0, 40.0, 0.0, 0.0));
  this.m_bnQhdBarBackground.Reparent(this.m_bnQhdBarContainer);

  this.m_bnQhdBarFilled = new inkRectangle();
  this.m_bnQhdBarFilled.SetSize(new Vector2(barWidth, 6.0));
  this.m_bnQhdBarFilled.SetOpacity(0.9);
  this.m_bnQhdBarFilled.SetRenderTransformPivot(new Vector2(0.0, 0.0));
  this.m_bnQhdBarFilled.SetMargin(new inkMargin(0.0, 40.0, 0.0, 0.0));
  this.m_bnQhdBarFilled.Reparent(this.m_bnQhdBarContainer);

  this.m_bnQhdBarPercentage = new inkText();
  this.m_bnQhdBarPercentage.SetFontFamily("base\\gameplay\\gui\\fonts\\raj\\raj.inkfontfamily");
  this.m_bnQhdBarPercentage.SetFontSize(30);
  this.m_bnQhdBarPercentage.SetTintColor(textColor);
  this.m_bnQhdBarPercentage.SetAnchor(inkEAnchor.TopRight);
  this.m_bnQhdBarPercentage.SetMargin(new inkMargin(0.0, 10.0, 50.0, 0.0));
  this.m_bnQhdBarPercentage.Reparent(this.m_bnQhdBarContainer);
}

@addMethod(ProgramTooltipController)
private final func BNQHD_GetBarColor(fraction: Float) -> HDRColor {
  let good: HDRColor = new HDRColor(0.1137, 0.9294, 0.5137, 1.0);
  let bad: HDRColor = new HDRColor(1.3698, 0.3437, 0.3049, 1.0);
  return new HDRColor(
    fraction * bad.Red + (1.0 - fraction) * good.Red,
    fraction * bad.Green + (1.0 - fraction) * good.Green,
    fraction * bad.Blue + (1.0 - fraction) * good.Blue,
    1.0
  );
}

@addMethod(ProgramTooltipController)
private final func BNQHD_GetPatchProgress(itemID: ItemID) -> Float {
  if !ItemID.IsValid(itemID) { return -1.0; };
  let tdbid: TweakDBID = ItemID.GetTDBID(itemID);
  let itemRecord: ref<Item_Record> = TweakDBInterface.GetItemRecord(tdbid);
  if !IsDefined(itemRecord) { return -1.0; };

  let partType: gamedataItemType = itemRecord.ItemType().Type();
  if NotEquals(partType, gamedataItemType.Prt_Program) {
    return -1.0;
  };
  let actions: array<wref<ObjectAction_Record>>;
  itemRecord.ObjectActions(actions);
  let isQuickhack: Bool = false;
  let ai: Int32 = 0;
  while ai < ArraySize(actions) {
    let action: wref<ObjectAction_Record> = actions[ai];
    if IsDefined(action) {
      let actionTypeRec: ref<ObjectActionType_Record> = action.ObjectActionType();
      if IsDefined(actionTypeRec) {
        let aType: gamedataObjectActionType = actionTypeRec.Type();
        if Equals(aType, gamedataObjectActionType.DeviceQuickHack)
            || Equals(aType, gamedataObjectActionType.PuppetQuickHack)
            || Equals(aType, gamedataObjectActionType.VehicleQuickHack) {
          isQuickhack = true;
        };
      };
    };
    ai += 1;
  };
  if !isQuickhack { return -1.0; };

  let rank: Int32 = BNQuickhackDegradationUtils.GetRankForItem(tdbid);
  if rank < 0 { return -1.0; };

  let gi: GameInstance = GetGameInstance();

  let statsSystem: ref<StatsSystem> = GameInstance.GetStatsSystem(gi);
  let condition: Float = GetCondition(statsSystem, Cast<StatsObjectID>(itemID));
  return 100.0 - condition;
}
