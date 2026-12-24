fnm env --use-on-cd --shell powershell | Out-String | Invoke-Expression

$aliasesPath = Join-Path $HOME '.aliases'
if (Test-Path -LiteralPath $aliasesPath -PathType Container) {
  Get-ChildItem -LiteralPath $aliasesPath -Filter '*.ps1' -File |
    Sort-Object Name |
    ForEach-Object {
      . $_.FullName
    }
}
else {
  Write-Warning "Aliases directory not found: $aliasesPath"
}

function foobar { foobar_templates @args }

function gis { git status @args }

Remove-Item Alias:gcm -Force
function gcm {
    param(
        [Parameter(Mandatory=$true, Position=0)]
        [string]$Message
    )
    git commit -m $Message
}

function d { git diff @args }
function ad { git add @args }
function c { git checkout @args }

function glg { git log --graph --branches --tags --remotes --oneline --decorate @args }

function gam {
    git add -A
    git commit --amend --reset-author
}

function prompt {
    # Render the prompt text in color WITHOUT creating a newline
    Write-Host "PS $($PWD)> " -NoNewline -ForegroundColor Cyan

    # IMPORTANT: return a string so PowerShell considers the prompt "drawn"
    return " "
}

# alias to the winget version of edit if it's installed
if (Test-Path -LiteralPath "$env:LOCALAPPDATA\Microsoft\WinGet\Links\edit.exe" -PathType Leaf) {
    Set-Alias -Name edit -Value "$env:LOCALAPPDATA\Microsoft\WinGet\Links\edit.exe"
}

function az-work() {
  $env:AZURE_CONFIG_DIR = "C:/l/.azure_work"
#   "/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" \
#     --profile-directory="[EDGE_BROWSER_PROFILE_NAME]" \
#     https://microsoft.com/devicelogin &
  az login --use-device-code
}

function az-demo() {
  $env:AZURE_CONFIG_DIR = "C:/l/.azure_demo"
  az login --use-device-code
}

# $env:AZURE_CONFIG_DIR = "C:/l/.azure_work"
# $env.AZURE_CONFIG_DIR = "C:/l/.azure_demo"
