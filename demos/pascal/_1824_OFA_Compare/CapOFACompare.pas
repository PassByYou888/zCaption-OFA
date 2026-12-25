unit CapOFACompare;
{ ============================================================================
  zCaption-OFA - OFA Lantern · 同图多模型对比 / Compare
  Same photo, every model (and task, where the backend supports more than one)
  rendered side by side.  All controls live in the paired .lfm design file.
  ============================================================================ }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, ComCtrls, Graphics, Grids, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Caption.Types, Caption.Client, Caption.Service.Manager, CaptionDemo.Kit,
  CaptionGui.Core, CaptionGui.Theme;

var
  GDemoExitCode: Integer = 1;

type
  TOFACompare = class(TForm)
    PnlHeader: TPanel;
    PaintBoxHeader: TPaintBox;
    LblTitle: TLabel;
    LblBadge: TLabel;
    LblPurpose: TLabel;
    PnlMain: TPanel;
    PnlBar: TPanel;
    LblImageCap: TLabel;
    EdtImage: TEdit;
    BtnBrowse: TButton;
    BtnRun: TButton;
    ProgressBusy: TProgressBar;
    LblStatus: TLabel;
    PnlBody: TPanel;
    GridCompare: TStringGrid;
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
    FImage: string;
    FPassed: Integer;
    FTotal: Integer;
  published
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormDestroy(Sender: TObject);
    procedure TimerPollTimer(Sender: TObject);
    procedure BtnBrowseClick(Sender: TObject);
    procedure BtnRunClick(Sender: TObject);
    procedure PaintBoxHeaderPaint(Sender: TObject);
  private
    procedure InitService;
    procedure BuildJobs;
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
  CDemoName = 'compare';
  CMultiTask = False;

procedure TOFACompare.FormCreate(Sender: TObject);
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
  MemoLog.Clear;
  GridCompare.ColCount := 4;
  GridCompare.FixedRows := 0;
  GridCompare.FixedCols := 0;
  GridCompare.ColWidths[0] := 160;
  GridCompare.ColWidths[1] := 130;
  GridCompare.ColWidths[2] := 80;
  GridCompare.ColWidths[3] := 490;
  GridCompare.DefaultRowHeight := 46;
  FImage := CmdValue('image', CapDefaultImage);
  EdtImage.Text := FImage;
  BuildJobs;
end;

procedure TOFACompare.FormShow(Sender: TObject);
begin
  if not FInitDone then
    TimerPoll.Enabled := True;
end;

procedure TOFACompare.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FWorker <> nil then
    begin
      FWorker.Terminate;
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  GDemoExitCode := FExitCode;
end;

procedure TOFACompare.FormDestroy(Sender: TObject);
begin
  if FWorker <> nil then FreeAndNil(FWorker);
  if (FManager <> nil) and (SysUtils.GetEnvironmentVariable('CAPGUI_KEEP_SERVICE') <> '1') then
    begin
      DisposeObject(FManager);
      FManager := nil;
    end;
end;

procedure TOFACompare.AddLog(const S: string);
var
  line: string;
begin
  line := FormatDateTime('hh:nn:ss', Now) + '  ' + S;
  FLog := FLog + line + #13#10;
  MemoLog.Lines.Add(line);
end;

procedure TOFACompare.InitService;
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
        if not FInfo.Ok then
          begin
            FServiceReady := False;
            LblStatus.Caption := '服务信息读取失败: ' + string(FInfo.ErrorMessage.Text);
            Exit;
          end;
        CapClientBye(C, 'compare init', CAPTION_TIMEOUT_FAST_MS);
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

procedure TOFACompare.BuildJobs;
var
  i: Integer;
  id: string;
begin
  SetLength(FJobs, 0);
  if not FML.Ok then Exit;
  for i := 0 to High(FML.Models) do
    begin
      id := string(FML.Models[i].Id.Text);
      if CMultiTask then
        begin
          AddJob(FJobs, id, CAPTION_TASK_CAPTION, FImage);
          AddJob(FJobs, id, CAPTION_TASK_DETAILED, FImage);
          AddJob(FJobs, id, CAPTION_TASK_MORE_DETAILED, FImage);
        end
      else
        AddJob(FJobs, id, CAPTION_TASK_CAPTION, FImage);
    end;
  GridCompare.RowCount := Length(FJobs) + 1;
  GridCompare.Cells[0, 0] := '模型';
  GridCompare.Cells[1, 0] := '任务';
  GridCompare.Cells[2, 0] := '耗时ms';
  GridCompare.Cells[3, 0] := '描述';
  for i := 0 to High(FJobs) do
    begin
      GridCompare.Cells[0, i + 1] := FJobs[i].Model;
      GridCompare.Cells[1, i + 1] := FJobs[i].Task;
      GridCompare.Cells[2, i + 1] := '';
      GridCompare.Cells[3, i + 1] := 'pending';
    end;
