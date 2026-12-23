unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, MemDs, SQLDB, SQLDBLib, DB, SQLite3Conn, Forms, Controls,
  Graphics, Dialogs, StdCtrls, ActnList, LCLType, LCLIntf, LMessages,
  {$IF defined(LCLQt5) or defined(LCLQt6)}
  qtwidgets,
  {$IFEND}
  {$IFDEF LCLGtk2}
  gtk2, Gtk2Def, Gtk2Proc, Gtk2WSStdCtrls,
  {$ENDIF}
  {$IFDEF LCLGtk3}
  LazGtk3, gtk3widgets,
  {$ENDIF}
  Types;

type
  TComboParts = record
    Combo, Item, List: PtrUInt;
  end;

{$IFDEF LCLWin32}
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

const
  CB_GETCOMBOBOXINFO_MSG = $0164;
{$ENDIF}

function GetComboParts(cbb: TCustomComboBox; out P: TComboParts): Boolean;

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
    Button1: TButton;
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
    procedure ComboDrawItem(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
  private
    FItemHint: TStaffHintWindow;
    FHintItemIndex: Integer;
    FComboParts: TComboParts;
    procedure HideStaffHint;
    procedure ShowStaffHint(ItemIndex: Integer);
  end;

var
  Form1: TForm1;

implementation

{$R *.lfm}

function GetComboParts(cbb: TCustomComboBox; out P: TComboParts): Boolean;
{$IFDEF LCLWin32}
var
  Info: TNativeComboBoxInfo;
{$ENDIF}
{$IF defined(LCLQt5) or defined(LCLQt6)}
var
  Q: TQtComboBox;
{$IFEND}
{$IFDEF LCLGtk2}
var
  W: PGtkWidget;
{$ENDIF}
{$IFDEF LCLGtk3}
var
  G: TGtk3ComboBox;
{$ENDIF}
begin
  P := Default(TComboParts);
  Result := False;
  if not cbb.HandleAllocated then Exit;

  {$IFDEF LCLWin32}
  Info := Default(TNativeComboBoxInfo);
  Info.cbSize := SizeOf(Info);
  if SendMessage(cbb.Handle, CB_GETCOMBOBOXINFO_MSG, 0,
      LPARAM(@Info)) = 0 then
    Exit;
  P.Combo := PtrUInt(Info.hwndCombo);
  P.Item := PtrUInt(Info.hwndItem);
  P.List := PtrUInt(Info.hwndList);
  Result := True;
  {$ENDIF}

  {$IF defined(LCLQt5) or defined(LCLQt6)}
  Q := TQtComboBox(cbb.Handle);
  P.Combo := PtrUInt(Q.Widget);
  if Q.LineEdit <> nil then
    P.Item := PtrUInt(Q.LineEdit.Widget);
  P.List := PtrUInt(Q.DropList.Widget);
  Result := True;
  {$IFEND}

  {$IFDEF LCLGtk2}
  W := GetWidgetInfo(Pointer(cbb.Handle))^.CoreWidget;
  P.Combo := PtrUInt(W);
  P.Item := PtrUInt(GetComboBoxEntry(W));
  P.List := PtrUInt(PGtkComboBoxPrivate(PGtkComboBox(W)^.priv)^.popup_widget);
  Result := True;
  {$ENDIF}

  {$IFDEF LCLGtk3}
  G := TGtk3ComboBox(cbb.Handle);
  P.Combo := PtrUInt(G.Widget);
  if cbb.Style.HasEditBox then
    P.Item := PtrUInt(PGtkComboBox(G.Widget)^.get_child);
  P.List := PtrUInt(G.GetPopupWidget);
  Result := True;
  {$ENDIF}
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
  if Visible then Hide;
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
   SystemSQLite3DefaultSimlinkLinuxDebian_x64 = '/usr/lib/x86_64-linux-gnu/libsqlite3.so.0';{debian, ubuntu}
   SystemSQLite3DefaultSimlinkLinuxOpenSuse_x64 = '/usr/lib64/libsqlite3.so.0';{расположение файла для Fedora(?) и OpenSuse}
   SystemSQLite3DefaultSimlinkLinuxFedora_x64 = '/lib64/libsqlite3.so.0';{расположение файла для Fedora}
   SystemSQLite3DefaultSimlinkCocoa = '/usr/lib/sqlite3/libtclsqlite3.dylib';{реальное расположение файла}
begin
  FHintItemIndex := -1;
  FComboParts := Default(TComboParts);
  FItemHint := TStaffHintWindow.Create(Self);

  qry.SQL.Text := 'SELECT ID, staff_name, group_name, staff_list FROM staff_group ORDER BY ID';

  SqliteConn.DatabaseName:= ExtractFilePath(Application.ExeName) + 'cbb_ex.db';

  LibLoad.LibraryName:= '';
  {$IFDEF MSWINDOWS}
    LibLoad.LibraryName := ExtractFilePath(Application.ExeName) + 'sqlite3.dll';
  {$ELSE}
    {$IFDEF LINUX}
      if FileExists(SystemSQLite3DefaultSimlinkLinuxDebian_x64) then
        LibLoad.LibraryName := SystemSQLite3DefaultSimlinkLinuxDebian_x64
        else if FileExists(SystemSQLite3DefaultSimlinkLinuxOpenSuse_x64) then
          LibLoad.LibraryName := SystemSQLite3DefaultSimlinkLinuxOpenSuse_x64
          else LibLoad.LibraryName := SystemSQLite3DefaultSimlinkLinuxFedora_x64;
    {$ELSE}
      LibLoad.LibraryName := SystemSQLite3DefaultSimlinkCocoa;
    {$ENDIF}
  {$ENDIF}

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
    Style := csOwnerDrawFixed;
    ShowHint := False;
    OnDropDown := @ComboOpened;
    OnCloseUp := @ComboClosed;
    OnMouseMove := @ComboMouseMove;
    OnMouseLeave := @ComboMouseLeave;
    OnDrawItem := @ComboDrawItem;
  end;
end;

procedure TForm1.ComboOpened(Sender: TObject);
begin
  HideStaffHint;
  if not GetComboParts(cbb_ex, FComboParts) or (FComboParts.List = 0) then
    FComboParts := Default(TComboParts);
end;

procedure TForm1.ComboClosed(Sender: TObject);
begin
  HideStaffHint;
  FComboParts := Default(TComboParts);
end;

procedure TForm1.ComboMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if cbb_ex.DroppedDown or (cbb_ex.ItemIndex < 0) then
  begin
    HideStaffHint;
    Exit;
  end;

  ShowStaffHint(cbb_ex.ItemIndex);
end;

procedure TForm1.ComboMouseLeave(Sender: TObject);
begin
  HideStaffHint;
end;

procedure TForm1.ComboDrawItem(Control: TWinControl; Index: Integer;
  ARect: TRect; State: TOwnerDrawState);
var
  C: TCanvas;
  ItemText: string;
  TextY: Integer;
begin
  if (Index < 0) or (Index >= cbb_ex.Items.Count) then Exit;

  C := cbb_ex.Canvas;
  ItemText := cbb_ex.Items[Index];
  C.Font.Assign(cbb_ex.Font);
  if odSelected in State then
  begin
    C.Brush.Color := clHighlight;
    C.Font.Color := clHighlightText;
  end
  else
  begin
    C.Brush.Color := cbb_ex.Color;
    C.Font.Color := cbb_ex.Font.Color;
  end;
  C.FillRect(ARect);
  TextY := ARect.Top + ((ARect.Bottom - ARect.Top) - C.TextHeight(ItemText)) div 2;
  C.TextRect(ARect, ARect.Left + 2, TextY, ItemText);

  // Owner-draw state is supplied by the LCL backend for the currently
  // highlighted row, including when the pointer is over the native popup.
  if cbb_ex.DroppedDown and (FComboParts.List <> 0) then
  begin
    if odSelected in State then
      ShowStaffHint(Index)
    else if Index = FHintItemIndex then
      HideStaffHint;
  end;
end;

procedure TForm1.HideStaffHint;
begin
  FHintItemIndex := -1;
  if Assigned(FItemHint) then
    FItemHint.HideText;
end;

procedure TForm1.ShowStaffHint(ItemIndex: Integer);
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

  if (ItemIndex = FHintItemIndex) and FItemHint.Visible then
    Exit;

  StaffID := PtrInt(cbb_ex.Items.Objects[ItemIndex]);
  StaffList := '';
  if mds.Locate('ID', StaffID, []) then
    StaffList := mds.FieldByName('staff_list').AsString;

  if StaffList = '' then
  begin
    HideStaffHint;
    Exit;
  end;

  ScreenPoint := Mouse.CursorPos;
  FHintItemIndex := ItemIndex;
  FItemHint.ShowText(StaffList, ScreenPoint);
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
