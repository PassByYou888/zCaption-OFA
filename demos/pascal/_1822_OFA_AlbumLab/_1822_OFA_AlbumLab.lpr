program _1822_OFA_AlbumLab;
{ _1822_OFA_AlbumLab - zCaption-OFA AlbumLab (Lazarus + FPC + LCL).
  UI is defined in the paired .lfm design file; this program only boots it.
  Command line: --auto  --endpoint=ipc:caption  --shot=<png path> }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Interfaces, Forms, CapOFAAlbumLab;

var
  OFAAlbumLabForm: TOFAAlbumLab;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := False;
  Application.Initialize;
  Application.Title := 'OFA Lantern · 相册说明 / AlbumLab';
  Application.CreateForm(TOFAAlbumLab, OFAAlbumLabForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.
