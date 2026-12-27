unit CapOFAWordBoard;
{ ============================================================================
  zCaption-OFA - OFA Lantern · 描述词板 / WordBoard
  Caption a folder, then turn every caption into a token board (Latin words
  and CJK character bigrams, counted and ranked).
  All controls live in the paired .lfm design file.
  ============================================================================ }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Grids, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Caption.Types, Caption.Client, Caption.Service.Manager, CaptionDemo.Kit,
  CaptionGui.Core, CaptionGui.Theme;

var
  GDemoExitCode: Integer = 1;

type
  TOFAWordBoard = class(TForm)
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
    PnlLines: TPanel;
    LblLinesCap: TLabel;
    MemoLines: TMemo;
    PnlWords: TPanel;
    LblWordsCap: TLabel;
    GridWords: TStringGrid;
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
    procedure TokenizeCaption(const S: string; Bag: TStringList);
    procedure BuildWordBoard;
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
  CDemoName = 'wordboard';
  CModelId = 'ofa-cn-base';

procedure TOFAWordBoard.FormCreate(Sender: TObject);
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
  MemoLog.Clear;
  MemoLines.Clear;
  GridWords.ColCount := 3;
  GridWords.RowCount := 1;
  GridWords.FixedRows := 0;
  GridWords.FixedCols := 0;
  GridWords.ColWidths[0] := 170;
  GridWords.ColWidths[1] := 70;
  GridWords.ColWidths[2] := 80;
  GridWords.Cells[0, 0] := '词条';
  GridWords.Cells[1, 0] := '次数';
  GridWords.Cells[2, 0] := '占比';
  LoadFolder(CmdValue('dir', CapAssetsDir));
end;

procedure TOFAWordBoard.FormShow(Sender: TObject);
begin
  if not FInitDone then
    TimerPoll.Enabled := True;
end;

procedure TOFAWordBoard.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FWorker <> nil then
    begin
      FWorker.Terminate;
      FWorker.WaitFor;
      FreeAndNil(FWorker);
    end;
  GDemoExitCode := FExitCode;
end;

procedure TOFAWordBoard.FormDestroy(Sender: TObject);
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

procedure TOFAWordBoard.AddLog(const S: string);
var
  line: string;
begin
  line := FormatDateTime('hh:nn:ss', Now) + '  ' + S;
  FLog := FLog + line + #13#10;
  MemoLog.Lines.Add(line);
end;

procedure TOFAWordBoard.LoadFolder(const ADir: string);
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

procedure TOFAWordBoard.InitService;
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
        CapClientBye(C, 'wordboard init', CAPTION_TIMEOUT_FAST_MS);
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

procedure TOFAWordBoard.BtnBrowseDirClick(Sender: TObject);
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

procedure TOFAWordBoard.BtnFolderClick(Sender: TObject);
begin
  OpenFolder(GuiExeDir);
end;

procedure TOFAWordBoard.TokenizeCaption(const S: string; Bag: TStringList);
var
  i, j, k, n: Integer;
  tok, run: string;
  c: Char;
begin
  tok := '';
  for i := 1 to Length(S) do
    begin
      c := S[i];
      if (c in ['A'..'Z', 'a'..'z', '0'..'9']) then
        tok := tok + LowerCase(c)
      else
        begin
          if Length(tok) >= 3 then Bag.Add(tok);
          tok := '';
        end;
    end;
  if Length(tok) >= 3 then Bag.Add(tok);

  i := 1;
  while i <= Length(S) do
    begin
      if (Ord(S[i]) >= $E4) and (i + 2 <= Length(S)) then
        begin
          j := i;
          run := '';
          while (j + 2 <= Length(S)) and (Ord(S[j]) >= $E4) do
            begin
              run := run + Copy(S, j, 3);
              Inc(j, 3);
            end;
          n := Length(run) div 3;
          for k := 1 to n - 1 do
            Bag.Add(Copy(run, (k - 1) * 3 + 1, 6));
          i := j;
        end
      else
        Inc(i);
    end;
end;

procedure TOFAWordBoard.BuildWordBoard;
var
  bag, outLines: TStringList;
  i, j, k, n, bestIdx, total, rows: Integer;
  toks: array of string;
  counts: array of Integer;
  forder: TextFile;
