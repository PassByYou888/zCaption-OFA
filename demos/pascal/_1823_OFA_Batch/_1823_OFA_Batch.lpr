program _1823_OFA_Batch;
{ _1823_OFA_Batch - zCaption-OFA Batch (Lazarus + FPC + LCL).
  UI is defined in the paired .lfm design file; this program only boots it.
  Command line: --auto  --endpoint=ipc:caption  --shot=<png path> }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Interfaces, Forms, CapOFABatch;
{$R *.res}

var
  OFABatchForm: TOFABatch;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'OFA Lantern · 批量描述队列 / Batch';
  Application.CreateForm(TOFABatch, OFABatchForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.
