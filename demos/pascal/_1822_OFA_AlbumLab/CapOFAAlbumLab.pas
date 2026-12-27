unit CapOFAAlbumLab;
{ ============================================================================
  zCaption-OFA - OFA Lantern · 相册说明 / AlbumLab
  Caption every photo in a folder and assemble one Markdown album note.
  All controls live in the paired .lfm design file.
  ============================================================================ }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Caption.Types, Caption.Client, Caption.Service.Manager, CaptionDemo.Kit,
  CaptionGui.Core, CaptionGui.Theme;

var
  GDemoExitCode: Integer = 1;

type
  TOFAAlbumLab = class(TForm)
    PnlHeader: TPanel;
    PaintBoxHeader: TPaintBox;
    LblTitle: TLabel;
    LblBadge: TLabel;
    LblPurpose: TLabel;
    PnlMain: TPanel;
    PnlBar: TPanel;
    EdtDir: TEdit;
    BtnBrowseDir: TButton;
    CmbModel: TComboBox;
    BtnRun: TButton;
    BtnFolder: TButton;
    LblStatus: TLabel;
    PnlBody: TPanel;
    PnlAlbum: TPanel;
    LblAlbumCap: TLabel;
    MemoAlbum: TMemo;
    PnlRight: TPanel;
    LblLogCap: TLabel;
    MemoLog: TMemo;
    TimerPoll: TTimer;
  private
    FEndpoint: string;
    FManager: TCAPTIONServiceManager;
    FInfo: TCAPTIONServiceInfo;
    FML: TCAPTIONModelList;
    FModelIds: TStringList;
    FImages: TStringList;
    FWorker: TCapJobsThread;
    FServiceReady: Boolean;
    FServiceMsg: string;
    FInitDone: Boolean;
    FBusy: Boolean;
    FAuto: Boolean;
    FAutoPhase: Integer;
    FAutoTicks: Integer;
    FLog: string;
    FShotPath: string;
    FExitCode: Integer;
    FJobs: TCapJobArray;
    FResults: array of TCAPTIONResult;
    FCaptionModel: string;
    FCaptionImage: string;
    FAlbumPath: string;
    FPassed: Integer;
    FTotal: Integer;
  published
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormDestroy(Sender: TObject);
    procedure TimerPollTimer(Sender: TObject);
    procedure BtnBrowseDirClick(Sender: TObject);
    procedure BtnFolderClick(Sender: TObject);
    procedure BtnRunClick(Sender: TObject);
    procedure PaintBoxHeaderPaint(Sender: TObject);
  private
    procedure InitService;
    procedure LoadFolder(const ADir: string);
    procedure BuildAlbum;
    procedure StartRun;
    procedure PollWorker;
    procedure FinishAuto;
    procedure AddLog(const S: string);
  public
  end;

implementation

{$R *.lfm}

const
  CRepoName = 'zCaption-OFA';
  CDemoName = 'albumlab';
  CModelId = 'ofa-cn-base';

procedure TOFAAlbumLab.FormCreate(Sender: TObject);
begin
  FEndpoint := CmdValue('endpoint', CAPTION_DEFAULT_ENDPOINT);
  FAuto := HasCmd('auto');
  FShotPath := CmdValue('shot', '');
  FExitCode := 1;
  FInitDone := False;
  FBusy := False;
  FServiceReady := False;
  FModelIds := TStringList.Create;
  FImages := TStringList.Create;
  FLog := '';
  FPassed := 0;
  FTotal := 0;
  FAlbumPath := CapSideFile('_album.md');
  MemoLog.Clear;
  MemoAlbum.Clear;
  LoadFolder(CmdValue('dir', CapAssetsDir));
end;

procedure TOFAAlbumLab.FormShow(Sender: TObject);
begin
  if not FInitDone then
    TimerPoll.Enabled := True;
end;

procedure TOFAAlbumLab.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FWorker <> nil then
    begin
      FWorker.Terminate;
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  GDemoExitCode := FExitCode;
end;

procedure TOFAAlbumLab.FormDestroy(Sender: TObject);
begin
  if FWorker <> nil then FreeAndNil(FWorker);
  if FModelIds <> nil then FreeAndNil(FModelIds);
  if FImages <> nil then FreeAndNil(FImages);
  if (FManager <> nil) and (SysUtils.GetEnvironmentVariable('CAPGUI_KEEP_SERVICE') <> '1') then
    begin
      DisposeObject(FManager);
      FManager := nil;
    end;
end;

procedure TOFAAlbumLab.AddLog(const S: string);
var
  line: string;
begin
  line := FormatDateTime('hh:nn:ss', Now) + '  ' + S;
  FLog := FLog + line + #13#10;
  MemoLog.Lines.Add(line);
