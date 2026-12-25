unit CapOFAStudio;
{ ============================================================================
  zCaption-OFA - OFA Lantern · 单图描述工作台 / Studio
  All visible controls, layout and event bindings live in the paired .lfm
  design file; this unit only implements events and business logic.
  ============================================================================ }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, ComCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Caption.Types, Caption.Client, Caption.Service.Manager, CaptionDemo.Kit,
  CaptionGui.Core, CaptionGui.Theme;

var
  GDemoExitCode: Integer = 1;

type
  TOFAStudio = class(TForm)
    PnlHeader: TPanel;
    PaintBoxHeader: TPaintBox;
    LblTitle: TLabel;
    LblBadge: TLabel;
    LblPurpose: TLabel;
    PnlMain: TPanel;
    PnlLeft: TPanel;
    LblImageCap: TLabel;
    EdtImage: TEdit;
    BtnBrowse: TButton;
    BtnFolder: TButton;
    LblModelCap: TLabel;
    CmbModel: TComboBox;
    LblTaskCap: TLabel;
    CmbTask: TComboBox;
    BtnRun: TButton;
    ImgPreview: TImage;
    LblResultCap: TLabel;
    MemoResult: TMemo;
    ProgressBusy: TProgressBar;
    LblStatus: TLabel;
    LblInfoCap: TLabel;
    MemoInfo: TMemo;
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
    FCaptionTask: string;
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
    procedure BtnFolderClick(Sender: TObject);
    procedure CmbModelChange(Sender: TObject);
    procedure BtnRunClick(Sender: TObject);
    procedure PaintBoxHeaderPaint(Sender: TObject);
  private
    procedure InitService;
    procedure LoadPreview(const APath: string);
    procedure StartRun;
    procedure PollWorker;
    procedure RefreshServiceInfo;
    procedure FinishAuto;
    procedure AddLog(const S: string);
    procedure SetStatus(const S: string; AOk: Boolean);
  public
  end;

implementation

{$R *.lfm}

const
  CRepoName = 'zCaption-OFA';
  CDemoName = 'studio';
  CDemoTitle = 'OFA Lantern · 单图描述工作台 / Studio';
  CModelId = 'ofa-cn-base';
  CMultiTask = False;

procedure TOFAStudio.FormCreate(Sender: TObject);
begin
  FEndpoint := CmdValue('endpoint', CAPTION_DEFAULT_ENDPOINT);
  FAuto := HasCmd('auto');
  FShotPath := CmdValue('shot', '');
  FExitCode := 1;
  FInitDone := False;
  FBusy := False;
  FServiceReady := False;
  FModelIds := TStringList.Create;
  FLog := '';
  FPassed := 0;
  FTotal := 0;
  FCaptionModel := '';
  FCaptionTask := CAPTION_TASK_CAPTION;
  FCaptionImage := '';
  MemoResult.Clear;
  MemoLog.Clear;
  MemoInfo.Clear;
  CmbTask.Items.Clear;
  CmbTask.Items.Add(CAPTION_TASK_CAPTION);
  if CMultiTask then
    begin
      CmbTask.Items.Add(CAPTION_TASK_DETAILED);
      CmbTask.Items.Add(CAPTION_TASK_MORE_DETAILED);
    end;
  CmbTask.ItemIndex := 0;
  EdtImage.Text := CmdValue('image', CapDefaultImage);
  LoadPreview(EdtImage.Text);
end;

procedure TOFAStudio.FormShow(Sender: TObject);
begin
  if not FInitDone then
    TimerPoll.Enabled := True;
end;

procedure TOFAStudio.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FWorker <> nil then
    begin
      FWorker.Terminate;
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  GDemoExitCode := FExitCode;
end;

procedure TOFAStudio.FormDestroy(Sender: TObject);
begin
  if FWorker <> nil then FreeAndNil(FWorker);
  if FModelIds <> nil then FreeAndNil(FModelIds);
  if (FManager <> nil) and (SysUtils.GetEnvironmentVariable('CAPGUI_KEEP_SERVICE') <> '1') then
    begin
      DisposeObject(FManager);
      FManager := nil;
    end;
end;

procedure TOFAStudio.AddLog(const S: string);
var
  line: string;
begin
  line := FormatDateTime('hh:nn:ss', Now) + '  ' + S;
  FLog := FLog + line + #13#10;
  MemoLog.Lines.Add(line);
end;