begin
  GridWords.RowCount := 1;
  GridWords.Cells[0, 0] := '词条';
  GridWords.Cells[1, 0] := '次数';
  GridWords.Cells[2, 0] := '占比';
  bag := TStringList.Create;
  outLines := TStringList.Create;
  try
    for i := 0 to High(FResults) do
      if FResults[i].Ok then
        TokenizeCaption(string(FResults[i].Caption.Text), bag);
    total := bag.Count;
    bag.CustomSort(@CapByteNameCmp);
    SetLength(toks, 0);
    SetLength(counts, 0);
    i := 0;
    while i < bag.Count do
      begin
        j := i;
        while (j < bag.Count) and (bag[j] = bag[i]) do Inc(j);
        n := Length(toks);
        SetLength(toks, n + 1);
        SetLength(counts, n + 1);
        toks[n] := bag[i];
        counts[n] := j - i;
        i := j;
      end;
    rows := 0;
    for k := 1 to 20 do
      begin
        bestIdx := -1;
        for i := 0 to High(counts) do
          if (counts[i] >= 0) and ((bestIdx < 0) or (counts[i] > counts[bestIdx])) then
            bestIdx := i;
        if bestIdx < 0 then Break;
        if counts[bestIdx] <= 0 then Break;
        rows := rows + 1;
        j := GridWords.RowCount;
        GridWords.RowCount := j + 1;
        GridWords.Cells[0, j] := toks[bestIdx];
        GridWords.Cells[1, j] := IntToStr(counts[bestIdx]);
        if total > 0 then
          GridWords.Cells[2, j] := FormatFloat('0.0', counts[bestIdx] * 100.0 / total) + '%'
        else
          GridWords.Cells[2, j] := '0%';
        outLines.Add(toks[bestIdx] + #9 + IntToStr(counts[bestIdx]));
        counts[bestIdx] := -1;
      end;
    AssignFile(forder, CapSideFile('_wordboard.txt'));
    try
      Rewrite(forder);
      for i := 0 to outLines.Count - 1 do
        WriteLn(forder, outLines[i]);
      CloseFile(forder);
    except
    end;
    AddLog('wordboard: tokens=' + IntToStr(total) + ', unique=' + IntToStr(Length(toks)) + ', rows=' + IntToStr(rows));
  finally
    outLines.Free;
    bag.Free;
  end;
end;

procedure TOFAWordBoard.StartRun;
var
  i: Integer;
begin
  if FBusy or (FWorker <> nil) then Exit;
  FPassed := 0;
  FTotal := FImages.Count;
  if not FServiceReady then
    begin
      FPassed := 0;
      LblStatus.Caption := '服务尚未就绪，无法生成词板。';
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
  LblStatus.Caption := '词板生成中: ' + IntToStr(FTotal) + ' 张 ...';
  AddLog(LblStatus.Caption);
  TimerPoll.Enabled := True;
end;

procedure TOFAWordBoard.PollWorker;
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
  FTotal := Length(FResults);
  FPassed := 0;
  MemoLines.Clear;
  for i := 0 to High(FResults) do
    begin
      r := FResults[i];
      if r.Ok and (Trim(string(r.Caption.Text)) <> '') then
        begin
          Inc(FPassed);
          MemoLines.Lines.Add(ExtractFileName(FJobs[i].Image) + ': ' + string(r.Caption.Text));
        end
      else
        MemoLines.Lines.Add(ExtractFileName(FJobs[i].Image) + ': FAIL ' + string(r.ErrorCode.Text));
    end;
  BuildWordBoard;
  LblStatus.Caption := '词板完成: ' + IntToStr(FPassed) + '/' + IntToStr(FTotal);
  AddLog(LblStatus.Caption);
  if FAuto then
    begin
      FAutoPhase := 3;
      FAutoTicks := 0;
    end
  else if not FBusy then
    TimerPoll.Enabled := False;
end;

procedure TOFAWordBoard.FinishAuto;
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
    '{"name":"word_rows","ok":' + BoolJson(GridWords.RowCount > 1) + ',"detail":"' + JsonEsc('rows=' + IntToStr(GridWords.RowCount - 1)) + '"}' +
    ']}';
  WriteRunLog(logFile, FLog);
  SaveGuiResult(resFile, CDemoName, FCaptionModel, CAPTION_TASK_CAPTION, FCaptionImage,
    FServiceReady, FServiceMsg, extra, logFile, shot, ResultsJson(FResults), FPassed, FTotal);
  if (FTotal > 0) and (FPassed >= FTotal) then FExitCode := 0 else FExitCode := 1;
  Close;
end;

procedure TOFAWordBoard.TimerPollTimer(Sender: TObject);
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

procedure TOFAWordBoard.BtnRunClick(Sender: TObject);
begin
  StartRun;
end;

procedure TOFAWordBoard.PaintBoxHeaderPaint(Sender: TObject);
begin
  PaintCapHeader(PaintBoxHeader, 2);
end;

end.
