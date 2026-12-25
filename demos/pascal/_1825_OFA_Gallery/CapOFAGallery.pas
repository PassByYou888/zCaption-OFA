unit CapOFAGallery;
{ ============================================================================
  zCaption-OFA - OFA Lantern · 图库浏览描述 / Gallery
  Folder gallery: click a thumbnail name, see the photo and its caption.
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
  TOFAGallery = class(TForm)
    PnlHeader: TPanel;
    PaintBoxHeader: TPaintBox;
    LblTitle: TLabel;
    LblBadge: TLabel;
    LblPurpose: TLabel;
    PnlMain: TPanel;
    PnlBar: TPanel;
    LblDirCap: TLabel;
    EdtDir: TEdit;
    BtnBrowseDir: TButton;
    CmbModel: TComboBox;
    BtnRun: TButton;
    LblStatus: TLabel;
    PnlBody: TPanel;
    PnlList: TPanel;
    LstGallery: TListBox;
    PnlImage: TPanel;
    ImgPreview: TImage;
    PnlLog: TPanel;
    LblLogCap: TLabel;
    MemoLog: TMemo;
    PnlDesc: TPanel;
    LblDescCap: TLabel;
    MemoDesc: TMemo;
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
    FSelIndex: Integer;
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
    procedure BtnBrowseDirClick(Sender: TObject);
    procedure LstGalleryClick(Sender: TObject);
    procedure BtnRunClick(Sender: TObject);
    procedure PaintBoxHeaderPaint(Sender: TObject);
  private
    procedure InitService;
    procedure LoadFolder(const ADir: string);
    procedure SelectIndex(const AIdx: Integer);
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
  CDemoName = 'gallery';
  CModelId = 'ofa-cn-base';

procedure TOFAGallery.FormCreate(Sender: TObject);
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
  FSelIndex := -1;
  FPassed := 0;
  FTotal := 0;
  MemoLog.Clear;
  MemoDesc.Clear;
  LoadFolder(CmdValue('dir', CapAssetsDir));
end;

procedure TOFAGallery.FormShow(Sender: TObject);
begin
  if not FInitDone then
    TimerPoll.Enabled := True;
end;

procedure TOFAGallery.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FWorker <> nil then
    begin
      FWorker.Terminate;
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  GDemoExitCode := FExitCode;
end;

procedure TOFAGallery.FormDestroy(Sender: TObject);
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

procedure TOFAGallery.AddLog(const S: string);
var
  line: string;
begin
  line := FormatDateTime('hh:nn:ss', Now) + '  ' + S;
  FLog := FLog + line + #13#10;
  MemoLog.Lines.Add(line);
end;

procedure TOFAGallery.LoadFolder(const ADir: string);
var
  L: TStringList;
  i: Integer;
begin
  EdtDir.Text := IncludeTrailingPathDelimiter(ADir);
  FImages.Clear;
  LstGallery.Items.Clear;
  L := ListImages(ADir);
  try
    for i := 0 to L.Count - 1 do
      begin
        FImages.Add(IncludeTrailingPathDelimiter(ADir) + L[i]);
        LstGallery.Items.Add(L[i]);
      end;
  finally
    L.Free;
  end;
  LblStatus.Caption := '图库: ' + IntToStr(FImages.Count) + ' 张图片';
  AddLog('folder=' + EdtDir.Text + ' images=' + IntToStr(FImages.Count));
  if FImages.Count > 0 then
    SelectIndex(0);
end;

procedure TOFAGallery.SelectIndex(const AIdx: Integer);
begin
  if (AIdx < 0) or (AIdx >= FImages.Count) then Exit;
  FSelIndex := AIdx;
  LstGallery.ItemIndex := AIdx;
  try
    ImgPreview.Picture.LoadFromFile(FImages[AIdx]);
  except
    ImgPreview.Picture.Clear;
  end;
end;

procedure TOFAGallery.InitService;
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
        CapFillModelCombo(CmbModel, FModelIds, FML, CModelId);
        if not FInfo.Ok then
          begin
            FServiceReady := False;
            LblStatus.Caption := '服务信息读取失败: ' + string(FInfo.ErrorMessage.Text);
            Exit;
          end;
        CapClientBye(C, 'gallery init', CAPTION_TIMEOUT_FAST_MS);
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

procedure TOFAGallery.BtnBrowseDirClick(Sender: TObject);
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

procedure TOFAGallery.LstGalleryClick(Sender: TObject);
begin
  if LstGallery.ItemIndex >= 0 then
    begin
      SelectIndex(LstGallery.ItemIndex);
      if not FAuto then
        MemoDesc.Text := '已选择: ' + ExtractFileName(FImages[FSelIndex]) + #13#10 +
          '点击 [描述所选图片] 生成描述。';
    end;
end;

procedure TOFAGallery.StartRun;
begin
  if FBusy or (FWorker <> nil) then Exit;
  FPassed := 0;
  FTotal := 1;
  if FSelIndex < 0 then
    begin
      FTotal := 0;
      LblStatus.Caption := '请先选择一张图片。';
      Exit;
    end;
  if not FServiceReady then
    begin
      LblStatus.Caption := '服务尚未就绪，无法描述。';
      FPassed := 0;
      Exit;
    end;
  FCaptionImage := FImages[FSelIndex];
  FCaptionModel := CapComboModel(CmbModel, FModelIds);
  SetLength(FJobs, 0);
  AddJob(FJobs, FCaptionModel, CAPTION_TASK_CAPTION, FCaptionImage);
  FBusy := True;
  BtnRun.Enabled := False;
  FWorker := TCapJobsThread.Create(True);
  FWorker.Endpoint := FEndpoint;
  FWorker.Jobs := FJobs;
  FWorker.Start;
  LblStatus.Caption := '正在描述: ' + ExtractFileName(FCaptionImage) + ' ...';
  AddLog(LblStatus.Caption);
  TimerPoll.Enabled := True;
end;

procedure TOFAGallery.PollWorker;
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
  BtnRun.Enabled := True;
  FTotal := 1;
  FPassed := 0;
  if Length(FResults) > 0 then
    begin
      r := FResults[0];
      if r.Ok and (Trim(string(r.Caption.Text)) <> '') then
        begin
          Inc(FPassed);
          MemoDesc.Text := string(r.Caption.Text) + #13#10 + #13#10 +
            '模型: ' + string(r.Model.Text) + '  任务: ' + string(r.Task.Text) + #13#10 +
            '耗时: ' + FormatFloat('0.00', r.ElapsedMs / 1000.0) + ' s' + #13#10 +
            '图片: ' + IntToStr(r.ImageWidth) + 'x' + IntToStr(r.ImageHeight);
          LblStatus.Caption := '描述完成: ' + ExtractFileName(FCaptionImage);
        end
      else
        begin
          MemoDesc.Text := '失败: ' + string(r.ErrorCode.Text) + ': ' + string(r.ErrorMessage.Text);
          LblStatus.Caption := '描述失败: ' + string(r.ErrorCode.Text);
        end;
    end;
  AddLog(LblStatus.Caption);
  if FAuto then
    begin
      FAutoPhase := 3;
      FAutoTicks := 0;
    end
  else if not FBusy then
    TimerPoll.Enabled := False;
end;

procedure TOFAGallery.FinishAuto;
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
    '{"name":"gallery_count","ok":' + BoolJson(FImages.Count > 0) + ',"detail":"' + JsonEsc('images=' + IntToStr(FImages.Count)) + '"}' +
    ']}';
  WriteRunLog(logFile, FLog);
  SaveGuiResult(resFile, CDemoName, FCaptionModel, CAPTION_TASK_CAPTION, FCaptionImage,
    FServiceReady, FServiceMsg, extra, logFile, shot, ResultsJson(FResults), FPassed, FTotal);
  if (FTotal > 0) and (FPassed >= FTotal) then FExitCode := 0 else FExitCode := 1;
  Close;
end;

procedure TOFAGallery.TimerPollTimer(Sender: TObject);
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
          if FImages.Count > 0 then SelectIndex(0);
          StartRun;
        end;
    2:
      ;
    3:
      if FAutoTicks >= 12 then FinishAuto;
  end;
end;

procedure TOFAGallery.BtnRunClick(Sender: TObject);
begin
  StartRun;
end;

procedure TOFAGallery.PaintBoxHeaderPaint(Sender: TObject);
begin
  PaintCapHeader(PaintBoxHeader, 1);
end;

end.