procedure TOFAStudio.SetStatus(const S: string; AOk: Boolean);
begin
  LblStatus.Caption := S;
  if AOk then
    LblStatus.Font.Color := 2575506
  else
    LblStatus.Font.Color := 2500316;
  AddLog(S);
end;

procedure TOFAStudio.LoadPreview(const APath: string);
begin
  try
    if (APath <> '') and FileExists(APath) then
      ImgPreview.Picture.LoadFromFile(APath)
    else
      ImgPreview.Picture.Clear;
  except
    ImgPreview.Picture.Clear;
  end;
end;

procedure TOFAStudio.InitService;
var
  C: TCaptionClient;
begin
  SetStatus('正在查找或启动 ' + CRepoName + ' 服务...', True);
  if not CapEnsureService(GuiExeDir, FEndpoint, FManager, FServiceMsg) then
    begin
      FServiceReady := False;
      SetStatus('服务未就绪: ' + FServiceMsg, False);
      ProgressBusy.Position := 0;
      Exit;
    end;
  C := TCaptionClient.Create(FEndpoint, CAPTION_SERVICE_APP_NAME);
  try
    try
      if not C.Connect then
        begin
          FServiceReady := False;
          SetStatus('连接失败: ' + string(C.LastError.Text), False);
          Exit;
        end;
      try
        FInfo := CapServiceHealth(C);
        if not FInfo.Ok then FInfo := C.Info;
        FML := C.ListModels;
        CapFillModelCombo(CmbModel, FModelIds, FML, CModelId);
        if not FInfo.Ok then
          begin
            FServiceReady := False;
            SetStatus('服务信息读取失败: ' + string(FInfo.ErrorMessage.Text), False);
            Exit;
          end;
        CapClientBye(C, 'studio init', CAPTION_TIMEOUT_FAST_MS);
        FServiceReady := True;
        ProgressBusy.Position := 100;
        MemoInfo.Text := ServiceInfoText(FInfo) + #13#10 + ModelStatusText(FML);
        SetStatus('服务已就绪: default=' + string(FInfo.DefaultModel.Text) + ', models=' + IntToStr(FML.Count), True);
      finally
        C.Disconnect;
      end;
    except
      on e: Exception do
        begin
          FServiceReady := False;
          SetStatus('初始化异常: ' + e.Message, False);
        end;
    end;
  finally
    C.Free;
  end;
end;

procedure TOFAStudio.RefreshServiceInfo;
var
  C: TCaptionClient;
  Info: TCAPTIONServiceInfo;
  ML: TCAPTIONModelList;
  keep: string;
begin
  if not FServiceReady then Exit;
  keep := CapComboModel(CmbModel, FModelIds);
  C := TCaptionClient.Create(FEndpoint, CAPTION_SERVICE_APP_NAME);
  try
    try
      if not C.Connect then Exit;
      try
        Info := C.Info(CAPTION_TIMEOUT_INFO_MS);
        ML := C.ListModels;
        if Info.Ok then FInfo := Info;
        if ML.Ok then FML := ML;
        CapFillModelCombo(CmbModel, FModelIds, FML, keep);
        MemoInfo.Text := ServiceInfoText(FInfo) + #13#10 + ModelStatusText(FML);
        CapClientBye(C, 'studio refresh', CAPTION_TIMEOUT_FAST_MS);
      finally
        C.Disconnect;
      end;
    except
      on e: Exception do begin end;
    end;
  finally
    C.Free;
  end;
end;

procedure TOFAStudio.CmbModelChange(Sender: TObject);
begin
  if (CmbTask.Items.Count > 0) and (CmbTask.ItemIndex < 0) then
    CmbTask.ItemIndex := 0;
  if CmbModel.ItemIndex >= 0 then
    AddLog('已选择模型: ' + CapComboModel(CmbModel, FModelIds));
end;

procedure TOFAStudio.BtnBrowseClick(Sender: TObject);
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
        LoadPreview(EdtImage.Text);
      end;
  finally
    D.Free;
  end;
end;

procedure TOFAStudio.BtnFolderClick(Sender: TObject);
begin
  if EdtImage.Text <> '' then
    OpenFolder(ExtractFileDir(EdtImage.Text))
  else
    OpenFolder(CapAssetsDir);
end;

