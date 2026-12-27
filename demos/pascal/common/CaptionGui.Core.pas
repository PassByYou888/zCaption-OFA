unit CaptionGui.Core;
{ ============================================================================
  CaptionGui.Core - shared runtime helpers for the standalone zCaption LCL demo suite.

  * service discovery/startup through TCAPTIONServiceManager
  * a background job thread for one-shot, batch, gallery and comparison calls
  * JSON/log evidence writers and asset discovery helpers
  * screenshots use the shared CaptionDemo.Kit PrintWindow path (no cursor)
  ============================================================================ }

{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Types, Windows, Forms, Controls, Graphics, StdCtrls, Dialogs,
  Z.PascalStrings, Z.UPascalStrings,
  Caption.Types, Caption.Client, Caption.Service.Manager, CaptionDemo.Kit;

type
  TCapJob = record
    Model: string;
    Task: string;
    Image: string;
    MaxNewTokens: Integer;
  end;
  TCapJobArray = array of TCapJob;

  TCapJobsThread = class(TThread)
  public
    Endpoint: string;
    Jobs: TCapJobArray;
    Results: array of TCAPTIONResult;
    Msg: string;
    Done: Boolean;
    CurrentIndex: Integer;
    Completed: Integer;
    Failed: Integer;
    procedure Execute; override;
  end;

function GuiExeDir: string;
function ClipText(const S: string; MaxLen: Integer): string;
function JsonEsc(const S: string): string;
function BoolJson(V: Boolean): string;
function CapEnsureService(const AExeDir, AEndpoint: string;
  out AMgr: TCAPTIONServiceManager; out AMsg: string): Boolean;
procedure CapClientBye(C: TCaptionClient; const AReason: string; ATimeoutMs: UInt64);
function CapServiceHealth(C: TCaptionClient): TCAPTIONServiceInfo;
function ServiceInfoText(const AInfo: TCAPTIONServiceInfo): string;
function ServiceInfoJsonSummary(const AInfo: TCAPTIONServiceInfo): string;
function CaptionResultJson(const R: TCAPTIONResult): string;
function ResultsJson(const Rs: array of TCAPTIONResult): string;
function SaveGuiResult(const AFile, ADemo, AModel, ATask, AImage: string;
  AServiceOk: Boolean; AServiceMsg, AExtraJson, ARunLogFile, AShot, AResultsJson: string;
  APassed, ATotal: Integer): Boolean;
function WriteRunLog(const AFile, AText: string): Boolean;
function OpenFolder(const APath: string): Boolean;
function CapAssetsDir: string;
function CapDefaultImage: string;
function CapSecondImage: string;
function ListImages(const ADir: string): TStringList;
function CapByteNameCmp(List: TStringList; Index1, Index2: Integer): Integer;
function CapDisplayPath(const APath: string): string;
procedure AddJob(var AJobs: TCapJobArray; const AModel, ATask, AImage: string;
  AMaxNewTokens: Integer = 0);
procedure CapFillModelCombo(Cmb: TComboBox; Ids: TStringList; const ML: TCAPTIONModelList;
  const APreferId: string = '');
function CapComboModel(Cmb: TComboBox; Ids: TStringList): string;
function ModelStatusText(const ML: TCAPTIONModelList): string;
function TaskFor(const AModelIndex: Integer): string;

implementation

function ShellExecuteW(hWnd: HWND; lpOperation, lpFile, lpParameters, lpDirectory: PWideChar;
  nShowCmd: Integer): THandle; stdcall; external 'shell32.dll' name 'ShellExecuteW';

function GuiExeDir: string;
begin
  Result := ExtractFilePath(ParamStr(0));
end;

function ClipText(const S: string; MaxLen: Integer): string;
begin
  if Length(S) <= MaxLen then
    Result := S
  else
    Result := Copy(S, 1, MaxLen) + '...';
end;

function JsonEsc(const S: string): string;
var
  i: Integer;
  c: Char;
begin
  Result := '';
  for i := 1 to Length(S) do
    begin
      c := S[i];
      case c of
        '"': Result := Result + '\"';
        '\': Result := Result + '\\';
        #8: Result := Result + '\b';
        #9: Result := Result + '\t';
        #10: Result := Result + '\n';
        #12: Result := Result + '\f';
        #13: Result := Result + '\r';
      else
        begin
          if Ord(c) < 32 then
            Result := Result + '\u' + IntToHex(Ord(c), 4)
          else
            Result := Result + c;
        end;
      end;
    end;
end;

function BoolJson(V: Boolean): string;
begin
  if V then Result := 'true' else Result := 'false';
end;

function CapEnsureService(const AExeDir, AEndpoint: string;
  out AMgr: TCAPTIONServiceManager; out AMsg: string): Boolean;
var
  cfg: TCAPTIONServiceConfig;
  pm: TPascalString;
  py: string;
begin
  Result := False;
  AMsg := '';
  AMgr := nil;
  try
    cfg := CAPTIONDefaultServiceConfig(AExeDir, AEndpoint, '');
    if cfg.PythonExe = '' then
      begin
        py := SysUtils.GetEnvironmentVariable('CAPTION_LF_PYTHON');
        if (py <> '') and FileExists(py) then
          cfg.PythonExe := py;
      end;
    AMgr := TCAPTIONServiceManager.Create(cfg);
  except
    on e: Exception do
      begin
        AMgr := nil;
        AMsg := 'manager init failed: ' + e.Message;
        Exit(False);
      end;
  end;
  pm := '';
  try
    if not AMgr.EnsureRunning(pm) then
      begin
        AMsg := string(pm.Text);
        if AMsg = '' then AMsg := 'service did not start';
        Exit(False);
      end;
    AMsg := string(pm.Text);
    Result := True;
  except
    on e: Exception do
      begin
        AMsg := 'ensure service exception: ' + e.Message;
        Result := False;
      end;
  end;
end;

procedure CapClientBye(C: TCaptionClient; const AReason: string; ATimeoutMs: UInt64);
begin
  if C = nil then Exit;
  if SysUtils.GetEnvironmentVariable('CAPGUI_KEEP_SERVICE') = '1' then Exit;
  try
    C.Bye(AReason, ATimeoutMs);
  except
  end;
end;

function CapServiceHealth(C: TCaptionClient): TCAPTIONServiceInfo;
begin
  Result.Ok := False;
  if C = nil then Exit;
  try
    Result := C.Info(CAPTION_TIMEOUT_INFO_MS);
  except
    Result.Ok := False;
  end;
end;

function ServiceInfoText(const AInfo: TCAPTIONServiceInfo): string;
begin
  if not AInfo.Ok then
    begin
      Result := 'INFO FAILED: ' + string(AInfo.ErrorCode.Text) + ': ' +
        string(AInfo.ErrorMessage.Text);
      Exit;
    end;
  Result :=
    'service   : ' + string(AInfo.Service.Text) + #13#10 +
    'version   : ' + string(AInfo.Version.Text) + #13#10 +
    'protocol  : ' + IntToStr(AInfo.Protocol) + #13#10 +
    'app       : ' + string(AInfo.App.Text) + #13#10 +
    'endpoint  : ' + string(AInfo.Endpoint.Text) + #13#10 +
    'default   : ' + string(AInfo.DefaultModel.Text) + #13#10 +
    'models    : ' + IntToStr(AInfo.ModelsTotal) +
      '  ready=' + IntToStr(AInfo.ReadyCount) + #13#10 +
    'captions  : ' + IntToStr(AInfo.CaptionCount) +
      '  fail=' + IntToStr(AInfo.FailCount) + #13#10 +
    'uptime    : ' + FormatFloat('0.0', AInfo.UptimeS) + ' s' + #13#10 +
    'summary   : ' + string(AInfo.Summary.Text);
end;

function ServiceInfoJsonSummary(const AInfo: TCAPTIONServiceInfo): string;
begin
  Result := '{"ok":' + BoolJson(AInfo.Ok) +
    ',"service":"' + JsonEsc(string(AInfo.Service.Text)) + '"' +
    ',"version":"' + JsonEsc(string(AInfo.Version.Text)) + '"' +
    ',"default_model":"' + JsonEsc(string(AInfo.DefaultModel.Text)) + '"' +
    ',"models_total":' + IntToStr(AInfo.ModelsTotal) +
    ',"ready_count":' + IntToStr(AInfo.ReadyCount) +
    ',"caption_count":' + IntToStr(AInfo.CaptionCount) +
    ',"caption_fail":' + IntToStr(AInfo.FailCount) + '}';
end;

function CaptionResultJson(const R: TCAPTIONResult): string;
begin
  Result := '{"ok":' + BoolJson(R.Ok) +
    ',"caption":"' + JsonEsc(string(R.Caption.Text)) + '"' +
    ',"model":"' + JsonEsc(string(R.Model.Text)) + '"' +
    ',"task":"' + JsonEsc(string(R.Task.Text)) + '"' +
    ',"device":"' + JsonEsc(string(R.Device.Text)) + '"' +
    ',"image_width":' + IntToStr(R.ImageWidth) +
    ',"image_height":' + IntToStr(R.ImageHeight) +
    ',"max_new_tokens":' + IntToStr(R.MaxNewTokens) +
    ',"elapsed_ms":' + FormatFloat('0.0', R.ElapsedMs) +
    ',"wall_ms":' + FormatFloat('0.0', R.WallMs) +
    ',"error_code":"' + JsonEsc(string(R.ErrorCode.Text)) + '"' +
    ',"error_message":"' + JsonEsc(string(R.ErrorMessage.Text)) + '"}';
end;

function ResultsJson(const Rs: array of TCAPTIONResult): string;
var
  i: Integer;
begin
  Result := '[';
  for i := 0 to High(Rs) do
    begin
      if i > 0 then Result := Result + ',';
      Result := Result + CaptionResultJson(Rs[i]);
    end;
  Result := Result + ']';
end;

function SaveGuiResult(const AFile, ADemo, AModel, ATask, AImage: string;
  AServiceOk: Boolean; AServiceMsg, AExtraJson, ARunLogFile, AShot, AResultsJson: string;
  APassed, ATotal: Integer): Boolean;
var
  j: string;
begin
  if AExtraJson = '' then AExtraJson := '{}';
  if AResultsJson = '' then AResultsJson := '[]';
  j := '{' + #13#10 +
    '  "demo": "' + JsonEsc(ADemo) + '",' + #13#10 +
    '  "model": "' + JsonEsc(AModel) + '",' + #13#10 +
    '  "task": "' + JsonEsc(ATask) + '",' + #13#10 +
    '  "image": "' + JsonEsc(AImage) + '",' + #13#10 +
    '  "service_ok": ' + BoolJson(AServiceOk) + ',' + #13#10 +
    '  "service": "' + JsonEsc(AServiceMsg) + '",' + #13#10 +
    '  "passed": ' + IntToStr(APassed) + ',' + #13#10 +
    '  "total": ' + IntToStr(ATotal) + ',' + #13#10 +
    '  "all_pass": ' + BoolJson((ATotal > 0) and (APassed >= ATotal)) + ',' + #13#10 +
    '  "results": ' + AResultsJson + ',' + #13#10 +
    '  "extra": ' + AExtraJson + ',' + #13#10 +
    '  "screenshot": "' + JsonEsc(AShot) + '",' + #13#10 +
    '  "log_file": "' + JsonEsc(ARunLogFile) + '"' + #13#10 +
    '}' + #13#10;
  Result := WriteFileTextUtf8(AFile, j);
end;

function WriteRunLog(const AFile, AText: string): Boolean;
begin
  Result := WriteFileTextUtf8(AFile, AText);
end;

function OpenFolder(const APath: string): Boolean;
begin
  Result := False;
  if APath = '' then Exit;
  try
    Result := ShellExecuteW(0, 'open', PWideChar(WideString(APath)), nil, nil, 1) > THandle(32);
  except
    Result := False;
  end;
end;

function CapAssetsDir: string;
var
  d, cand: string;
  i: Integer;
begin
  Result := '';
  d := ExcludeTrailingPathDelimiter(GuiExeDir);
  for i := 0 to 7 do
    begin
      cand := IncludeTrailingPathDelimiter(d) + 'assets';
      if FileExists(IncludeTrailingPathDelimiter(cand) + 'park_dog.jpg') then
        Exit(IncludeTrailingPathDelimiter(cand));
      cand := IncludeTrailingPathDelimiter(d) + 'demos' + PathDelim + 'assets';
      if FileExists(IncludeTrailingPathDelimiter(cand) + 'park_dog.jpg') then
        Exit(IncludeTrailingPathDelimiter(cand));
      d := ExtractFileDir(d);
      if d = '' then Break;
    end;
  Result := IncludeTrailingPathDelimiter(GuiExeDir);
end;

function CapDefaultImage: string;
var
  L: TStringList;
begin
  Result := CapAssetsDir + 'park_dog.jpg';
  if FileExists(Result) then Exit;
  L := ListImages(CapAssetsDir);
  try
    if L.Count > 0 then
      Result := IncludeTrailingPathDelimiter(CapAssetsDir) + L[0]
    else
      Result := '';
  finally
    L.Free;
  end;
end;

function CapSecondImage: string;
var
  L: TStringList;
begin
  Result := CapAssetsDir + 'small_dog.jpg';
  if FileExists(Result) then Exit;
  L := ListImages(CapAssetsDir);
  try
    if L.Count > 1 then
      Result := IncludeTrailingPathDelimiter(CapAssetsDir) + L[1]
    else if L.Count > 0 then
      Result := IncludeTrailingPathDelimiter(CapAssetsDir) + L[0]
    else
      Result := '';
  finally
    L.Free;
  end;
end;

function CapDisplayPath(const APath: string): string;
var
  cwd: string;
begin
  Result := APath;
  cwd := IncludeTrailingPathDelimiter(GetCurrentDir);
  if (Length(APath) > Length(cwd)) and (Pos(LowerCase(cwd), LowerCase(APath)) = 1) then
    Result := Copy(APath, Length(cwd) + 1, MaxInt);
end;

function CapByteNameCmp(List: TStringList; Index1, Index2: Integer): Integer;
begin
  Result := CompareStr(List[Index1], List[Index2]);
end;

function ListImages(const ADir: string): TStringList;
var
  sr: TSearchRec;
  ext: string;
begin
  Result := TStringList.Create;
  Result.Sorted := False;
  if not DirectoryExists(ADir) then Exit;
  if FindFirst(IncludeTrailingPathDelimiter(ADir) + '*.*', faAnyFile, sr) = 0 then
    begin
      repeat
        if (sr.Attr and faDirectory) = 0 then
          begin
            ext := LowerCase(ExtractFileExt(sr.Name));
            if (ext = '.jpg') or (ext = '.jpeg') or (ext = '.png') or (ext = '.bmp') then
              Result.Add(sr.Name);
          end;
      until FindNext(sr) <> 0;
      SysUtils.FindClose(sr);
    end;
  Result.CustomSort(@CapByteNameCmp);
end;

procedure AddJob(var AJobs: TCapJobArray; const AModel, ATask, AImage: string;
  AMaxNewTokens: Integer = 0);
var
  n: Integer;
begin
  n := Length(AJobs);
  SetLength(AJobs, n + 1);
  AJobs[n].Model := AModel;
  AJobs[n].Task := ATask;
  AJobs[n].Image := AImage;
  AJobs[n].MaxNewTokens := AMaxNewTokens;
end;

procedure CapFillModelCombo(Cmb: TComboBox; Ids: TStringList; const ML: TCAPTIONModelList;
  const APreferId: string = '');
var
  i, pick: Integer;
  id: string;
begin
  Cmb.Items.Clear;
  Ids.Clear;
  pick := -1;
  if ML.Ok then
    for i := 0 to High(ML.Models) do
      begin
        id := string(ML.Models[i].Id.Text);
        Cmb.Items.Add(id + '  [' + string(ML.Models[i].Status.Text) + ']');
        Ids.Add(id);
        if (APreferId <> '') and SameText(id, APreferId) then pick := i;
      end;
  if (pick < 0) and ML.Ok then
    for i := 0 to High(ML.Models) do
      if SameText(string(ML.Models[i].Id.Text), string(ML.DefaultModel.Text)) then pick := i;
  if (pick < 0) and (Cmb.Items.Count > 0) then pick := 0;
  if (pick >= 0) and (Cmb.Items.Count > 0) then Cmb.ItemIndex := pick;
end;

function CapComboModel(Cmb: TComboBox; Ids: TStringList): string;
begin
  Result := '';
  if (Cmb.ItemIndex >= 0) and (Cmb.ItemIndex < Ids.Count) then
    Result := Ids[Cmb.ItemIndex];
end;

function ModelStatusText(const ML: TCAPTIONModelList): string;
var
  i, j: Integer;
  line: string;
begin
  if not ML.Ok then
    begin
      Result := 'list_models failed: ' + string(ML.ErrorCode.Text) + ': ' + string(ML.ErrorMessage.Text);
      Exit;
    end;
  Result := 'default model: ' + string(ML.DefaultModel.Text) + #13#10;
  for i := 0 to High(ML.Models) do
    begin
      line := '  ' + string(ML.Models[i].Id.Text) + '  [' + string(ML.Models[i].Status.Text) + ']';
      line := line + '  ' + string(ML.Models[i].Title.Text);
      if ML.Models[i].Device.Text <> '' then
        line := line + '  device=' + string(ML.Models[i].Device.Text);
      if Length(ML.Models[i].Tasks) > 0 then
        begin
          line := line + '  tasks=';
          for j := 0 to High(ML.Models[i].Tasks) do
            begin
              if j > 0 then line := line + ',';
              line := line + string(ML.Models[i].Tasks[j].Text);
            end;
        end;
      Result := Result + line + #13#10;
    end;
end;

function TaskFor(const AModelIndex: Integer): string;
begin
  Result := CAPTION_TASK_CAPTION;
end;

{ TCapJobsThread }

procedure TCapJobsThread.Execute;
var
  C: TCaptionClient;
  i, n: Integer;
begin
  Done := False;
  Msg := '';
  Completed := 0;
  Failed := 0;
  CurrentIndex := 0;
  n := Length(Jobs);
  SetLength(Results, n);
  for i := 0 to n - 1 do
    FillChar(Results[i], SizeOf(Results[i]), 0);
  C := TCaptionClient.Create(Endpoint, CAPTION_SERVICE_APP_NAME);
  try
    try
      if not C.Connect(0) then
        begin
          Msg := 'connect failed: ' + string(C.LastError.Text);
          Failed := n;
          Exit;
        end;
      try
        for i := 0 to n - 1 do
          begin
            if Terminated then Break;
            CurrentIndex := i;
            try
              Results[i] := C.Caption(Jobs[i].Image, Jobs[i].Model, Jobs[i].Task,
                Jobs[i].MaxNewTokens, CAPTION_TIMEOUT_CAPTION_MS);
              if Results[i].Ok then
                Inc(Completed)
              else
                begin
                  Inc(Failed);
                  Msg := string(Results[i].ErrorCode.Text) + ': ' + string(Results[i].ErrorMessage.Text);
                end;
            except
              on e: Exception do
                begin
                  Inc(Failed);
                  Msg := 'exception: ' + e.Message;
                end;
            end;
          end;
        try
          CapClientBye(C, 'gui demo', CAPTION_TIMEOUT_FAST_MS);
        except
        end;
      finally
        C.Disconnect;
      end;
    except
      on e: Exception do
        Msg := 'exception: ' + e.Message;
    end;
  finally
    C.Free;
    Done := True;
  end;
end;

end.
