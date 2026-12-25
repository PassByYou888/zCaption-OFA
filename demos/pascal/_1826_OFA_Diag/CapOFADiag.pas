unit CapOFADiag;
{ ============================================================================
  zCaption-OFA - OFA Lantern · 服务体检 / Diag
  Service health check: service info, model table, protocol and one live
  caption probe.  All controls live in the paired .lfm design file.
  ============================================================================ }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Caption.Types, Caption.Client, Caption.Service.Manager, CaptionDemo.Kit,
  CaptionGui.Core, CaptionGui.Theme;

var
  GDemoExitCode: Integer = 1;

type
  TOFADiag = class(TForm)
    PnlHeader: TPanel;
    PaintBoxHeader: TPaintBox;
    LblTitle: TLabel;
    LblBadge: TLabel;
    LblPurpose: TLabel;
    PnlMain: TPanel;
    PnlBar: TPanel;
    BtnRunChecks: TButton;
    LblStatus: TLabel;
    PnlBody: TPanel;
    PnlChecks: TPanel;
    LblChecksCap: TLabel;
    MemoChecks: TMemo;
    PnlRight: TPanel;
    LblLogCap: TLabel;
    MemoLog: TMemo;
    TimerPoll: TTimer;
  private
    FEndpoint: string;
    FManager: TCAPTIONServiceManager;
    FInfo: TCAPTIONServiceInfo;
    FML: TCAPTIONModelList;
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
    FProbeModel: string;
    FProbeImage: string;
    FPassed: Integer;
    FTotal: Integer;
  published
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormDestroy(Sender: TObject);
    procedure TimerPollTimer(Sender: TObject);
    procedure BtnRunChecksClick(Sender: TObject);
    procedure PaintBoxHeaderPaint(Sender: TObject);
  private
    procedure InitService;
    procedure AddCheck(const AName: string; AOk: Boolean; const ADetail: string);
    procedure RunStaticChecks;
    procedure StartProbe;
    procedure PollWorker;
    procedure FinishAuto;
    procedure AddLog(const S: string);
  public
  end;

implementation

{$R *.lfm}

const
  CRepoName = 'zCaption-OFA';
  CDemoName = 'diag';
  CModelId = 'ofa-cn-base';
  CModelCount = 2;

procedure TOFADiag.FormCreate(Sender: TObject);
begin
  FEndpoint := CmdValue('endpoint', CAPTION_DEFAULT_ENDPOINT);
  FAuto := HasCmd('auto');
  FShotPath := CmdValue('shot', '');
  FExitCode := 1;
  FInitDone := False;
  FBusy := False;
  FServiceReady := False;
  FLog := '';
  FPassed := 0;
  FTotal := 0;
  MemoChecks.Clear;
  MemoLog.Clear;
end;

procedure TOFADiag.FormShow(Sender: TObject);
begin
  if not FInitDone then
    TimerPoll.Enabled := True;
end;

procedure TOFADiag.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FWorker <> nil then
    begin
      FWorker.Terminate;
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  GDemoExitCode := FExitCode;
end;

procedure TOFADiag.FormDestroy(Sender: TObject);
begin
  if FWorker <> nil then FreeAndNil(FWorker);
  if (FManager <> nil) and (SysUtils.GetEnvironmentVariable('CAPGUI_KEEP_SERVICE') <> '1') then
    begin
      DisposeObject(FManager);
      FManager := nil;
    end;
end;

procedure TOFADiag.AddLog(const S: string);
var
  line: string;
begin
  line := FormatDateTime('hh:nn:ss', Now) + '  ' + S;
  FLog := FLog + line + #13#10;
  MemoLog.Lines.Add(line);
end;

procedure TOFADiag.AddCheck(const AName: string; AOk: Boolean; const ADetail: string);
begin
  Inc(FTotal);
  if AOk then Inc(FPassed);
  MemoChecks.Lines.Add(Format('[%s] %-24s %s', [BoolWord(AOk), AName, ADetail]));
  AddLog(Format('check %s = %s (%s)', [AName, BoolWord(AOk), ADetail]));
end;

procedure TOFADiag.InitService;
var
  C: TCaptionClient;
begin
  AddLog('locating ' + CRepoName + ' service...');
  if not CapEnsureService(GuiExeDir, FEndpoint, FManager, FServiceMsg) then
    begin
      FServiceReady := False;
      LblStatus.Caption := '服务未就绪: ' + FServiceMsg;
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
        CapClientBye(C, 'diag init', CAPTION_TIMEOUT_FAST_MS);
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

procedure TOFADiag.RunStaticChecks;
var
  i, readyCnt: Integer;
  allReady: Boolean;
