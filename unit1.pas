unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, MemDs, SQLDB, SQLDBLib, DB, SQLite3Conn, Forms, Controls,
  Graphics, Dialogs, StdCtrls, ActnList, Windows, CommCtrl, LMessages;

type
  TStaffHintWindow = class(THintWindow)
  protected
    procedure WndProc(var Message: TLMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowText(const AText: string; const ScreenPoint: TPoint);
    procedure HideText;
  end;

  { TForm1 }

  TForm1 = class(TForm)
    actFillCbb: TAction;
    alist: TActionList;
    cbb_ex: TComboBox;
    mds: TMemDataset;
    LibLoad: TSQLDBLibraryLoader;
    SqliteConn: TSQLite3Connection;
    qry: TSQLQuery;
    trans: TSQLTransaction;
    procedure actFillCbbExecute(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure ComboOpened(Sender: TObject);
    procedure ComboClosed(Sender: TObject);
    procedure ComboMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure ComboMouseLeave(Sender: TObject);
  private
    FListHandle: HWND;
    FItemHint: TStaffHintWindow;
    FHintItemIndex: Integer;
    FHintForList: Boolean;
    procedure AttachListWindow;
    procedure DetachListWindow;
    procedure HideStaffHint;
    procedure ShowStaffHint(ItemIndex: Integer; AFromList: Boolean);
    procedure HandleListMouseMove(ALParam: LPARAM);
    procedure ListWindowDestroyed(AHandle: HWND);
  public
    destructor Destroy; override;
  end;

var
  Form1: TForm1;

implementation

{$R *.lfm}

const
  CB_GETCOMBOBOXINFO_MSG = WM_USER - $029C;
  LB_ITEMFROMPOINT_MSG = LM_USER - $0257;
  STAFF_COMBO_SUBCLASS_ID = 1;

type
  TNativeComboBoxInfo = record
    cbSize: DWORD;
    rcItem: TRect;
    rcButton: TRect;
    stateButton: DWORD;
    hwndCombo: HWND;
    hwndItem: HWND;
    hwndList: HWND;
  end;

function ComboListSubclassProc(hWnd: HWND; uMsg: UINT; wParam: WPARAM;
  lParam: LPARAM; uIdSubclass: UINT_PTR; dwRefData: DWORD_PTR): LRESULT;
  stdcall; forward;

function GetComboListSubclassProc: SUBCLASSPROC;
begin
  Result := @ComboListSubclassProc;
end;

{ TStaffHintWindow }

constructor TStaffHintWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  AutoHide := False;
end;

procedure TStaffHintWindow.ShowText(const AText: string;
  const ScreenPoint: TPoint);
var
  HintBounds: TRect;
begin
  HintBounds := CalcHintRect(500, AText, nil);
  Inc(HintBounds.Left, ScreenPoint.X + 16);
  Inc(HintBounds.Right, ScreenPoint.X + 16);
  Inc(HintBounds.Top, ScreenPoint.Y + 18);
  Inc(HintBounds.Bottom, ScreenPoint.Y + 18);
  ActivateHint(HintBounds, AText);
end;

procedure TStaffHintWindow.HideText;
begin
  if Visible then
    Hide;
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
begin
  FListHandle := 0;
  FHintItemIndex := -1;
  FHintForList := False;
  FItemHint := TStaffHintWindow.Create(Self);

  qry.SQL.Text := 'SELECT ID, staff_name, group_name, staff_list FROM staff_group ORDER BY ID';

  with mds do
  begin
    FieldDefs.Add('ID',ftInteger);
    FieldDefs.Add('staff_name',ftString, 200);
    FieldDefs.Add('group_name',ftString, 200);
    FieldDefs.Add('staff_list',ftString,1000);

    Active:= False;
    CreateTable;
    Filtered:= False;
  end;

  with cbb_ex do
  begin
    Items.Clear;
    Style := csDropDownList;
    ShowHint := False;
    OnDropDown := @ComboOpened;
    OnCloseUp := @ComboClosed;
    OnMouseMove := @ComboMouseMove;
    OnMouseLeave := @ComboMouseLeave;
  end;
end;

destructor TForm1.Destroy;
begin
  DetachListWindow;
  inherited Destroy;
end;

procedure TForm1.ComboOpened(Sender: TObject);
begin
  HideStaffHint;
  AttachListWindow;
end;

procedure TForm1.ComboClosed(Sender: TObject);
begin
  DetachListWindow;
end;

procedure TForm1.ComboMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  ComboInfo: TNativeComboBoxInfo;
  ItemPoint: TPoint;
begin
  if cbb_ex.DroppedDown or (cbb_ex.ItemIndex < 0) then
  begin
    HideStaffHint;
    Exit;
  end;

  FillChar(ComboInfo, SizeOf(ComboInfo), 0);
  ComboInfo.cbSize := SizeOf(ComboInfo);
  if SendMessage(cbb_ex.Handle, CB_GETCOMBOBOXINFO_MSG, 0,
      LPARAM(@ComboInfo)) = 0 then
  begin
    HideStaffHint;
    Exit;
  end;

  ItemPoint.X := X;
  ItemPoint.Y := Y;
  if not PtInRect(ComboInfo.rcItem, ItemPoint) then
  begin
    HideStaffHint;
    Exit;
  end;

  ShowStaffHint(cbb_ex.ItemIndex, False);
end;

procedure TForm1.ComboMouseLeave(Sender: TObject);
begin
  HideStaffHint;
end;

procedure TForm1.AttachListWindow;
var
  ComboInfo: TNativeComboBoxInfo;
begin
  DetachListWindow;
  FillChar(ComboInfo, SizeOf(ComboInfo), 0);
  ComboInfo.cbSize := SizeOf(ComboInfo);
  if (SendMessage(cbb_ex.Handle, CB_GETCOMBOBOXINFO_MSG, 0,
      LPARAM(@ComboInfo)) = 0) or (ComboInfo.hwndList = 0) then
    Exit;

  FListHandle := ComboInfo.hwndList;
  if not SetWindowSubclass(FListHandle, GetComboListSubclassProc,
      STAFF_COMBO_SUBCLASS_ID, DWORD_PTR(PtrUInt(Self))) then
    FListHandle := 0;
end;

procedure TForm1.DetachListWindow;
begin
  HideStaffHint;
  if FListHandle <> 0 then
  begin
    RemoveWindowSubclass(FListHandle, GetComboListSubclassProc,
      STAFF_COMBO_SUBCLASS_ID);
    FListHandle := 0;
  end;
end;

procedure TForm1.HideStaffHint;
begin
  FHintItemIndex := -1;
  FHintForList := False;
  if Assigned(FItemHint) then
    FItemHint.HideText;
end;

procedure TForm1.ShowStaffHint(ItemIndex: Integer; AFromList: Boolean);
var
  StaffID: PtrInt;
  StaffList: string;
  ScreenPoint: TPoint;
begin
  if (ItemIndex < 0) or (ItemIndex >= cbb_ex.Items.Count) then
  begin
    HideStaffHint;
    Exit;
  end;

  if (ItemIndex = FHintItemIndex) and (AFromList = FHintForList) and
     FItemHint.Visible then
    Exit;

  StaffID := PtrInt(cbb_ex.Items.Objects[ItemIndex]);
  StaffList := '';
  if mds.Locate('ID', StaffID, []) then
    StaffList := mds.FieldByName('staff_list').AsString;

  if (StaffList = '') or not GetCursorPos(ScreenPoint) then
  begin
    HideStaffHint;
    Exit;
  end;

  FHintItemIndex := ItemIndex;
  FHintForList := AFromList;
  FItemHint.ShowText(StaffList, ScreenPoint);
end;

procedure TForm1.HandleListMouseMove(ALParam: LPARAM);
var
  ListPoint: TPoint;
  PackedPoint: LPARAM;
  HitResult: LRESULT;
  ItemIndex: Integer;
begin
  if FListHandle = 0 then
    Exit;

  ListPoint.X := SmallInt(Word(ALParam));
  ListPoint.Y := SmallInt(Word(ALParam shr 16));
  PackedPoint := LPARAM(Cardinal(Word(ListPoint.X)) or
    (Cardinal(Word(ListPoint.Y)) shl 16));
  HitResult := SendMessage(FListHandle, LB_ITEMFROMPOINT_MSG, 0, PackedPoint);

  if ((HitResult shr 16) and $FFFF) <> 0 then
  begin
    HideStaffHint;
    Exit;
  end;

  ItemIndex := HitResult and $FFFF;
  if (ItemIndex < 0) or (ItemIndex >= cbb_ex.Items.Count) then
  begin
    HideStaffHint;
    Exit;
  end;

  ShowStaffHint(ItemIndex, True);
end;

procedure TForm1.ListWindowDestroyed(AHandle: HWND);
begin
  if FListHandle = AHandle then
    FListHandle := 0;
  HideStaffHint;
end;

function ComboListSubclassProc(hWnd: HWND; uMsg: UINT; wParam: WPARAM;
  lParam: LPARAM; uIdSubclass: UINT_PTR; dwRefData: DWORD_PTR): LRESULT;
  stdcall;
var
  AForm: TForm1;
  TrackInfo: TTrackMouseEvent;
begin
  AForm := TForm1(Pointer(PtrUInt(dwRefData)));
  case uMsg of
    WM_MOUSEMOVE:
      if Assigned(AForm) then
      begin
        FillChar(TrackInfo, SizeOf(TrackInfo), 0);
        TrackInfo.cbSize := SizeOf(TrackInfo);
        TrackInfo.dwFlags := TME_LEAVE;
        TrackInfo.hwndTrack := hWnd;
        _TrackMouseEvent(@TrackInfo);
        AForm.HandleListMouseMove(lParam);
      end;
    WM_MOUSELEAVE:
      if Assigned(AForm) then
        AForm.HideStaffHint;
    WM_NCDESTROY:
      if Assigned(AForm) then
      begin
        AForm.ListWindowDestroyed(hWnd);
        RemoveWindowSubclass(hWnd, GetComboListSubclassProc,
          STAFF_COMBO_SUBCLASS_ID);
      end;
  end;
  Result := DefSubclassProc(hWnd, uMsg, wParam, lParam);
end;

procedure TForm1.actFillCbbExecute(Sender: TObject);
begin
  cbb_ex.Items.Clear;
  mds.First;
  while not mds.EOF do
  begin
    cbb_ex.Items.AddObject(
      mds.FieldByName('staff_name').AsString,
      TObject(PtrInt(mds.FieldByName('ID').AsInteger))
    );
    mds.Next;
  end;
end;

procedure TForm1.FormShow(Sender: TObject);
begin
  LibLoad.Enabled := True;
  SqliteConn.Connected := True;
  trans.Active := True;
  qry.Active:= True;
  qry.First;
  mds.Active:= True;

  while not qry.EOF do
  begin
    mds.AppendRecord([
      qry.Fields[0].AsInteger,
      qry.Fields[1].AsString,
      qry.Fields[2].AsString,
      qry.Fields[3].AsString
                    ]);
    qry.Next;
  end;
  actFillCbbExecute(Sender);
  cbb_ex.ItemIndex := 1;
end;

end.
