# 윈도우 손 설정 확인 — windows-checklist.md의 H 항목을 기대값과 비교만 한다. 아무것도 바꾸지 않는다.
# 인코딩: UTF-8 with BOM (Windows PowerShell 5.1이 한글을 깨뜨리지 않게).
# 사용(관리자 PowerShell): powershell -ExecutionPolicy Bypass -File .\check-manual.ps1
# 출력: OK(맞음) / 틀림(고칠 것) / 눈(명령으로 못 보는 항목, 화면에서 확인)
# "실기 검증 전" 표시가 붙은 줄은 출처 문서로만 확인했다. 첫 실행에서 결과가 이상하면 그 줄을 고친다.

$fail = 0
function Ok($m)  { Write-Host "OK   $m" }
function Bad($m) { Write-Host "틀림 $m"; $script:fail++ }
function Eye($m) { Write-Host "눈   $m" }
function Chk($id, $msg, [scriptblock]$test) {
    try { if (& $test) { Ok "$id $msg" } else { Bad "$id $msg" } } catch { Bad "$id $msg ($($_.Exception.Message))" }
}

$VerifiedVersion = '26H2'
$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$ver = "$($cv.DisplayVersion) 빌드 $($cv.CurrentBuild).$($cv.UBR)"
if ($cv.DisplayVersion -eq $VerifiedVersion) { Ok "H0 Windows 11 $ver" } else { Bad "H0 Windows 11 $ver — 검증한 판 $($VerifiedVersion)와 다름. 체크리스트의 '판이 바뀌었을 때' 절차를 따른다" }

Chk 'H1' '정품 인증' { @(Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" | Where-Object LicenseStatus -eq 1).Count -ge 1 }
Eye 'H2 설정 > Windows 업데이트가 "최신 상태"인지 (빌드는 H0 줄에 찍힘)'
Chk 'H3' 'TPM 준비됨' { (Get-Tpm).TpmReady }
Chk 'H3' '보안 부팅 켜짐' { Confirm-SecureBootUEFI }
Chk 'H3' 'C: 드라이브 암호화 보호 켜짐' { (Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume -Filter "DriveLetter='C:'").ProtectionStatus -eq 1 }  # 실기 검증 전
Eye 'H4 로그인 옵션에 PIN(Windows Hello)이 설정돼 있는지'
Chk 'H5' 'Defender 실시간 보호' { (Get-MpComputerStatus).RealTimeProtectionEnabled }
Eye 'H6 (Lenovo 기기만) Lenovo Vantage에서 배터리 보호(Conservation) 모드가 켜져 있는지'
Eye 'H7 Chrome이 로그인·동기화 중인지'
Chk 'H8' '볼트 받음' { Test-Path "$HOME\dev\vault\.git" }
Chk 'H8' 'gh 로그인' { gh auth status *> $null; $LASTEXITCODE -eq 0 }

Write-Host ""
Write-Host "틀림 $($fail)개"
if ($fail -gt 0) { exit 1 }