begin
  MemoChecks.Clear;
  FPassed := 0;
  FTotal := 0;
  AddCheck('service_ready', FServiceReady, FServiceMsg);
  AddCheck('service_info', FInfo.Ok, string(FInfo.Version.Text) + ' / ' + string(FInfo.Service.Text));
  AddCheck('protocol_v1', FInfo.Ok and (FInfo.Protocol = CAPTION_PROTOCOL_VERSION),
    'protocol=' + IntToStr(FInfo.Protocol));
  AddCheck('default_model', FML.Ok and (FML.IndexOf(string(FInfo.DefaultModel.Text)) >= 0),
    string(FInfo.DefaultModel.Text));
  AddCheck('model_count', FML.Ok and (FML.Count = CModelCount),
    'models=' + IntToStr(FML.Count) + ' expected=' + IntToStr(CModelCount));
  readyCnt := 0;
  allReady := FML.Ok and (FML.Count > 0);
  if FML.Ok then
    for i := 0 to High(FML.Models) do
      if SameText(string(FML.Models[i].Status.Text), 'ready') then
        Inc(readyCnt)
      else
        allReady := False;
  AddCheck('models_ready', allReady, IntToStr(readyCnt) + '/' + IntToStr(FML.Count) + ' ready');
end;

procedure TOFADiag.StartProbe;
begin
  if FBusy or (FWorker <> nil) then Exit;
  if (not FServiceReady) or (not FInfo.Ok) then
    begin
      FTotal := 0;
      FPassed := 0;
      Exit;
    end;
  FProbeModel := string(FInfo.DefaultModel.Text);
  if FProbeModel = '' then FProbeModel := CModelId;
  FProbeImage := CapDefaultImage;
  SetLength(FJobs, 0);
  AddJob(FJobs, FProbeModel, CAPTION_TASK_CAPTION, FProbeImage);
  FBusy := True;
  BtnRunChecks.Enabled := False;
  FWorker := TCapJobsThread.Create(True);
  FWorker.Endpoint := FEndpoint;
  FWorker.Jobs := FJobs;
  FWorker.Start;
  LblStatus.Caption := '探测运行中: ' + FProbeModel + ' ...';
  AddLog(LblStatus.Caption);
  TimerPoll.Enabled := True;
end;

procedure TOFADiag.PollWorker;
var
  w: TCapJobsThread;
  r: TCAPTIONResult;
begin
  if FWorker = nil then Exit;
  if not FWorker.Done then Exit;
  w := FWorker;
  FWorker := nil;
  FResults := w.Results;
  if w.Msg <> '' then AddLog('worker: ' + w.Msg);
  w.Free;
  FBusy := False;
  BtnRunChecks.Enabled := True;
  if Length(FResults) > 0 then
    begin
      r := FResults[0];
      AddCheck('caption_probe', r.Ok, string(r.ErrorCode.Text));
      AddCheck('caption_nonempty', r.Ok and (Trim(string(r.Caption.Text)) <> ''),
        ClipText(string(r.Caption.Text), 80));
      AddCheck('caption_elapsed', r.Ok and ((r.ElapsedMs > 0) or (r.WallMs > 0)),
        FormatFloat('0.00', r.ElapsedMs / 1000.0) + ' s');
    end
  else
    begin
      AddCheck('caption_probe', False, 'no result');
      AddCheck('caption_nonempty', False, 'no result');
      AddCheck('caption_elapsed', False, 'no result');
    end;
  LblStatus.Caption := '体检完成: ' + IntToStr(FPassed) + '/' + IntToStr(FTotal);
  AddLog(LblStatus.Caption);
  if FAuto then
    begin
      FAutoPhase := 3;
      FAutoTicks := 0;
    end
  else if not FBusy then
    TimerPoll.Enabled := False;
end;

procedure TOFADiag.FinishAuto;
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
  extra := '{"checks_summary":{"passed":' + IntToStr(FPassed) + ',"total":' + IntToStr(FTotal) + '},' +
    '"service":' + ServiceInfoJsonSummary(FInfo) + '}';
  WriteRunLog(logFile, FLog);
  SaveGuiResult(resFile, CDemoName, FProbeModel, CAPTION_TASK_CAPTION, FProbeImage,
    FServiceReady, FServiceMsg, extra, logFile, shot, ResultsJson(FResults), FPassed, FTotal);
  if (FTotal > 0) and (FPassed >= FTotal) then FExitCode := 0 else FExitCode := 1;
  Close;
end;

procedure TOFADiag.TimerPollTimer(Sender: TObject);
begin
  if not FInitDone then
    begin
      FInitDone := True;
      InitService;
      RunStaticChecks;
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
          StartProbe;
        end;
    2:
      ;
    3:
      if FAutoTicks >= 12 then FinishAuto;
  end;
end;

procedure TOFADiag.BtnRunChecksClick(Sender: TObject);
begin
  MemoChecks.Clear;
  FPassed := 0;
  FTotal := 0;
  MemoLog.Clear;
  FLog := '';
  if not FServiceReady then InitService;
  RunStaticChecks;
  StartProbe;
end;

procedure TOFADiag.PaintBoxHeaderPaint(Sender: TObject);
begin
  PaintCapHeader(PaintBoxHeader, 2);
end;

end.