end;

procedure TOFAAlbumLab.LoadFolder(const ADir: string);
var
  L: TStringList;
  i: Integer;
begin
  EdtDir.Text := IncludeTrailingPathDelimiter(ADir);
  FImages.Clear;
  L := ListImages(ADir);
  try
    for i := 0 to L.Count - 1 do
      FImages.Add(IncludeTrailingPathDelimiter(ADir) + L[i]);
  finally
    L.Free;
  end;
  LblStatus.Caption := '目录: ' + IntToStr(FImages.Count) + ' 张图片';
  AddLog('folder=' + EdtDir.Text + ' images=' + IntToStr(FImages.Count));
end;

procedure TOFAAlbumLab.InitService;
var
  C: TCaptionClient;
begin
  AddLog('locating ' + CRepoName + ' service...');
  if not CapEnsureService(GuiExeDir, FEndpoint, FManager, FServiceMsg) then
    begin
      FServiceReady := False;
      LblStatus.Caption := '服务未就绪: ' + FServiceMsg;
      AddLog(LblStatus.Caption);
      Exit;
    end;
  C := TCaptionClient.Create(FEndpoint, CAPTION_SERVICE_APP_NAME);
  try
    try
      if not C.Connect then
        begin
          FServiceReady := False;
          LblStatus.Caption := '连接失败: ' + string(C.LastError.Text);
          Exit;
        end;
      try
        FInfo := CapServiceHealth(C);
        FML := C.ListModels;
        CapFillModelCombo(CmbModel, FModelIds, FML, CModelId);
        if not FInfo.Ok then
          begin
            FServiceReady := False;
            LblStatus.Caption := '服务信息读取失败: ' + string(FInfo.ErrorMessage.Text);
            Exit;
          end;
        CapClientBye(C, 'albumlab init', CAPTION_TIMEOUT_FAST_MS);
        FServiceReady := True;
        LblStatus.Caption := '服务已就绪: default=' + string(FInfo.DefaultModel.Text);
        AddLog('service ready: ' + string(FInfo.Summary.Text));
      finally
        C.Disconnect;
      end;
    except
      on e: Exception do
        begin
          FServiceReady := False;
          LblStatus.Caption := '初始化异常: ' + e.Message;
        end;
    end;
  finally
    C.Free;
  end;
end;

procedure TOFAAlbumLab.BtnBrowseDirClick(Sender: TObject);
var
  D: TSelectDirectoryDialog;
begin
  D := TSelectDirectoryDialog.Create(Self);
  try
    D.InitialDir := ExcludeTrailingPathDelimiter(EdtDir.Text);
    if D.Execute then
      LoadFolder(D.FileName);
  finally
    D.Free;
  end;
end;

procedure TOFAAlbumLab.BtnFolderClick(Sender: TObject);
begin
  OpenFolder(ExtractFileDir(FAlbumPath));
end;

procedure TOFAAlbumLab.BuildAlbum;
var
  i, idx: Integer;
  r: TCAPTIONResult;
  txt, fn: string;
begin
  txt := '# 相册说明 · ' + ExtractFileName(ExcludeTrailingPathDelimiter(EdtDir.Text)) + #13#10 +
    '> 生成时间: ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + #13#10 +
    '> 模型: ' + FCaptionModel + ' · 图片: ' + IntToStr(FTotal) +
    ' · 成功: ' + IntToStr(FPassed) + #13#10 + #13#10;
  idx := 0;
  for i := 0 to High(FResults) do
    begin
      Inc(idx);
      r := FResults[i];
      fn := ExtractFileName(FJobs[i].Image);
      txt := txt + '## ' + Format('%.2d', [idx]) + ' · ' + fn + #13#10;
      txt := txt + '![' + fn + '](' + fn + ')' + #13#10 + #13#10;
      if r.Ok and (Trim(string(r.Caption.Text)) <> '') then
        txt := txt + '> ' + string(r.Caption.Text) + #13#10
      else
        txt := txt + '> FAIL: ' + string(r.ErrorCode.Text) + #13#10;
      txt := txt + '- 耗时: ' + FormatFloat('0.00', r.ElapsedMs / 1000.0) + ' s · 任务: ' +
        string(r.Task.Text) + #13#10 + #13#10 + '---' + #13#10 + #13#10;
    end;
  MemoAlbum.Text := txt;
  if WriteFileTextUtf8(FAlbumPath, txt) then
    AddLog('album saved: ' + CapDisplayPath(FAlbumPath))
  else
    AddLog('album save failed: ' + CapDisplayPath(FAlbumPath));
end;

procedure TOFAAlbumLab.StartRun;
var
  i: Integer;
