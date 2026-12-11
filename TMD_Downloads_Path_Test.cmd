@echo off
setlocal
chcp 65001 >nul
set "TMD_PATH_TEST_DIR=%~dp0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
  "$ErrorActionPreference='Stop'; $lines=New-Object 'System.Collections.Generic.List[string]';" ^
  "function Note([string]$line) { $lines.Add($line); Write-Host $line }" ^
  "function Test-Location([string]$label,[string]$parent) {" ^
  "  $root=Join-Path $parent 'TMDReview'; Note ''; Note ('['+$label+'] '+$root);" ^
  "  $stage=Join-Path $root ('.setup-path-test-'+[Guid]::NewGuid().ToString('N')); $fresh=Join-Path $stage 'first.txt'; $dest=Join-Path $root ('path-test-'+[Guid]::NewGuid().ToString('N')+'.txt'); $replacement=Join-Path $stage 'replacement.txt'; $backup=Join-Path $stage 'backup.txt';" ^
  "  $createdRoot=$false; $createdStage=$false; $moved=$false; $ok=$false;" ^
  "  try {" ^
  "    $step='상위 폴더 확인'; if (![IO.Directory]::Exists($parent)) { throw ('상위 폴더에 접근할 수 없습니다. '+$parent) }" ^
  "    $step='대상 폴더 생성'; if (!(Test-Path -LiteralPath $root)) { [void](New-Item -ItemType Directory -Path $root); $createdRoot=$true }" ^
  "    $step='임시 폴더 생성'; [void](New-Item -ItemType Directory -Path $stage); $createdStage=$true;" ^
  "    $step='임시 파일 쓰기'; [IO.File]::WriteAllText($fresh,'TMD path test 1');" ^
  "    $step='대상 폴더로 파일 이동'; [IO.File]::Move($fresh,$dest); $moved=$true;" ^
  "    $step='기존 파일 교체'; [IO.File]::WriteAllText($replacement,'TMD path test 2'); [IO.File]::Replace($replacement,$dest,$backup);" ^
  "    $step='결과 읽기'; if (([IO.File]::ReadAllText($dest) -ne 'TMD path test 2') -or ([IO.File]::ReadAllText($backup) -ne 'TMD path test 1')) { throw '교체 후 파일 내용이 예상과 다릅니다.' }" ^
  "    $ok=$true; Note '성공 - 임시 파일 쓰기, 이동, 교체, 읽기 완료';" ^
  "  } catch {Note ('실패 단계 - '+$step); Note ($_.Exception.GetBaseException().Message)}" ^
  "  finally {" ^
  "    try { if ($moved) {[IO.File]::Delete($dest)}; if ($createdStage) {foreach ($file in @($fresh,$replacement,$backup)){[IO.File]::Delete($file)}; [IO.Directory]::Delete($stage,$false)}; if ($createdRoot) {[IO.Directory]::Delete($root,$false)} }" ^
  "    catch {Note ('임시 파일 정리 확인 필요 - '+$_.Exception.GetBaseException().Message)}" ^
  "  }; return $ok" ^
  "}" ^
  "Note '도면검토 설치 경로 점검 (텍스트 파일 사용)'; Note (Get-Date -Format 'yyyy-MM-dd HH:mm:ss');" ^
  "$localOK=$false; $downloadOK=$false;" ^
  "try { $base=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs'; $localOK=Test-Location '기존 설치 경로' $base } catch {Note ('기존 경로 확인 실패 - '+$_.Exception.GetBaseException().Message)}" ^
  "try { $guid='{374DE290-123F-4565-9164-39C4925E467B}'; $key=Get-Item -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'; $download=$key.GetValue($guid); if (!$download) {$folder=(New-Object -ComObject Shell.Application).NameSpace('shell:Downloads'); $download=$folder.Self.Path}; if (!$download -or ![IO.Path]::IsPathRooted($download)) {throw '다운로드 폴더 경로를 찾지 못했습니다.'}; $downloadOK=Test-Location '다운로드 설치 경로' $download } catch {Note ('다운로드 경로 확인 실패 - '+$_.Exception.GetBaseException().Message)}" ^
  "Note ''; if ($localOK -and $downloadOK){Note '두 폴더 모두 일반 파일 작업에 성공했습니다. 알약 탐지 기록과 설치 오류의 파일 경로를 확인하세요.'} elseif ($downloadOK){Note '다운로드 폴더에서 일반 파일 작업에 성공했습니다. 기존 경로의 실패 단계와 오류를 확인하세요.'} else {Note '다운로드 폴더에서 점검을 완료하지 못했습니다. 위 오류를 확인하세요.'};" ^
  "$name='TMD_path_'+[Guid]::NewGuid().ToString('N').Substring(0,8)+'.txt'; $saved=$false; foreach ($dir in @($env:TMD_PATH_TEST_DIR,[IO.Path]::GetTempPath())) {try {$report=Join-Path $dir $name; [IO.File]::WriteAllLines($report,$lines.ToArray(),[Text.Encoding]::UTF8); Write-Host ('결과 파일  '+$report); $saved=$true; break} catch {}}; if (!$saved){Write-Host '결과 파일을 저장할 수 없습니다. 화면을 촬영해 주세요.'}"
echo.
pause
