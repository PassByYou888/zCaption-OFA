program _1825_OFA_Gallery;
{ _1825_OFA_Gallery - zCaption-OFA Gallery (Lazarus + FPC + LCL).
  UI is defined in the paired .lfm design file; this program only boots it.
  Command line: --auto  --endpoint=ipc:caption  --shot=<png path> }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Interfaces, Forms, CapOFAGallery;
{$R *.res}

var
  OFAGalleryForm: TOFAGallery;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'OFA Lantern · 图库浏览描述 / Gallery';
  Application.CreateForm(TOFAGallery, OFAGalleryForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.