procedure TOFAStudio.StartRun;
begin
  if FBusy or (FWorker <> nil) then Exit;
  if not FServiceReady then
    begin
      FTotal := 0;
      FPassed := 0;
      MemoResult.Text := '服务尚未就绪，无法描述。';
      SetStatus('服务尚未就绪，无法描述。', False);
      Exit;
    end;
  if (EdtImage.Text = '') or (not FileExists(EdtImage.Text)) then
    begin
      FTotal := 0;
      FPassed := 0;
      MemoResult.Text := '请先选择存在的图片文件。';
      SetStatus('请先选择存在的图片文件。', False);
      Exit;
    end;
  FCaptionImage := EdtImage.Text;
  FCaptionModel := CapComboModel(CmbModel, FModelIds);
  if (CmbTask.ItemIndex >= 0) and (CmbTask.ItemIndex < CmbTask.Items.Count) then
    FCaptionTask := CmbTask.Items[CmbTask.ItemIndex]
  else
    FCaptionTask := CAPTION_TASK_CAPTION;
  SetLength(FJobs, 0);
  AddJob(FJobs, FCaptionModel, FCaptionTask, FCaptionImage);
  FBusy := True;
  BtnRun.Enabled := False;
  BtnBrowse.Enabled := False;
  ProgressBusy.Position := 15;
  FWorker := TCapJobsThread.Create(True);
  FWorker.Endpoint := FEndpoint;
  FWorker.Jobs := FJobs;
  FWorker.Start;
  SetStatus('正在描述: model=' + FCaptionModel + ', task=' + FCaptionTask + ' ...', True);
  TimerPoll.Enabled := True;
end;

procedure TOFAStudio.PollWorker;
var
  w: TCapJobsThread;
  r: TCAPTIONResult;
  n, i: Integer;
  txt: string;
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
  BtnBrowse.Enabled := True;
  ProgressBusy.Position := 100;
  FTotal := 1;
  FPassed := 0;
  n := Length(FResults);
  txt := '';
  for i := 0 to n - 1 do
    begin
      r := FResults[i];
      if r.Ok and (Trim(string(r.Caption.Text)) <> '') then
        begin
          Inc(FPassed);
          txt := txt +
            '状态: 成功' + #13#10 +
            '模型: ' + string(r.Model.Text) + #13#10 +
            '任务: ' + string(r.Task.Text) + #13#10 +
            '描述: ' + string(r.Caption.Text) + #13#10 +
            '推理: ' + FormatFloat('0.00', r.ElapsedMs / 1000.0) + ' s  往返: ' +
              FormatFloat('0.00', r.WallMs / 1000.0) + ' s' + #13#10 +
            '图片: ' + IntToStr(r.ImageWidth) + 'x' + IntToStr(r.ImageHeight) +
              '  设备: ' + string(r.Device.Text);
        end
      else
        begin
          txt := txt + '状态: 失败' + #13#10 + string(r.ErrorCode.Text) + ': ' +
            string(r.ErrorMessage.Text);
        end;
    end;
  MemoResult.Text := txt;
  if FPassed >= FTotal then
    SetStatus('描述完成: ' + string(FResults[0].Caption.Text), True)
  else
    SetStatus('描述失败: ' + w.Msg, False);
  RefreshServiceInfo;
  if FAuto then
    begin
      FAutoPhase := 3;
      FAutoTicks := 0;
    end
  else if not FBusy then
    TimerPoll.Enabled := False;
end;

procedure TOFAStudio.FinishAuto;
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
    '{"name":"model_list","ok":' + BoolJson(FML.Ok) + ',"detail":"' + JsonEsc('models=' + IntToStr(FML.Count)) + '"},' +
    '{"name":"caption","ok":' + BoolJson(FPassed > 0) + ',"detail":"' + JsonEsc(FCaptionModel + ' / ' + FCaptionTask) + '"}' +
    ']}';
  WriteRunLog(logFile, FLog);
  SaveGuiResult(resFile, CDemoName, FCaptionModel, FCaptionTask, FCaptionImage,
    FServiceReady, FServiceMsg, extra, logFile, shot, ResultsJson(FResults), FPassed, FTotal);
  if (FTotal > 0) and (FPassed >= FTotal) then FExitCode := 0 else FExitCode := 1;
  Close;
end;

procedure TOFAStudio.TimerPollTimer(Sender: TObject);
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

procedure TOFAStudio.BtnRunClick(Sender: TObject);
begin
  StartRun;
end;

procedure TOFAStudio.PaintBoxHeaderPaint(Sender: TObject);
begin
  PaintCapHeader(PaintBoxHeader, 0);
end;

end.
