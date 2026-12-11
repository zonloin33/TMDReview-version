@echo off
setlocal
chcp 65001 >nul
set "TMD_DIAG=%~f0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NoLogo -NonInteractive -Command "$ErrorActionPreference='Stop'; $s=[IO.File]::ReadAllText($env:TMD_DIAG,[Text.Encoding]::UTF8); & ([scriptblock]::Create($s.Substring($s.IndexOf('#'+' DIAGNOSTIC BODY'))))"
echo.
pause
exit /b
# DIAGNOSTIC BODY
$ErrorActionPreference='Stop'
$env:PSModulePath=Join-Path $PSHOME 'Modules'
$lines=New-Object 'System.Collections.Generic.List[string]'
function Say([string]$s) {
    $s=$s.Replace($env:USERPROFILE,'%USERPROFILE%')
    $lines.Add($s)
    Write-Host $s
}
function Inspect-File([string]$root) {
    $exe=Join-Path $root 'START.exe'
    Say "확인 경로  $exe"
    try {$item=Get-Item -LiteralPath $exe -Force -ErrorAction Stop}
    catch {Say "파일 정보 확인 실패  $($_.Exception.Message)"; return}
    Say "크기  $($item.Length) 바이트   속성  $($item.Attributes)"
    try { Say "실행기 파일 버전  $($item.VersionInfo.FileVersion)" } catch {Say "버전 확인 실패  $($_.Exception.Message)"}
    try {
        $sha=[Security.Cryptography.SHA256]::Create()
        try {
            $stream=[IO.File]::OpenRead($exe)
            try {$hash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}
            finally {$stream.Dispose()}
        } finally {$sha.Dispose()}
        Say "SHA256  $hash"
        if($hash -eq 'AFC32EAF1F2860A110F0737B0CD2404F281E00854E0C9C86E41BF7C0CA5195FA'){
            Say '공식 0.5.9 설치본의 START.exe와 동일합니다.'
        } else {
            Say '공식 0.5.9 신규 설치본과 다릅니다. 앱 내부 업데이트로 이전 실행기가 남아 있거나 별도 빌드일 수 있습니다.'
        }
    } catch {Say "실행 파일 읽기 실패  $($_.Exception.Message)"}
    try {Say ('서명 상태  '+(Get-AuthenticodeSignature -LiteralPath $exe).Status)}
    catch {Say "서명 확인 실패  $($_.Exception.Message)"}
    try {
        $streams=Get-Item -LiteralPath $exe -Stream * -ErrorAction Stop
        if($streams.Stream -contains 'Zone.Identifier'){
            $zone=Get-Content -LiteralPath $exe -Stream Zone.Identifier | Where-Object {$_ -match '^ZoneId=\d+$'}
            Say "출처 표시 있음  $zone"
        } else {Say '출처 표시 없음'}
    } catch {Say "출처 표시 확인 실패  $($_.Exception.Message)"}
    $id=[Security.Principal.WindowsIdentity]::GetCurrent()
    $ids=@($id.User.Value)+@($id.Groups | ForEach-Object {$_.Value})
    foreach($p in @($root,$exe)) {
        Say "현재 계정 및 소속 그룹과 관련된 권한  $([IO.Path]::GetFileName($p))"
        try {
            $acl=(Get-Item -LiteralPath $p -Force).GetAccessControl()
            $matchesCount=0
            foreach($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
                if($ids -notcontains $rule.IdentityReference.Value){continue}
                $matchesCount++
                $who=if($rule.IdentityReference.Value -eq $id.User.Value){'본인'}else{'그룹'}
                Say "  $who  $($rule.AccessControlType)  $($rule.FileSystemRights)  상속=$($rule.IsInherited)  $($rule.PropagationFlags)"
            }
            if(!$matchesCount){Say '  일치하는 권한 항목 없음'}
        } catch {Say "권한 조회 실패  $($_.Exception.Message)"}
    }
}
function Inspect-Events([string]$channel,[int[]]$ids) {
    Say "기록  $channel"
    $count=0
    try {
        $filter=@{LogName=$channel; StartTime=(Get-Date).AddDays(-3); Id=$ids}
        Get-WinEvent -FilterHashtable $filter -ErrorAction Stop | ForEach-Object {
            $xml=$_.ToXml()
            if ($xml -match '(?i)TMDReview[\\/]START\.EXE(?:[^a-z0-9]|$)') {
                $count++
                if($count -le 10) {
                    $kind=switch ($_.Id) {
                        8004 {'AppLocker 실행 차단'}
                        3077 {'App Control 실행 차단'}
                        8003 {'감사 기록'}
                        3076 {'감사 기록'}
                        1116 {'Defender 탐지'}
                        1117 {'Defender 조치 기록'}
                        1121 {'Defender 차단 기록'}
                        1122 {'감사 기록'}
                        default {'관련 기록, 세부 내용 확인 필요'}
                    }
                    Say "  $($_.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss'))  ID=$($_.Id)  $kind  기록 번호=$($_.RecordId)"
                }
            }
        }
        Say "  경로 일치 $count 건 (최근 최대 10건 표시)"
    } catch {
        if($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*'){Say '  조회 조건에 맞는 이벤트 없음'}
        else {Say "  조회 불가  $($_.Exception.Message)"}
    }
}
# MAIN
try {
    Say "TMD 도면검토 실행 점검  $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Say '실행기와 보안 설정을 변경하지 않습니다. 최근 3일의 관련 기록을 확인합니다.'
    $root=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\TMDReview'
    Inspect-File $root
    Inspect-Events 'Microsoft-Windows-AppLocker/EXE and DLL' @(8003,8004)
    Inspect-Events 'Microsoft-Windows-CodeIntegrity/Operational' @(3033,3034,3076,3077)
    Inspect-Events 'Microsoft-Windows-Windows Defender/Operational' @(1116,1117,1121,1122)
    Inspect-Events 'Application' @(865,866,867,868,1000,1026)
    Say '관련 기록이 없어도 사내 보안 프로그램 차단이나 권한 문제는 남을 수 있습니다.'
} catch {Say "점검 중 오류  $($_.Exception.Message)"}
$written=$false
foreach($dir in @((Split-Path -LiteralPath $env:TMD_DIAG),[IO.Path]::GetTempPath())) {
    try {
        $file=Join-Path $dir ('TMD_start_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'.txt')
        [IO.File]::WriteAllLines($file,$lines.ToArray(),[Text.Encoding]::UTF8)
        Write-Host "결과 파일  $file"
        $written=$true
        break
    } catch {Write-Host "저장 실패  $dir"}
}
if(!$written){Write-Host '화면을 촬영해 주세요.'}

