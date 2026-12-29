unit CbbExDemo;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, MemDs, DB, Forms, Controls, Graphics, Dialogs, StdCtrls, ActnList, LCLType, LazUTF8,
  LazFileUtils, LazLoggerBase, Types, ComCtrls, ColorBox, CbbHintWindow;

type

  { TForm1 }

  TForm1 = class(TForm)
    actFillCbb: TAction;
    actCbb_1_Opened: TAction;
    actCbb_1_Closed: TAction;
    ActCheckHintOptions: TAction;
    alist: TActionList;
    cbb_1: TComboBox;
    cbb_3: TComboBox;
    chbUseHintTimer: TCheckBox;
    clbHintFontColor: TColorBox;
    clbHintBackgroundColor: TColorBox;
    Label1: TLabel;
    Label2: TLabel;
    lblTimerInterval: TLabel;
    mds: TMemDataset;
    oDlg: TOpenDialog;
    trbTimerInterval: TTrackBar;
    procedure actCbb_1_ClosedExecute(Sender: TObject);
    procedure ActCheckHintOptionsExecute(Sender: TObject);
    procedure actFillCbbExecute(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    FCbbWasDroppedDownOnMouseDown: Boolean;//был ли открыт выпадающий список при нажатии ЛКМ(was the dropdown list open when LMB was pressed)
    procedure RefreshStaffHint(Sender: TComboBox; ItemIndex: Integer = -1);
    procedure RefreshHintedHintAfterWheel(Data: PtrInt);
    procedure HintedCbbMouseMove(Sender: TObject; Shift: TShiftState; X,Y: Integer);
    procedure HintedCbbMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
    procedure HintedCbbMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure HintedCbbDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure HintedCbbMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure HintedCbbChange(Sender: TObject);
    procedure Cbb3UpdateHint(Sender: TObject);
  public
    ItemHint: TCbbHintWindow;
    //был ли открыт выпадающий список при нажатии ЛКМ(was the dropdown list open when LMB was pressed)
    property CbbWasDroppedDownOnMouseDown: Boolean read FCbbWasDroppedDownOnMouseDown;
  end;

var
  Form1: TForm1;
  LogDir: String = '';

implementation

{$R *.lfm}

// запись в лог с временной меткой
// write to the log with a timestamp
procedure Log(aCustomMsg: String = 'not specified');
begin
  DebugLn('========' +
    FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + '========' + LineEnding +
    aCustomMsg + LineEnding
    );
end;

{ TForm1 }

procedure TForm1.FormCreate(Sender: TObject);
const
  cnt = 4;
var
  i: SizeInt = 0;
begin
  ItemHint := TCbbHintWindow.Create(Self);

  oDlg.Filter := 'TMemDataset (*.dat)|*.dat';

  {1}
  FCbbWasDroppedDownOnMouseDown := False;
  //Log('TForm1.FormCreate: initialization CbbWasDroppedDownOnMouseDown {1}' + LineEnding +
  //    Format('CbbWasDroppedDownOnMouseDown = %s', [BoolToStr(CbbWasDroppedDownOnMouseDown,True)]));

  with mds do
  begin
    FieldDefs.Add('ID',ftInteger);
    FieldDefs.Add('staff_name',ftString, 200);
    FieldDefs.Add('group_name',ftString, 200);
    FieldDefs.Add('staff_list',ftString,1000);

    Filtered:= False;
    FileName := '';
  end;

  with cbb_1 do
  begin
    Items.Clear;
    // GTK позиционирует список не ниже поля для editable combo (GTK does not position the list below the field for an editable combo)
    // Owner-draw сохраняет пользовательскую отрисовку, ReadOnly запрещает ввод(Owner-draw preserves the custom drawing; ReadOnly forbids input)
    {$IFDEF MSWINDOWS}
    Style := csOwnerDrawFixed;
    {$ELSE}
      {$IFDEF LINUX}
        {$IF DEFINED(LCLGtk2) or DEFINED(LCLGtk3) or DEFINED(LCLGtk4)}
        Style := csOwnerDrawEditableFixed;
        {$ENDIF}
        {$IF DEFINED(LCLQt) or DEFINED(LCLQt5) or DEFINED(LCLQt6)}
        Style := csOwnerDrawFixed;
        {$ENDIF}
      {$ENDIF}

      {$IFDEF DARWIN}
      Style := csOwnerDrawFixed;
      {$ENDIF}
    {$ENDIF}

    ReadOnly := True;
    ShowHint := False;
    AutoSelect := False;
    OnDropDown := @ItemHint.HideStaffHint;
    OnCloseUp := @ItemHint.HideStaffHint;
    OnMouseMove := @HintedCbbMouseMove;
    OnMouseLeave := @ItemHint.HideStaffHint;
    OnMouseWheel := @HintedCbbMouseWheel;
    OnDrawItem := @HintedCbbDrawItem;
    OnMouseDown := @HintedCbbMouseDown;
    OnMouseUp := @HintedCbbMouseUp;
    //OnChange := @HintedCbbChange;
  end;

  with cbb_3 do
  begin
    Items.Clear;
    for i := 0 to Cnt do Items.Add(Format('Cbb_3: Item #%d',[i + 1]));
    ItemIndex := 0;
    Style := csDropDownList;
    ShowHint := True;
    OnMouseEnter := @Cbb3UpdateHint;
    OnSelect := @Cbb3UpdateHint;
    //Cbb3UpdateHint(cbb_3);
  end;

  chbUseHintTimer.OnChange:= @ActCheckHintOptionsExecute;

  with trbTimerInterval do
  begin
    Min := 50;
    Max := 1000;
    Frequency := 50;
    Position := 100;
    LineSize := 50;
    PageSize := 100;
    OnChange := @ActCheckHintOptionsExecute;
  end;

  with clbHintFontColor do
  begin
    Selected := ItemHint.HintFontColor;
    OnChange := @ActCheckHintOptionsExecute;
  end;

  with clbHintBackgroundColor do
  begin
    Selected := ItemHint.HintBackgroundColor;
    OnChange := @ActCheckHintOptionsExecute;
  end;
end;

procedure TForm1.RefreshHintedHintAfterWheel(Data: PtrInt);
var
  Sender: TComboBox = nil;
begin
  Sender := TComboBox(Pointer(Data));

  if not Assigned(Sender) then
  begin
    ItemHint.HideText;
    Exit;
  end;

  RefreshStaffHint(Sender);
end;

procedure TForm1.HintedCbbMouseMove(Sender: TObject; Shift: TShiftState; X,Y: Integer);
var
  cbb: TComboBox = nil;
begin
  if not (Sender is TComboBox) then Exit;

  cbb := TComboBox(Sender);

  if cbb.DroppedDown or (cbb.ItemIndex < 0) then
  begin
    ItemHint.HideText;
    Exit;
  end;

  RefreshStaffHint(cbb);
end;

procedure TForm1.HintedCbbMouseWheel(Sender: TObject; Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
var
  cbb: TComboBox = nil;
begin
  //Сохраняем штатную обработку колёсика мыши в комбобоксе. ItemIndex читаем после её завершения
  //Keep the combo's native wheel handling. Read ItemIndex after it completes
  Handled := False;

  if not (Sender is TComboBox) then Exit;

  cbb := TComboBox(Sender);
  Application.QueueAsyncCall(@RefreshHintedHintAfterWheel, PtrInt(cbb));
end;

procedure TForm1.HintedCbbMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  cbb: TComboBox = nil;
begin
  if not (Sender is TComboBox) then Exit;

  cbb := TComboBox(Sender);

  if (Button <> mbLeft) then Exit;

  if not FCbbWasDroppedDownOnMouseDown and not cbb.DroppedDown then
    cbb.DroppedDown := True;

  FCbbWasDroppedDownOnMouseDown := cbb.DroppedDown;
end;

procedure TForm1.HintedCbbDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
var
  Cbb: TComboBox = nil;
  Canv: TCanvas;
  ItemText: string = '';
  TextY: SizeInt = 0;
  IsDropListItem: Boolean = False;
  IsHighlighted: Boolean = False;
begin
  if not (Control is TComboBox) then Exit;
  Cbb := TComboBox(Control);

  if ((Index < 0) or (Index >= Cbb.Items.Count)) then Exit;

  Canv := Cbb.Canvas;
  ItemText := Cbb.Items[Index];
  Canv.Font.Assign(Cbb.Font);

  //Отделяем строку выпадающего списка от поля выбранного значения
  //Separate the dropdown list row from the selected value field
  IsDropListItem := Cbb.DroppedDown and not (odComboBoxEdit in State);
  IsHighlighted := IsDropListItem and (odSelected in State);

  //Свернутый ComboBox и обычные строки получают обычные цвета
  //The collapsed ComboBox and regular rows use standard colors
  Canv.Brush.Color := Cbb.Color;
  Canv.Font.Color := Cbb.Font.Color;

  //В раскрытом списке выделяем текущую подсвеченную строку
  //When the list is expanded, highlight the current row
  if IsHighlighted then
  begin
    Canv.Brush.Color := clHighlight;
    Canv.Font.Color := clHighlightText;
  end;

  Canv.FillRect(ARect);
  TextY := ARect.Top + ((ARect.Bottom - ARect.Top) - Canv.TextHeight(ItemText)) div 2;
  Canv.TextRect(ARect, ARect.Left + 2, TextY, ItemText);

  //Показываем подсказку для подсвеченной строки выпадающего списка
  //Show a tooltip for the highlighted dropdown list row
  if IsDropListItem then
  begin
    if IsHighlighted then
    begin
      //Не перечитываем данные при повторной отрисовке той же строки
      //Don't reread data when repainting the same row
      if Assigned(ItemHint) then
        if (not ItemHint.Visible or (ItemHint.HintItemIndex <> Index)) then
          RefreshStaffHint(Cbb, Index);
    end
    else if Assigned(ItemHint) then
    begin
      if (Index = ItemHint.HintItemIndex) then
        ItemHint.HideText
      else
        ItemHint.CancelPendingHintForItem(Index);
    end;
  end;
end;

procedure TForm1.HintedCbbMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  cbb: TComboBox = nil;
begin
  if not (Sender is TComboBox) then Exit;

  cbb := TComboBox(Sender);

  if (Button = mbLeft) then
    FCbbWasDroppedDownOnMouseDown := cbb.DroppedDown;
end;

procedure TForm1.HintedCbbChange(Sender: TObject);
var
  Cbb: TComboBox;
begin
  if not (Sender is TComboBox) then Exit;

  Cbb := TComboBox(Sender);

  //В открытом списке подсказкой управляет отрисовка выделенной строки. Обновляем её здесь только при смене выбранного пункта в закрытом списке
  //In the open list, the tooltip is handled by rendering the highlighted row. We update it here only when the selected item changes in the closed list.
  if Cbb.DroppedDown or not Cbb.Focused then Exit;

  RefreshStaffHint(Cbb);
end;

procedure TForm1.Cbb3UpdateHint(Sender: TObject);
var
  Combo: TComboBox;
begin
  if not (Sender is TComboBox) then Exit;

  Combo := TComboBox(Sender);

  if (Combo.ItemIndex >= 0) and (Combo.ItemIndex < Combo.Items.Count) then
    Combo.Hint := Combo.Items[Combo.ItemIndex]
  else
    Combo.Hint := '';
end;

procedure TForm1.RefreshStaffHint(Sender: TComboBox; ItemIndex: Integer);
var
  StaffID: PtrInt;
  StaffList: string;
  GroupName: string;
begin
  if Assigned(Sender) and (ItemIndex < 0) then ItemIndex := Sender.ItemIndex;

  if not Assigned(Sender) or (ItemIndex < 0) or (ItemIndex >= Sender.Items.Count) then
  begin
    ItemHint.HideText;
    Exit;
  end;

  StaffID := PtrInt(Sender.Items.Objects[ItemIndex]);
  StaffList := '';
  GroupName := '';

  if mds.Locate('ID', StaffID, []) then
  begin
    StaffList := UTF8Trim(mds.FieldByName('staff_list').AsString);
    GroupName := mds.FieldByName('group_name').AsString;
  end;

  ItemHint.ScheduleStaffHint(Sender, StaffList, GroupName, ItemIndex);
end;

procedure TForm1.actFillCbbExecute(Sender: TObject);
begin
  ItemHint.HideText;
  cbb_1.Items.Clear;
  mds.First;
  while not mds.EOF do
  begin
    cbb_1.Items.AddObject(
      mds.FieldByName('staff_name').AsString,
      TObject(PtrInt(mds.FieldByName('ID').AsInteger))
    );
    mds.Next;
  end;
end;

procedure TForm1.actCbb_1_ClosedExecute(Sender: TObject);
begin
  ItemHint.HideText;
end;

procedure TForm1.ActCheckHintOptionsExecute(Sender: TObject);
begin
  ItemHint.IsUsed:= chbUseHintTimer.Checked;
  trbTimerInterval.Enabled := chbUseHintTimer.Checked;
  lblTimerInterval.Enabled := chbUseHintTimer.Checked;
  ItemHint.HintInterval := trbTimerInterval.Position;
  lblTimerInterval.Caption := Format('Timer interval: %d ms',[trbTimerInterval.Position]);
  ItemHint.HintFontColor := clbHintFontColor.Selected;
  ItemHint.HintBackgroundColor := clbHintBackgroundColor.Selected;
end;

procedure TForm1.FormShow(Sender: TObject);
const
  fn = 'cbb_ex_data.dat';
var
  FullFN: String = '';
begin
  ActCheckHintOptionsExecute(Sender);
  mds.Active:= False;

  if (mds.FileName = '') then
  begin
    {$IFDEF DARWIN}
    FullFN:= CleanAndExpandDirectory(ExtractFilePath(Application.ExeName) + '../../../') + fn;
    {$ELSE}
    FullFN:= ExtractFilePath(Application.ExeName) + fn;
    {$ENDIF}

    if not FileExistsUTF8(FullFN) then
    begin
      if oDlg.Execute then mds.FileName := oDlg.FileName
      else Exit;
    end else mds.FileName := FullFN;
  end;

  mds.CreateTable;
  mds.Active:= True;

  actFillCbbExecute(Sender);
  cbb_1.ItemIndex := 0;
  Cbb3UpdateHint(cbb_3);
end;

  //Раскомментировать этот кусок кода, чтобы писать в лог-файл
  //Uncomment this code block to write to the log file
{
  initialization
    {$IFDEF DARWIN}
      LogDir:= GetUserDir + 'Library/Logs/';
      if ForceDirectoriesUTF8(LogDir) then
        DebugLogger.LogName := LogDir + ExtractFileNameOnly(Application.ExeName) + '.log';
    {$ELSE}
      DebugLogger.LogName := ExtractFileNameOnly(Application.ExeName) + '.log';
    {$ENDIF}

    if (DebugLogger.LogName <> '') then
    begin
      if FileExistsUTF8(DebugLogger.LogName) and not DeleteFileUTF8(DebugLogger.LogName) then
        raise Exception.CreateFmt('Could not delete the old log: %s', [DebugLogger.LogName]);
    end;
}

end.
