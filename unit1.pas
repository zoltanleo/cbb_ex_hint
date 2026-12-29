unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, MemDs, DB, Forms, Controls, Graphics, Dialogs, StdCtrls, ActnList, LCLType, LMessages, LazUTF8,
  LazFileUtils, LazLoggerBase, LazLogger, Types, ExtCtrls, ComCtrls, ColorBox;

type

  { TStaffHintWindow }

  TStaffHintWindow = class(THintWindow)
  private
    FGroupName: string; // Название группы, которое выводится в заголовке подсказки(Group name displayed in the hint heading)
    FMaxTextWidth: Integer; // Максимальная ширина текста, используемая при переносе строк(Maximum text width used when wrapping lines)
    FHintItemIndex: Integer; // Индекс пункта, чья подсказка сейчас показана; -1 означает, что активного пункта нет(Index of the item whose hint is shown; -1 means no active item)
    FHintTimer: TTimer; // Таймер задержки показа, используется только при IsUsed=True (Display-delay timer, used only when IsUsed=True)
    FIsUsed: Boolean; // Использовать ли таймер задержки (Whether to use the display-delay timer)
    FPendingSender: TComboBox; // Комбобокс, для пункта которого ожидается показ подсказки (Combo box whose item hint is waiting to be shown)
    FPendingItemIndex: Integer; // Индекс ожидающего пункта в Items комбобокса (Index of the pending item in the combo box Items)
    FPendingStaffList: string; // Список сотрудников, сохранённый до показа подсказки (Staff list saved until the hint is displayed)
    FPendingGroupName: string; // Название группы, сохранённое для ожидающей подсказки (Group name saved for the pending hint)
    FPendingFromDropDown: Boolean; // True, если запрос пришёл из открытого списка; состояние проверяется перед показом (True when requested from the open list; state is checked before display)
    FPendingRequestId: PtrInt; // Защищает от устаревших асинхронных запросов показа (Prevents stale asynchronous display requests)
    // Останавливает таймер, инвалидирует очередь и очищает ожидающий запрос (Stops the timer, invalidates queued calls, and clears the pending request)
    procedure CancelPendingHint(ItemIndex: Integer = -1);
    // Проверяет актуальность ожидающего пункта и показывает подсказку (Validates the pending item and displays its hint)
    procedure ProcessPendingHint;
    // Обрабатывает запрос, отложенный до завершения отрисовки элемента (Handles a request deferred until item drawing finishes)
    procedure PendingHintQueued(Data: PtrInt);
    // Обрабатывает таймер задержки показа (Handles the display-delay timer)
    procedure HintTimerElapsed(Sender: TObject);
    procedure SetIsUsed(AValue: Boolean);
    function GetHintInterval: Cardinal;
    procedure SetHintInterval(AValue: Cardinal);
    function GetHintBackgroundColor: TColor;
    function GetHintFontColor: TColor;
    procedure SetHintBackgroundColor(AValue: TColor);
    procedure SetHintFontColor(AValue: TColor);
  protected
    procedure Paint; override;
    procedure WndProc(var Message: TLMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    // Рассчитывает размеры, позицию и показывает окно с уже подготовленным текстом (Calculates the size and position, then displays the prepared hint text)
    procedure ShowText(const AText: string; const ScreenPoint: TPoint; MinWidth: Integer);
    // Сохраняет данные пункта и показывает подсказку сразу или после задержки (Stores item data and displays the hint immediately or after a delay)
    procedure ScheduleStaffHint(Sender: TComboBox; const StaffList, GroupName: string; ItemIndex: Integer = -1);
    // Немедленно проверяет и показывает подсказку для пункта (Validates and immediately displays an item's hint)
    procedure UpdateStaffHint(Sender: TComboBox; const StaffList, GroupName: string; ItemIndex: Integer = -1);
    // Отменяет ожидание, сбрасывает индекс пункта и скрывает окно (Cancels the pending request, resets the item index, and hides the window)
    procedure HideText;
    // Обработчик событий комбобокса, который скрывает подсказку через HideText (Combo box event handler that hides the hint through HideText)
    procedure HideStaffHint(Sender: TObject);
    // Отменяет только ожидающий запрос с указанным индексом пункта (Cancels only the pending request for the specified item index)
    procedure CancelPendingHintForItem(ItemIndex: Integer);
    // Формирует заголовок и список сотрудников, перенося строки в пределах заданной ширины (Builds the heading and staff list, wrapping lines within the configured width)
    function GetFormatTextHint(const StaffList: string): string;
    property HintBackgroundColor: TColor read GetHintBackgroundColor write SetHintBackgroundColor;
    property HintFontColor: TColor read GetHintFontColor write SetHintFontColor;
    property HintInterval: Cardinal read GetHintInterval write SetHintInterval;
    property IsUsed: Boolean read FIsUsed write SetIsUsed;
    property GroupName: string read FGroupName write FGroupName;
    property MaxTextWidth: Integer read FMaxTextWidth write FMaxTextWidth;
    property HintItemIndex: Integer read FHintItemIndex;
  end;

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
    ItemHint: TStaffHintWindow;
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

{ TStaffHintWindow }

constructor TStaffHintWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHintItemIndex := -1;
  FIsUsed := False;
  FPendingItemIndex := -1;
  FPendingRequestId := 0;
  FHintTimer := TTimer.Create(Self);
  FHintTimer.Enabled := False;
  FHintTimer.Interval := 500;
  FHintTimer.OnTimer := @HintTimerElapsed;
  AutoHide := False;
  ParentColor := False;
  Color := clInfoBk;
  Font.Color := clInfoText;
end;

function TStaffHintWindow.GetHintInterval: Cardinal;
begin
  Result := FHintTimer.Interval;
end;

procedure TStaffHintWindow.SetHintInterval(AValue: Cardinal);
begin
  if AValue < 1 then AValue := 1;

  FHintTimer.Interval := AValue;
end;

procedure TStaffHintWindow.SetIsUsed(AValue: Boolean);
begin
  if FIsUsed = AValue then Exit;

  FIsUsed := AValue;

  // Если отключили задержку во время ожидания, обработаем этот запрос сразу.
  // If the delay is disabled while a request is pending, process it immediately.
  if not FIsUsed and FHintTimer.Enabled then
  begin
    FHintTimer.Enabled := False;
    ProcessPendingHint;
  end;
end;

function TStaffHintWindow.GetHintFontColor: TColor;
begin
  Result := Font.Color;
end;

function TStaffHintWindow.GetHintBackgroundColor: TColor;
begin
  Result := Color;
end;

procedure TStaffHintWindow.SetHintBackgroundColor(AValue: TColor);
begin
  Color := AValue;
end;

procedure TStaffHintWindow.SetHintFontColor(AValue: TColor);
begin
  Font.Color := AValue;
end;

procedure TStaffHintWindow.ShowText(const AText: string; const ScreenPoint: TPoint; MinWidth: Integer);
type
  TMarkupTag = (mtBold, mtItalic, mtUnderline, mtStrikeOut);
  TMarkupTagStack = array of TMarkupTag;
var
  HintBounds: TRect;
  Lines: TStringList = nil;
  i: SizeInt = 0;
  MaxLineWidth: SizeInt = 0;
  HintWidth: SizeInt = 0;
  HintHeight: SizeInt = 0;
  LineCount: SizeInt = 0;

  function GetMarkupTag(const ATagText: string; out ATagKind: TMarkupTag; out AIsClosingTag: Boolean): Boolean;
  var
    NormalizedTag: string = '';
  begin
    NormalizedTag := LowerCase(ATagText);
    AIsClosingTag := False;

    if ((NormalizedTag = '<b>') or (NormalizedTag = '</b>')) then
    begin
      ATagKind := mtBold;
      AIsClosingTag := NormalizedTag = '</b>';
      Exit(True);
    end;
    if ((NormalizedTag = '<i>') or (NormalizedTag = '</i>')) then
    begin
      ATagKind := mtItalic;
      AIsClosingTag := NormalizedTag = '</i>';
      Exit(True);
    end;
    if ((NormalizedTag = '<u>') or (NormalizedTag = '</u>')) then
    begin
      ATagKind := mtUnderline;
      AIsClosingTag := NormalizedTag = '</u>';
      Exit(True);
    end;
    if ((NormalizedTag = '<s>') or (NormalizedTag = '</s>')) then
    begin
      ATagKind := mtStrikeOut;
      AIsClosingTag := NormalizedTag = '</s>';
      Exit(True);
    end;

    Result := False;
  end;

  function MeasureLineWidth(const ALine: string): Integer;
  var
    TextRun: string = '';
    TagText: string = '';
    TagStack: TMarkupTagStack;
    TagKind: TMarkupTag;
    IsClosingTag: Boolean;
    TagEnd: SizeInt = 0;
    StackCount: SizeInt = 0;
    BoldCount: SizeInt = 0;
    ItalicCount: SizeInt = 0;
    UnderlineCount: SizeInt = 0;
    StrikeOutCount: SizeInt = 0;
    TextIndex: SizeInt = 0;
    LineWidth: SizeInt = 0;
    BaseFontStyle: TFontStyles;
    CurrentFontStyle: TFontStyles;

    procedure MeasureRun;
    begin
      if (TextRun = '') then Exit;

      CurrentFontStyle := BaseFontStyle;
      if (BoldCount > 0) then Include(CurrentFontStyle, fsBold);
      if (ItalicCount > 0) then Include(CurrentFontStyle, fsItalic);
      if (UnderlineCount > 0) then Include(CurrentFontStyle, fsUnderline);
      if (StrikeOutCount > 0) then Include(CurrentFontStyle, fsStrikeOut);

      Canvas.Font.Style := CurrentFontStyle;
      Inc(LineWidth, Canvas.TextWidth(TextRun));
      TextRun := '';
    end;

  begin
    LineWidth := 0;
    TextRun := '';
    SetLength(TagStack, 0);
    StackCount := 0;
    BoldCount := 0;
    ItalicCount := 0;
    UnderlineCount := 0;
    StrikeOutCount := 0;
    BaseFontStyle := Font.Style;

    TextIndex := 1;
    while (TextIndex <= Length(ALine)) do
    begin
      if (ALine[TextIndex] = '<') then
      begin
        TagEnd := TextIndex + 1;
        while (TagEnd <= Length(ALine)) do
        begin
          if (ALine[TagEnd] = '>') then Break;
          Inc(TagEnd);
        end;

        if (TagEnd <= Length(ALine)) then
        begin
          TagText := Copy(ALine, TextIndex, TagEnd - TextIndex + 1);
          if GetMarkupTag(TagText, TagKind, IsClosingTag) then
          begin
            if not IsClosingTag then
            begin
              MeasureRun;
              SetLength(TagStack, StackCount + 1);
              TagStack[StackCount] := TagKind;
              Inc(StackCount);
              case TagKind of
                mtBold: Inc(BoldCount);
                mtItalic: Inc(ItalicCount);
                mtUnderline: Inc(UnderlineCount);
                mtStrikeOut: Inc(StrikeOutCount);
              end;
            end
            else if (StackCount > 0) and
              (TagStack[StackCount - 1] = TagKind) then
            begin
              MeasureRun;
              Dec(StackCount);
              SetLength(TagStack, StackCount);
              case TagKind of
                mtBold: Dec(BoldCount);
                mtItalic: Dec(ItalicCount);
                mtUnderline: Dec(UnderlineCount);
                mtStrikeOut: Dec(StrikeOutCount);
              end;
            end
            else
              TextRun := TextRun + TagText;

            TextIndex := TagEnd + 1;
            Continue;
          end;

          TextRun := TextRun + TagText;
          TextIndex := TagEnd + 1;
          Continue;
        end;
      end;

      TextRun := TextRun + ALine[TextIndex];
      Inc(TextIndex);
    end;

    MeasureRun;
    Result := LineWidth;
    Canvas.Font.Assign(Font);
  end;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := AText;
    Canvas.Font.Assign(Font);
    MaxLineWidth := 0;

    for i := 0 to Pred(Lines.Count) do
      MaxLineWidth := Max(MaxLineWidth, MeasureLineWidth(Lines[i]));

    //Текст рисуется с отступом в четыре пикселя от каждой стороны окна подсказки
    //Text is drawn four pixels from each side of the hint window

    HintWidth := Max(MinWidth, MaxLineWidth + 8);
    LineCount := 1;

    for i := 1 to Length(AText) do
      if AText[i] = #10 then Inc(LineCount);

    HintHeight := LineCount * Canvas.TextHeight('W') + 8;

    HintBounds := Rect(ScreenPoint.X + 16, ScreenPoint.Y + 18,
      ScreenPoint.X + 16 + HintWidth, ScreenPoint.Y + 18 + HintHeight);
    ActivateHint(HintBounds, AText);
  finally
    Lines.Free;
  end;
end;

procedure TStaffHintWindow.Paint;
type
  TMarkupTag = (mtBold, mtItalic, mtUnderline, mtStrikeOut);
  TMarkupTagStack = array of TMarkupTag;
var
  ContentRect: TRect;
  TextValue: string;
  TextRun: string;
  TagText: string;
  TagStack: TMarkupTagStack;
  TagKind: TMarkupTag;
  IsClosingTag: Boolean;
  TagEnd: Integer;
  StackCount: Integer;
  BoldCount: Integer;
  ItalicCount: Integer;
  UnderlineCount: Integer;
  StrikeOutCount: Integer;
  I: Integer;
  TextX: Integer;
  TextY: Integer;
  LineHeight: Integer;
  BaseFontStyle: TFontStyles;
  CurrentFontStyle: TFontStyles;

  procedure DrawRun;
  begin
    if TextRun = '' then
      Exit;

    CurrentFontStyle := BaseFontStyle;
    if BoldCount > 0 then
      Include(CurrentFontStyle, fsBold);
    if ItalicCount > 0 then
      Include(CurrentFontStyle, fsItalic);
    if UnderlineCount > 0 then
      Include(CurrentFontStyle, fsUnderline);
    if StrikeOutCount > 0 then
      Include(CurrentFontStyle, fsStrikeOut);

    Canvas.Font.Style := CurrentFontStyle;
    Canvas.TextOut(TextX, TextY, TextRun);
    Inc(TextX, Canvas.TextWidth(TextRun));
    TextRun := '';
  end;

  procedure StartNewLine;
  begin
    DrawRun;
    TextX := ContentRect.Left;
    Inc(TextY, LineHeight);
  end;

  function GetMarkupTag(const ATagText: string;
    out ATagKind: TMarkupTag; out AIsClosingTag: Boolean): Boolean;
  var
    NormalizedTag: string;
  begin
    NormalizedTag := LowerCase(ATagText);
    AIsClosingTag := False;

    if (NormalizedTag = '<b>') or (NormalizedTag = '</b>') then
    begin
      ATagKind := mtBold;
      AIsClosingTag := NormalizedTag = '</b>';
      Exit(True);
    end;

    if (NormalizedTag = '<i>') or (NormalizedTag = '</i>') then
    begin
      ATagKind := mtItalic;
      AIsClosingTag := NormalizedTag = '</i>';
      Exit(True);
    end;

    if (NormalizedTag = '<u>') or (NormalizedTag = '</u>') then
    begin
      ATagKind := mtUnderline;
      AIsClosingTag := NormalizedTag = '</u>';
      Exit(True);
    end;

    if (NormalizedTag = '<s>') or (NormalizedTag = '</s>') then
    begin
      ATagKind := mtStrikeOut;
      AIsClosingTag := NormalizedTag = '</s>';
      Exit(True);
    end;

    Result := False;
  end;

  procedure ChangeTagCount(ATagKind: TMarkupTag; ADelta: Integer);
  begin
    case ATagKind of
      mtBold:
        Inc(BoldCount, ADelta);
      mtItalic:
        Inc(ItalicCount, ADelta);
      mtUnderline:
        Inc(UnderlineCount, ADelta);
      mtStrikeOut:
        Inc(StrikeOutCount, ADelta);
    end;
  end;

begin
  if ControlCount > 0 then
  begin
    inherited Paint;
    Exit;
  end;

  // Сохраняем стандартный фон и рамку подсказки, затем заменяем её обычный текст
  // Keep the standard hint background and border, then replace its plain text
  inherited Paint;

  ContentRect := ClientRect;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ContentRect);
  Canvas.Brush.Style := bsClear;

  // Вся клиентская область использует цвет подсказки; рисуем ровную границу поверх подсветки выпуклого края, которая иначе может оставаться белой в некоторых темах.
  // The full client area uses the hint color; draw a uniform edge over the raised-edge highlight that can otherwise remain white on some themes.
  Canvas.Pen.Color := clGray;
  Canvas.Pen.Width := 1;
  Canvas.Rectangle(ContentRect);
  InflateRect(ContentRect, -4, -4);

  Canvas.Font.Assign(Font);
  BaseFontStyle := Canvas.Font.Style;

  TextValue := Caption;
  TextRun := '';
  SetLength(TagStack, 0);
  StackCount := 0;
  BoldCount := 0;
  ItalicCount := 0;
  UnderlineCount := 0;
  StrikeOutCount := 0;

  TextX := ContentRect.Left;
  TextY := ContentRect.Top;
  LineHeight := Canvas.TextHeight('W');
  if LineHeight < 1 then
    LineHeight := 1;

  I := 1;
  while (I <= Length(TextValue)) do
  begin
    if TextValue[I] = #13 then
    begin
      Inc(I);
      Continue;
    end;

    if TextValue[I] = #10 then
    begin
      StartNewLine;
      Inc(I);
      Continue;
    end;

    if TextValue[I] = '<' then
    begin
      TagEnd := I + 1;
      while (TagEnd <= Length(TextValue)) do
      begin
        if ((TextValue[TagEnd] = '>') or (TextValue[TagEnd] = #10)) then Break;
        Inc(TagEnd);
      end;

      if (TagEnd <= Length(TextValue)) then
      begin
        if (TextValue[TagEnd] = '>') then
        begin
          TagText := Copy(TextValue, I, TagEnd - I + 1);

          if GetMarkupTag(TagText, TagKind, IsClosingTag) then
          begin
            if not IsClosingTag then
            begin
              DrawRun;
              SetLength(TagStack, StackCount + 1);
              TagStack[StackCount] := TagKind;
              Inc(StackCount);
              ChangeTagCount(TagKind, 1);
            end
            else if (StackCount > 0) and
              (TagStack[StackCount - 1] = TagKind) then
            begin
              DrawRun;
              Dec(StackCount);
              ChangeTagCount(TagKind, -1);
              SetLength(TagStack, StackCount);
            end
            else
              TextRun := TextRun + TagText;
          end
          else
            TextRun := TextRun + TagText;

          I := TagEnd + 1;
          Continue;
        end;
      end;
    end;

    TextRun := TextRun + TextValue[I];
    Inc(I);
  end;

  DrawRun;
  Canvas.Font.Assign(Font);
end;

procedure TStaffHintWindow.HideText;
begin
  CancelPendingHint;
  FHintItemIndex := -1;
  if Visible then Hide;
end;

procedure TStaffHintWindow.HideStaffHint(Sender: TObject);
begin
  HideText;
end;

procedure TStaffHintWindow.CancelPendingHint(ItemIndex: Integer);
begin
  if (ItemIndex >= 0) and (ItemIndex <> FPendingItemIndex) then Exit;

  FHintTimer.Enabled := False;
  Inc(FPendingRequestId);
  FPendingSender := nil;
  FPendingItemIndex := -1;
  FPendingStaffList := '';
  FPendingGroupName := '';
  FPendingFromDropDown := False;
end;

procedure TStaffHintWindow.CancelPendingHintForItem(ItemIndex: Integer);
begin
  CancelPendingHint(ItemIndex);
end;

procedure TStaffHintWindow.ScheduleStaffHint(Sender: TComboBox;
  const StaffList, GroupName: string; ItemIndex: Integer);
var
  ResolvedItemIndex: SizeInt;
  FromDropDown: Boolean;
begin
  if not Assigned(Sender) then
  begin
    HideText;
    Exit;
  end;

  ResolvedItemIndex := ItemIndex;
  if ResolvedItemIndex < 0 then
    ResolvedItemIndex := Sender.ItemIndex;

  if (ResolvedItemIndex < 0) or (ResolvedItemIndex >= Sender.Items.Count) or
     (UTF8Trim(StaffList) = '') then
  begin
    HideText;
    Exit;
  end;

  FromDropDown := Sender.DroppedDown;

  if (ResolvedItemIndex = FHintItemIndex) and Visible and
     (FPendingSender = nil) then
    Exit;

  if (FPendingSender = Sender) and
     (FPendingItemIndex = ResolvedItemIndex) and
     (FPendingFromDropDown = FromDropDown) then
    Exit;

  CancelPendingHint;
  if Visible then
    HideText;

  FPendingSender := Sender;
  FPendingItemIndex := ResolvedItemIndex;
  FPendingStaffList := StaffList;
  FPendingGroupName := GroupName;
  FPendingFromDropDown := FromDropDown;

  if FIsUsed then
    FHintTimer.Enabled := True
  else if FromDropDown then
    Application.QueueAsyncCall(@PendingHintQueued, FPendingRequestId)
  else
    ProcessPendingHint;
end;

procedure TStaffHintWindow.ProcessPendingHint;
var
  PendingSender: TComboBox;
  PendingItemIndex: Integer;
  PendingStaffList: string;
  PendingGroupName: string;
  PendingFromDropDown: Boolean;
begin
  PendingSender := FPendingSender;
  PendingItemIndex := FPendingItemIndex;
  PendingStaffList := FPendingStaffList;
  PendingGroupName := FPendingGroupName;
  PendingFromDropDown := FPendingFromDropDown;
  CancelPendingHint;

  if not Assigned(PendingSender) then Exit;
  if PendingFromDropDown <> PendingSender.DroppedDown then Exit;
  if (PendingItemIndex < 0) or (PendingItemIndex >= PendingSender.Items.Count) then Exit;
  if not PendingFromDropDown and (PendingSender.ItemIndex <> PendingItemIndex) then Exit;

  UpdateStaffHint(PendingSender, PendingStaffList, PendingGroupName, PendingItemIndex);
end;

procedure TStaffHintWindow.PendingHintQueued(Data: PtrInt);
begin
  if Data <> FPendingRequestId then Exit;
  if not Assigned(FPendingSender) then Exit;

  // Режим мог переключиться на задержку до обработки очереди.
  // The mode may have changed to delayed before the queued callback runs.
  if FIsUsed then
  begin
    if not FHintTimer.Enabled then
      FHintTimer.Enabled := True;
    Exit;
  end;

  ProcessPendingHint;
end;

procedure TStaffHintWindow.HintTimerElapsed(Sender: TObject);
begin
  // Если режим уже переключили, не ждём очередного события таймера.
  // If the mode has already changed, do not wait for another timer event.
  ProcessPendingHint;
end;

procedure TStaffHintWindow.UpdateStaffHint(Sender: TComboBox;
  const StaffList, GroupName: string; ItemIndex: Integer);
var
  ResolvedItemIndex: SizeInt = 0;
  FormattedStaffList: string = '';
  ScreenPoint: TPoint;
begin
  if not Assigned(Sender) then
  begin
    HideText;
    Exit;
  end;

  ResolvedItemIndex := ItemIndex;
  if (ResolvedItemIndex < 0) then ResolvedItemIndex := Sender.ItemIndex;

  if (ResolvedItemIndex < 0) or (ResolvedItemIndex >= Sender.Items.Count) then
  begin
    HideText;
    Exit;
  end;

  if UTF8Trim(StaffList) = '' then
  begin
    HideText;
    Exit;
  end;

  if (ResolvedItemIndex = FHintItemIndex) and Visible then
    Exit;

  Self.GroupName := GroupName;
  MaxTextWidth := Sender.Width;
  FormattedStaffList := GetFormatTextHint(UTF8Trim(StaffList));

  ScreenPoint := Mouse.CursorPos;
  FHintItemIndex := ResolvedItemIndex;
  ShowText(FormattedStaffList, ScreenPoint, Sender.Width);
end;

procedure TStaffHintWindow.WndProc(var Message: TLMessage);
begin
  if Message.Msg = LM_NCHITTEST then
    Message.Result := HTTRANSPARENT
  else
    inherited WndProc(Message);
end;

{ TForm1 }

procedure TForm1.FormCreate(Sender: TObject);
const
  cnt = 4;
var
  i: SizeInt = 0;
begin
  ItemHint := TStaffHintWindow.Create(Self);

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
    //Style := csOwnerDrawEditableFixed;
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
      Style := csOwnerDrawEditableFixed;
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

function TStaffHintWindow.GetFormatTextHint(const StaffList: string): string;
var
  Indent: string;
  IndentWidth: Integer;
  AvailableTextWidth: Integer;
  LineStart: SizeInt;
  DelimiterPos: SizeInt;
  StaffLine: string;

  procedure AppendWrappedText(const AText, FirstPrefix, ContinuationPrefix, OpenTag, CloseTag: string);
  var
    Remaining: string = '';
    Chunk: string = '';
    CurrentPrefix: string = '';
    AvailableWidth: SizeInt = 0;
    CharCount: SizeInt = 0;
    FitCount: SizeInt = 0;
    BreakAt: SizeInt = 0;
    i: SizeInt = 0;
  begin
    Remaining := AText;
    CurrentPrefix := FirstPrefix;

    if (Remaining = '') then
    begin
      Result := Result + CurrentPrefix + LineEnding;
      Exit;
    end;

    while (Remaining <> '') do
    begin
      AvailableWidth := AvailableTextWidth - Canvas.TextWidth(CurrentPrefix);
      if (AvailableWidth < 1) then AvailableWidth := 1;

      CharCount := UTF8Length(Remaining);
      FitCount := 0;
      for i := 1 to CharCount do
      begin
        if (Canvas.TextWidth(UTF8Copy(Remaining, 1, i)) > AvailableWidth) then Break;
        FitCount := i;
      end;
      if (FitCount = 0) then FitCount := 1;

      //По возможности переносим строку по пробелу, чтобы слова не разрывались
      //When possible, wrap at a space so words stay intact
      if (FitCount < CharCount) then
      begin
        BreakAt := 0;
        for i := 1 to FitCount do
          if (UTF8Copy(Remaining, i, 1) = ' ') then BreakAt := i;
        if (BreakAt > 1) then FitCount := (BreakAt - 1);
      end;

      Chunk := UTF8Copy(Remaining, 1, FitCount);
      Result := Result + CurrentPrefix + OpenTag + Chunk + CloseTag + LineEnding;
      Remaining := UTF8Copy(Remaining, FitCount + 1, CharCount - FitCount);
      Remaining := TrimLeft(Remaining);
      CurrentPrefix := ContinuationPrefix;
    end;
  end;
begin
  Indent := '';
  IndentWidth := Canvas.TextWidth('WW');
  while (Canvas.TextWidth(Indent) < IndentWidth) do
    Indent := Indent + ' ';

  AvailableTextWidth := MaxTextWidth - Canvas.TextWidth('WW');
  if (AvailableTextWidth < 1) then AvailableTextWidth := 1;

  Result := '';
  AppendWrappedText(GroupName + ':', Indent, Indent,
    '<b><u>', '</u></b>');
  Result := Result + LineEnding;

  LineStart := 1;
  while True do
  begin
    DelimiterPos := Pos('~', Copy(StaffList, LineStart, Length(StaffList)));
    if (DelimiterPos = 0) then
    begin
      StaffLine := Copy(StaffList, LineStart, Length(StaffList));
      if (UTF8Trim(StaffLine) <> '') then
        AppendWrappedText(StaffLine, Indent + '- ', Indent + '  ', '<i>', '</i>');
      Break;
    end;

    Inc(DelimiterPos, LineStart - 1);
    StaffLine := Copy(StaffList, LineStart, DelimiterPos - LineStart);
    if (UTF8Trim(StaffLine) <> '') then
      AppendWrappedText(StaffLine, Indent + '- ', Indent + '  ', '<i>', '</i>');
    LineStart := DelimiterPos + 1;
  end;

  //Каждая строка содержимого уже заканчивается символом перевода строки; добавим ещё один LineEnding, чтобы после последней записи было две пустые строки
  //Every content line already ends in a line break; add one more for two empty lines after the final entry.
  Result := Result + LineEnding;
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
