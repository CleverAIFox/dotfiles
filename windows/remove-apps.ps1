# 기본 앱 제거 — 2026-12-04 수정본
# 인코딩: UTF-8 with BOM. Windows PowerShell 5.1은 BOM이 없으면 한글을 CP949로 읽어 깨진다.
# 문자열 안 변수 뒤에 한글이 바로 오면 변수 이름으로 읽히므로 $(변수) 형태로 쓴다.
#
# 기본은 "미리 보기"다. 무엇을 지울지만 보여 주고 아무것도 지우지 않는다.
#   미리 보기: powershell -ExecutionPolicy Bypass -File .\remove-apps.ps1
#   실제 제거: powershell -ExecutionPolicy Bypass -File .\remove-apps.ps1 -Apply
#
# 지운 앱은 Microsoft Store에서 언제든 다시 설치할 수 있다.
# Microsoft Store, 앱 설치 관리자(winget), Windows 보안, 프레임워크 패키지는 목록에 넣지 않는다.

param([switch]$Apply)

$targets = @(
    'Clipchamp.Clipchamp'                      # Clipchamp
    'Microsoft.BingNews'                       # 뉴스
    'Microsoft.BingWeather'                    # 날씨
    'Microsoft.MicrosoftSolitaireCollection'   # Solitaire
    'Microsoft.GamingApp'                      # Xbox 앱
    'Microsoft.XboxGamingOverlay'              # Xbox Game Bar
    'Microsoft.Todos'                          # To Do
    'Microsoft.WindowsFeedbackHub'             # 피드백 허브
    'Microsoft.GetHelp'                        # 도움 받기
    'Microsoft.Getstarted'                     # 팁, 시작
    'MSTeams'                                  # Teams(무료)
    'Microsoft.OutlookForWindows'              # 새 Outlook
    'Microsoft.YourPhone'                      # 휴대폰과 연결
    'Microsoft.PowerAutomateDesktop'           # Power Automate
    'MicrosoftCorporationII.MicrosoftFamily'   # 가족
    'Microsoft.MicrosoftOfficeHub'             # Microsoft 365 허브
    'Microsoft.Copilot'                        # Copilot
    'MicrosoftCorporationII.QuickAssist'       # 빠른 지원
    'Microsoft.MicrosoftStickyNotes'           # 스티커 메모
    'Microsoft.Windows.Photos'                 # 사진 → ImageGlass
    'Microsoft.WindowsCamera'                  # 카메라
    'Microsoft.WindowsSoundRecorder'           # 녹음기
    'Microsoft.ZuneMusic'                      # 미디어 플레이어 → VLC
    'Microsoft.Paint'                          # 그림판
    'Microsoft.WindowsMaps'                    # 지도
    # 2026-12-04 추가 (X1~X8)
    'Microsoft.BingSearch'                     # X1 빙 검색
    'MicrosoftWindows.Client.WebExperience'    # X2 위젯 보드
    'Microsoft.WidgetsPlatformRuntime'         # X3 위젯 실행 기반
    'MicrosoftWindows.CrossDevice'             # X4 휴대폰 연결 보조
    'Microsoft.Xbox.TCUI'                      # X5 Xbox 화면 구성 요소
    'Microsoft.XboxSpeechToTextOverlay'        # X6 Xbox 음성 자막
    'Microsoft.XboxIdentityProvider'           # X7 Xbox 계정 로그인 (Store·Game Pass 게임에 필요)
    'Microsoft.WindowsAlarms'                  # X8 알람 및 시계
)

$found = 0
$missing = @()
foreach ($name in $targets) {
    $pkgs = Get-AppxPackage -Name $name -ErrorAction SilentlyContinue
    if (-not $pkgs) { $missing += $name; continue }
    foreach ($p in $pkgs) {
        $found++
        if ($Apply) {
            Write-Host "제거: $($p.Name)"
            Remove-AppxPackage -Package $p.PackageFullName
        } else {
            Write-Host "제거 예정: $($p.Name)"
        }
    }
}

Write-Host ""
Write-Host "목록 $($targets.Count)개 중 설치돼 있던 것 $($found)개, 없던 것 $($missing.Count)개"
if ($missing.Count -gt 0) {
    Write-Host "없던 것(이 판에는 기본 설치가 아니거나 이름이 바뀜):"
    $missing | ForEach-Object { Write-Host "  $_" }
}
if (-not $Apply) { Write-Host ""; Write-Host "미리 보기였다. 실제로 지우려면 -Apply를 붙여 다시 실행한다." }
