unit CapOFAFastSnap;
{ ============================================================================
  zCaption-OFA - OFA Lantern · 快拍连击 / FastSnap
  Rapid-fire one-sentence captions: one image at a time with a large caption
  headline, or fire through the whole folder in one go.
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
  TOFAFastSnap = class(TForm)
    PnlHeader: TPanel;
    PaintBoxHeader: TPaintBox;
    LblTitle: TLabel;
    LblBadge: TLabel;
    LblPurpose: TLabel;
    PnlMain: TPanel;
    PnlBar: TPanel;
    EdtImage: TEdit;
    BtnBrowse: TButton;
    CmbModel: TComboBox;
    BtnNext: TButton;
    BtnRun: TButton;
    LblCount: TLabel;
    PnlBody: TPanel;
    PnlLeft: TPanel;
    ImgPreview: TImage;
    PnlRight: TPanel;
    LblShotCaption: TLabel;
    LblShotMeta: TLabel;
    LblHistCap: TLabel;
    MemoHist: TMemo;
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
    FIndex: Integer;
    FCaptionModel: string;
    FCaptionImage: string;
    FPassed: Integer;
    FTotal: Integer;
  published
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure FormDestroy(Sender: TObject);
    procedure TimerPollTimer(Sender: TObject);
    procedure BtnBrowseClick(Sender: TObject);
    procedure BtnNextClick(Sender: TObject);
    procedure BtnRunClick(Sender: TObject);
    procedure PaintBoxHeaderPaint(Sender: TObject);
  private
    procedure InitService;
    procedure LoadFolder(const ADir: string);
    procedure SelectIndex(const AIdx: Integer);
    procedure StartRun(const AAll: Boolean);
    procedure PollWorker;
    procedure FinishAuto;
    procedure AddLog(const S: string);
  public
  end;

implementation

{$R *.lfm}

const
  CRepoName = 'zCaption-OFA';
  CDemoName = 'fastsnap';
  CModelId = 'ofa-cn-base';

procedure TOFAFastSnap.FormCreate(Sender: TObject);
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
  FIndex := 0;
  FPassed := 0;
  FTotal := 0;
  MemoHist.Clear;
  LoadFolder(CmdValue('dir', CapAssetsDir));
end;

procedure TOFAFastSnap.FormShow(Sender: TObject);
begin
  if not FInitDone then
    TimerPoll.Enabled := True;
end;

procedure TOFAFastSnap.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FWorker <> nil then
    begin
      FWorker.Terminate;
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  GDemoExitCode := FExitCode;
end;

procedure TOFAFastSnap.FormDestroy(Sender: TObject);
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

procedure TOFAFastSnap.AddLog(const S: string);
begin
  FLog := FLog + FormatDateTime('hh:nn:ss', Now) + '  ' + S + #13#10;
end;

procedure TOFAFastSnap.LoadFolder(const ADir: string);
var
  L: TStringList;
  i: Integer;
begin
  FImages.Clear;
  L := ListImages(ADir);
  try
    for i := 0 to L.Count - 1 do
      FImages.Add(IncludeTrailingPathDelimiter(ADir) + L[i]);
  finally
    L.Free;
  end;
  if FImages.Count > 0 then
    SelectIndex(0)
  else
    begin
      EdtImage.Text := '';
      LblCount.Caption := '0 / 0';
    end;
end;

procedure TOFAFastSnap.SelectIndex(const AIdx: Integer);
begin
  if (AIdx < 0) or (AIdx >= FImages.Count) then Exit;
  FIndex := AIdx;
  EdtImage.Text := FImages[AIdx];
  LblCount.Caption := IntToStr(FIndex + 1) + ' / ' + IntToStr(FImages.Count);
  try
    ImgPreview.Picture.LoadFromFile(FImages[AIdx]);
  except
    ImgPreview.Picture.Clear;
  end;
end;

procedure TOFAFastSnap.InitService;
var
  C: TCaptionClient;
begin
  AddLog('locating ' + CRepoName + ' service...');
  if not CapEnsureService(GuiExeDir, FEndpoint, FManager, FServiceMsg) then
    begin
      FServiceReady := False;
      LblShotMeta.Caption := '服务未就绪: ' + FServiceMsg;
      AddLog(LblShotMeta.Caption);
      Exit;
    end;
  C := TCaptionClient.Create(FEndpoint, CAPTION_SERVICE_APP_NAME);
  try
    try
      if not C.Connect then
        begin
          FServiceReady := False;
          LblShotMeta.Caption := '连接失败: ' + string(C.LastError.Text);
          Exit;
        end;
      try
        FInfo := CapServiceHealth(C);
        FML := C.ListModels;
        CapFillModelCombo(CmbModel, FModelIds, FML, CModelId);
        if not FInfo.Ok then
          begin
            FServiceReady := False;
            LblShotMeta.Caption := '服务信息读取失败: ' + string(FInfo.ErrorMessage.Text);
            Exit;
          end;
        CapClientBye(C, 'fastsnap init', CAPTION_TIMEOUT_FAST_MS);
        FServiceReady := True;
        LblShotMeta.Caption := '服务已就绪: default=' + string(FInfo.DefaultModel.Text);
        AddLog('service ready: ' + string(FInfo.Summary.Text));
      finally
        C.Disconnect;
      end;
    except
      on e: Exception do
        begin
          FServiceReady := False;
          LblShotMeta.Caption := '初始化异常: ' + e.Message;
        end;
    end;
  finally
    C.Free;
  end;
end;

procedure TOFAFastSnap.BtnBrowseClick(Sender: TObject);
var
  D: TOpenDialog;
begin
  D := TOpenDialog.Create(Self);
  try
    D.Filter := 'Images (*.jpg;*.jpeg;*.png;*.bmp)|*.jpg;*.jpeg;*.png;*.bmp|All files (*.*)|*.*';
    D.InitialDir := CapAssetsDir;
    if D.Execute then
      begin
        EdtImage.Text := D.FileName;
        try
          ImgPreview.Picture.LoadFromFile(D.FileName);
        except
        end;
      end;
  finally
    D.Free;
  end;
end;

procedure TOFAFastSnap.StartRun(const AAll: Boolean);
var
  i, n, first: Integer;
begin
  if FBusy or (FWorker <> nil) then Exit;
  FPassed := 0;
  if not FServiceReady then
    begin
      FTotal := 0;
      LblShotMeta.Caption := '服务尚未就绪，无法连拍。';
      Exit;
    end;
  FCaptionModel := CapComboModel(CmbModel, FModelIds);
  SetLength(FJobs, 0);
  if AAll then
    begin
      n := FImages.Count;
      if n > 12 then n := 12;
      for i := 0 to n - 1 do
        AddJob(FJobs, FCaptionModel, CAPTION_TASK_CAPTION, FImages[i]);
      FCaptionImage := FImages[0];
    end
  else
    begin
      if (EdtImage.Text = '') or (not FileExists(EdtImage.Text)) then
        begin
          FTotal := 0;
          LblShotMeta.Caption := '请先选择存在的图片文件。';
          Exit;
        end;
      AddJob(FJobs, FCaptionModel, CAPTION_TASK_CAPTION, EdtImage.Text);
      FCaptionImage := EdtImage.Text;
    end;
  if Length(FJobs) = 0 then
    begin
      FTotal := 0;
      LblShotMeta.Caption := '目录里没有图片。';
      Exit;
    end;
  FTotal := Length(FJobs);
  FBusy := True;
  BtnRun.Enabled := False;
  BtnNext.Enabled := False;
  FWorker := TCapJobsThread.Create(True);
  FWorker.Endpoint := FEndpoint;
  FWorker.Jobs := FJobs;
  FWorker.Start;
  LblShotMeta.Caption := '连拍中: ' + IntToStr(FTotal) + ' 张 ...';
  AddLog(LblShotMeta.Caption);
  TimerPoll.Enabled := True;
end;

procedure TOFAFastSnap.PollWorker;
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
  BtnNext.Enabled := True;
  FTotal := Length(FResults);
  FPassed := 0;
  MemoHist.Clear;
  for i := 0 to High(FResults) do
    begin
      r := FResults[i];
      if r.Ok and (Trim(string(r.Caption.Text)) <> '') then
        begin
          Inc(FPassed);
          MemoHist.Lines.Add(Format('#%02d %s  (%s s) -> %s', [
            i + 1, ExtractFileName(FJobs[i].Image),
            FormatFloat('0.00', r.ElapsedMs / 1000.0), string(r.Caption.Text)]));
        end
      else
        MemoHist.Lines.Add(Format('#%02d %s -> FAIL %s', [
          i + 1, ExtractFileName(FJobs[i].Image), string(r.ErrorCode.Text)]));
    end;
  if Length(FResults) > 0 then
    begin
      r := FResults[High(FResults)];
      LblShotCaption.Caption := string(r.Caption.Text);
      LblShotMeta.Caption := '第 ' + IntToStr(Length(FResults)) + ' / ' + IntToStr(FTotal) +
        ' 拍 · ' + FormatFloat('0.00', r.ElapsedMs / 1000.0) + ' s · ' + FCaptionModel;
    end;
  AddLog('fastsnap done: ' + IntToStr(FPassed) + '/' + IntToStr(FTotal));
  if FAuto then
    begin
      FAutoPhase := 3;
      FAutoTicks := 0;
    end
  else if not FBusy then
    TimerPoll.Enabled := False;
end;

procedure TOFAFastSnap.FinishAuto;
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
    '{"name":"shots","ok":' + BoolJson(FTotal > 0) + ',"detail":"' + JsonEsc('shots=' + IntToStr(FTotal)) + '"}' +
    ']}';
  WriteRunLog(logFile, FLog);
  SaveGuiResult(resFile, CDemoName, FCaptionModel, CAPTION_TASK_CAPTION, FCaptionImage,
    FServiceReady, FServiceMsg, extra, logFile, shot, ResultsJson(FResults), FPassed, FTotal);
  if (FTotal > 0) and (FPassed >= FTotal) then FExitCode := 0 else FExitCode := 1;
  Close;
end;

procedure TOFAFastSnap.TimerPollTimer(Sender: TObject);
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
          StartRun(True);
        end;
    2:
      ;
    3:
      if FAutoTicks >= 12 then FinishAuto;
  end;
end;

procedure TOFAFastSnap.BtnNextClick(Sender: TObject);
begin
  if FImages.Count = 0 then Exit;
  SelectIndex((FIndex + 1) mod FImages.Count);
  StartRun(False);
end;

procedure TOFAFastSnap.BtnRunClick(Sender: TObject);
begin
  StartRun(True);
end;

procedure TOFAFastSnap.PaintBoxHeaderPaint(Sender: TObject);
begin
  PaintCapHeader(PaintBoxHeader, 0);
end;

end.