begin
  if FBusy or (FWorker <> nil) then Exit;
  FPassed := 0;
  FTotal := FImages.Count;
  if not FServiceReady then
    begin
      FPassed := 0;
      LblStatus.Caption := '服务尚未就绪，无法生成相册说明。';
      Exit;
    end;
  if FImages.Count = 0 then
    begin
      FTotal := 0;
      LblStatus.Caption := '目录里没有图片。';
      Exit;
    end;
  FCaptionModel := CapComboModel(CmbModel, FModelIds);
  FCaptionImage := FImages[0];
  SetLength(FJobs, 0);
  for i := 0 to FImages.Count - 1 do
    AddJob(FJobs, FCaptionModel, CAPTION_TASK_CAPTION, FImages[i]);
  FBusy := True;
  BtnRun.Enabled := False;
  FWorker := TCapJobsThread.Create(True);
  FWorker.Endpoint := FEndpoint;
  FWorker.Jobs := FJobs;
  FWorker.Start;
  LblStatus.Caption := '相册生成中: ' + IntToStr(FTotal) + ' 张 ...';
  AddLog(LblStatus.Caption);
  TimerPoll.Enabled := True;
end;

procedure TOFAAlbumLab.PollWorker;
var
  w: TCapJobsThread;
  i: Integer;
begin
  if FWorker = nil then Exit;
  if not FWorker.Done then Exit;
  w := FWorker;
  FWorker := nil;
  FResults := w.Results;
  if w.Msg <> '' then AddLog('worker: ' + w.Msg);
  w.Free;
  FBusy := False;
  BtnRun.Enabled := True;
  FTotal := Length(FResults);
  FPassed := 0;
  for i := 0 to High(FResults) do
    if FResults[i].Ok and (Trim(string(FResults[i].Caption.Text)) <> '') then
      Inc(FPassed);
  BuildAlbum;
  LblStatus.Caption := '相册完成: ' + IntToStr(FPassed) + '/' + IntToStr(FTotal);
  AddLog(LblStatus.Caption);
  if FAuto then
    begin
      FAutoPhase := 3;
      FAutoTicks := 0;
    end
  else if not FBusy then
    TimerPoll.Enabled := False;
end;

procedure TOFAAlbumLab.FinishAuto;
var
  shot, detail, extra, resFile, logFile: string;
  shotOk: Boolean;
begin
  if FAutoPhase = 9 then Exit;
  FAutoPhase := 9;
  TimerPoll.Enabled := False;
  shot := FShotPath;
  if shot = '' then shot := CapSideFile('_screen.png');
  shotOk := CapCaptureForm(Self, shot, detail);
  AddLog('screenshot=' + BoolWord(shotOk) + ' ' + shot + ' ' + detail);
  resFile := CapSideFile('_result.json');
  logFile := CapSideFile('_run.log');
  extra := '{"checks":[' +
    '{"name":"service_ready","ok":' + BoolJson(FServiceReady) + ',"detail":"' + JsonEsc(FServiceMsg) + '"},' +
    '{"name":"album_saved","ok":' + BoolJson(FileExists(FAlbumPath)) + ',"detail":"' + JsonEsc(FAlbumPath) + '"}' +
    ']}';
  WriteRunLog(logFile, FLog);
  SaveGuiResult(resFile, CDemoName, FCaptionModel, CAPTION_TASK_CAPTION, FCaptionImage,
    FServiceReady, FServiceMsg, extra, logFile, shot, ResultsJson(FResults), FPassed, FTotal);
  if (FTotal > 0) and (FPassed >= FTotal) then FExitCode := 0 else FExitCode := 1;
  Close;
end;

procedure TOFAAlbumLab.TimerPollTimer(Sender: TObject);
begin
  if not FInitDone then
    begin
      FInitDone := True;
      InitService;
      if FAuto then
        begin
          FAutoPhase := 1;
          FAutoTicks := 0;
        end
      else
        begin
          TimerPoll.Enabled := False;
          Exit;
        end;
    end;
  if FWorker <> nil then
    begin
      PollWorker;
      if FWorker <> nil then Exit;
    end;
  if not FAuto then
    begin
      if not FBusy then TimerPoll.Enabled := False;
      Exit;
    end;
  Inc(FAutoTicks);
  case FAutoPhase of
    1:
      if FAutoTicks >= 8 then
        begin
          FAutoTicks := 0;
          FAutoPhase := 2;
          StartRun;
        end;
    2:
      ;
    3:
      if FAutoTicks >= 12 then FinishAuto;
  end;
end;

procedure TOFAAlbumLab.BtnRunClick(Sender: TObject);
begin
  StartRun;
end;

procedure TOFAAlbumLab.PaintBoxHeaderPaint(Sender: TObject);
begin
  PaintCapHeader(PaintBoxHeader, 3);
end;

end.
