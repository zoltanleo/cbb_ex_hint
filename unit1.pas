unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, MemDs, SQLDB, SQLDBLib, DB, SQLite3Conn, Forms, Controls,
  Graphics, Dialogs, StdCtrls, ActnList, ExtCtrls, Windows;

type

  { TForm1 }

  TForm1 = class(TForm)
    actFillCbb: TAction;
    ActCbbChange: TAction;
    alist: TActionList;
    cbb_ex: TComboBox;
    mds: TMemDataset;
    LibLoad: TSQLDBLibraryLoader;
    SqliteConn: TSQLite3Connection;
    qry: TSQLQuery;
    trans: TSQLTransaction;
    procedure ActCbbChangeExecute(Sender: TObject);
    procedure actFillCbbExecute(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    FComboHintTimer: TTimer;
    FItemHint: THintWindow;
    FHintItemIndex: Integer;
    procedure ComboDropDown(Sender: TObject);
    procedure ComboCloseUp(Sender: TObject);
    procedure ComboHintTimer(Sender: TObject);
    procedure HideItemHint;

  public

  end;

var
  Form1: TForm1;

implementation

{$R *.lfm}

const
  CB_GETCOMBOBOXINFO_MSG = $0164;
  LB_ITEMFROMPOINT_MSG = $01A9;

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

{ TForm1 }

procedure TForm1.FormCreate(Sender: TObject);
begin
  Self.ShowHint := True;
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
    ShowHint := True;
    OnChange := @ActCbbChangeExecute;
    OnDropDown := @ComboDropDown;
    OnCloseUp := @ComboCloseUp;
  end;

  FHintItemIndex := -1;
  FItemHint := THintWindow.Create(Self);
  FItemHint.AutoHide := False;

  FComboHintTimer := TTimer.Create(Self);
  FComboHintTimer.Enabled := False;
  FComboHintTimer.Interval := 60;
  FComboHintTimer.OnTimer := @ComboHintTimer;
end;

procedure TForm1.ComboDropDown(Sender: TObject);
begin
  HideItemHint;
  FComboHintTimer.Enabled := True;
end;

procedure TForm1.ComboCloseUp(Sender: TObject);
begin
  FComboHintTimer.Enabled := False;
  HideItemHint;
end;

procedure TForm1.HideItemHint;
begin
  if Assigned(FItemHint) and FItemHint.Visible then
    FItemHint.Hide;
  FHintItemIndex := -1;
end;

procedure TForm1.ComboHintTimer(Sender: TObject);
var
  ComboInfo: TNativeComboBoxInfo;
  ScreenPoint, ListPoint: TPoint;
  PackedPoint: LPARAM;
  HitResult: LRESULT;
  ItemIndex: Integer;
  StaffID: PtrInt;
  StaffList: string;
  HintRect: TRect;
begin
  if not cbb_ex.DroppedDown then
  begin
    FComboHintTimer.Enabled := False;
    HideItemHint;
    Exit;
  end;

  FillChar(ComboInfo, SizeOf(ComboInfo), 0);
  ComboInfo.cbSize := SizeOf(ComboInfo);
  if (SendMessage(cbb_ex.Handle, CB_GETCOMBOBOXINFO_MSG, 0,
      LPARAM(@ComboInfo)) = 0) or (ComboInfo.hwndList = 0) or
     not GetCursorPos(ScreenPoint) then
  begin
    HideItemHint;
    Exit;
  end;

  ListPoint := ScreenPoint;
  if not Windows.ScreenToClient(ComboInfo.hwndList, ListPoint) then
  begin
    HideItemHint;
    Exit;
  end;

  PackedPoint := LPARAM(Cardinal(Word(ListPoint.X)) or
    (Cardinal(Word(ListPoint.Y)) shl 16));
  HitResult := SendMessage(ComboInfo.hwndList, LB_ITEMFROMPOINT_MSG, 0,
    PackedPoint);
  if ((HitResult shr 16) and $FFFF) <> 0 then
  begin
    HideItemHint;
    Exit;
  end;

  ItemIndex := HitResult and $FFFF;
  if (ItemIndex < 0) or (ItemIndex >= cbb_ex.Items.Count) then
  begin
    HideItemHint;
    Exit;
  end;

  if ItemIndex = FHintItemIndex then
    Exit;
  FHintItemIndex := ItemIndex;

  StaffID := PtrInt(cbb_ex.Items.Objects[ItemIndex]);
  StaffList := '';
  if mds.Locate('ID', StaffID, []) then
    StaffList := mds.FieldByName('staff_list').AsString;

  if StaffList = '' then
  begin
    HideItemHint;
    Exit;
  end;

  HintRect := FItemHint.CalcHintRect(500, StaffList, nil);
  Inc(HintRect.Left, ScreenPoint.X + 16);
  Inc(HintRect.Right, ScreenPoint.X + 16);
  Inc(HintRect.Top, ScreenPoint.Y + 18);
  Inc(HintRect.Bottom, ScreenPoint.Y + 18);
  FItemHint.ActivateHint(HintRect, StaffList);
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

procedure TForm1.ActCbbChangeExecute(Sender: TObject);
var
  StaffID: SizeInt = 0;
begin
  cbb_ex.Hint := '';

    if cbb_ex.ItemIndex < 0 then
      Exit;

    StaffID := PtrInt(cbb_ex.Items.Objects[cbb_ex.ItemIndex]);

    if mds.Locate('ID', StaffID, []) then
      cbb_ex.Hint := mds.FieldByName('staff_list').AsString;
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