end;

procedure TOFACompare.BtnBrowseClick(Sender: TObject);
var
  D: TOpenDialog;
begin
  D := TOpenDialog.Create(Self);
  try
    D.Filter := 'Images (*.jpg;*.jpeg;*.png;*.bmp)|*.jpg;*.jpeg;*.png;*.bmp|All files (*.*)|*.*';
    D.InitialDir := CapAssetsDir;
    if D.Execute then
      begin
        FImage := D.FileName;
        EdtImage.Text := FImage;
        BuildJobs;
      end;
  finally
    D.Free;
  end;
end;

procedure TOFACompare.StartRun;
var
  i: Integer;
begin
  if FBusy or (FWorker <> nil) then Exit;
  FPassed := 0;
  BuildJobs;
  FTotal := Length(FJobs);
  if not FServiceReady then
    begin
      LblStatus.Caption := '服务尚未就绪，无法对比。';
      FPassed := 0;
      Exit;
    end;
  if Length(FJobs) = 0 then
    begin
      LblStatus.Caption := '没有可对比的模型组合。';
      Exit;
    end;
  for i := 0 to High(FJobs) do
    GridCompare.Cells[3, i + 1] := 'queued';
  FBusy := True;
  BtnRun.Enabled := False;
  ProgressBusy.Position := 10;
  FWorker := TCapJobsThread.Create(True);
  FWorker.Endpoint := FEndpoint;
  FWorker.Jobs := FJobs;
  FWorker.Start;
  LblStatus.Caption := '对比运行中: ' + IntToStr(FTotal) + ' 个组合 ...';
  AddLog(LblStatus.Caption);
  TimerPoll.Enabled := True;
end;

procedure TOFACompare.PollWorker;
var
  w: TCapJobsThread;
  i: Integer;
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
  BtnRun.Enabled := True;
  ProgressBusy.Position := 100;
  FTotal := Length(FResults);
  FPassed := 0;
  for i := 0 to High(FResults) do
    begin
      r := FResults[i];
      if i + 1 < GridCompare.RowCount then
        begin
          GridCompare.Cells[2, i + 1] := FormatFloat('0', r.ElapsedMs);
          if r.Ok and (Trim(string(r.Caption.Text)) <> '') then
            begin
              GridCompare.Cells[3, i + 1] := string(r.Caption.Text);
              Inc(FPassed);
            end
          else
            GridCompare.Cells[3, i + 1] := 'FAIL: ' + string(r.ErrorCode.Text);
        end;
    end;
  LblStatus.Caption := '对比完成: ' + IntToStr(FPassed) + '/' + IntToStr(FTotal);
  AddLog(LblStatus.Caption);
  if FAuto then
    begin
      FAutoPhase := 3;
      FAutoTicks := 0;
    end
  else if not FBusy then
    TimerPoll.Enabled := False;
end;

procedure TOFACompare.FinishAuto;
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
    '{"name":"combos","ok":' + BoolJson(FTotal > 0) + ',"detail":"' + JsonEsc('combos=' + IntToStr(FTotal)) + '"}' +
    ']}';
  WriteRunLog(logFile, FLog);
  SaveGuiResult(resFile, CDemoName, 'all', 'compare', FImage,
    FServiceReady, FServiceMsg, extra, logFile, shot, ResultsJson(FResults), FPassed, FTotal);
  if (FTotal > 0) and (FPassed >= FTotal) then FExitCode := 0 else FExitCode := 1;
  Close;
end;

procedure TOFACompare.TimerPollTimer(Sender: TObject);
begin
  if not FInitDone then
    begin
      FInitDone := True;
      InitService;
      BuildJobs;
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

procedure TOFACompare.BtnRunClick(Sender: TObject);
begin
  StartRun;
end;

procedure TOFACompare.PaintBoxHeaderPaint(Sender: TObject);
begin
  PaintCapHeader(PaintBoxHeader, 2);
end;

end.
