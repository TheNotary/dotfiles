function ggrab {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Url
    )

    $startedAt = Get-Date
    $concurrency = if ($env:GGRAB_CONCURRENCY) { $env:GGRAB_CONCURRENCY } else { '20' }

    if ([string]::IsNullOrWhiteSpace($Url)) {
        Write-Error 'Usage: ggrab <github-folder-url>'
        return 1
    }

    if ($concurrency -notmatch '^[1-9][0-9]*$') {
        Write-Error 'GGRAB_CONCURRENCY must be a positive integer'
        return 1
    }

    $gh = Get-Command gh -ErrorAction SilentlyContinue
    if (-not $gh) {
        Write-Error 'ggrab requires the GitHub CLI (gh) to be installed and available on PATH'
        return 1
    }
    $ghPath = if ($gh.Source) { $gh.Source } else { $gh.Name }

    $match = [regex]::Match(
        $Url,
        '^https://github\.com/(?<owner>[^/]+)/(?<repo>[^/]+)/tree/(?<branch>[^/]+)/(?<folder>.+?)/?$'
    )
    if (-not $match.Success) {
        Write-Error 'Expected https://github.com/OWNER/REPO/tree/BRANCH/FOLDER'
        return 1
    }

    $owner = [uri]::UnescapeDataString($match.Groups['owner'].Value)
    $repo = [uri]::UnescapeDataString($match.Groups['repo'].Value)
    $branch = [uri]::UnescapeDataString($match.Groups['branch'].Value)
    $folder = [uri]::UnescapeDataString($match.Groups['folder'].Value).TrimEnd('/')
    $folderParts = $folder -split '/'

    if (
        [string]::IsNullOrWhiteSpace($folder) -or
        $folder.StartsWith('/') -or
        $folderParts | Where-Object { $_ -in @('.', '..') -or [string]::IsNullOrEmpty($_) }
    ) {
        Write-Error 'Folder must be a repository-relative path without . or .. components'
        return 1
    }

    $target = Join-Path (Get-Location) (Split-Path $folder -Leaf)
    $treeEndpoint = "repos/$owner/$repo/git/trees/$branch"
    $treeJson = & $gh.Source api --hostname github.com --method GET -f recursive=1 $treeEndpoint 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Error ("GitHub tree request failed: {0}" -f ($treeJson -join [Environment]::NewLine))
        return $LASTEXITCODE
    }

    try {
        $tree = ($treeJson -join [Environment]::NewLine) | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        Write-Error "GitHub tree response was not valid JSON: $($_.Exception.Message)"
        return 1
    }

    if ($tree.truncated) {
        Write-Error 'GitHub truncated the recursive tree; refusing an incomplete download'
        return 1
    }

    $entries = @($tree.tree | Where-Object { $_.path -eq $folder -or $_.path.StartsWith("$folder/") })
    if (-not ($entries | Where-Object { $_.type -eq 'tree' -and $_.path -eq $folder })) {
        Write-Error "Folder not found: $folder"
        return 1
    }

    $files = @($entries | Where-Object { $_.type -eq 'blob' })
    $directories = @($entries | Where-Object { $_.type -eq 'tree' })
    $null = New-Item -ItemType Directory -Path $target -Force
    foreach ($directory in $directories) {
        $relativeDirectory = $directory.path.Substring($folder.Length).TrimStart('/')
        if ($relativeDirectory) {
            $null = New-Item -ItemType Directory -Path (Join-Path $target $relativeDirectory) -Force
        }
    }

    Write-Information "Discovering $folder (concurrency=$concurrency)" -InformationAction Continue
    Write-Information (
        'Discovery finished in {0}s ({1} files queued, 1 tree request)' -f
        [int]((Get-Date) - $startedAt).TotalSeconds, $files.Count
    ) -InformationAction Continue

    $results = @($files | ForEach-Object -Parallel {
        $entry = $_
        $relativePath = $entry.path.Substring($using:folder.Length).TrimStart('/')
        $destination = Join-Path $using:target $relativePath
        $remotePath = "repos/$using:owner/$using:repo/contents/$($entry.path)"
        $downloadStartedAt = Get-Date

        Write-Information "Downloading $destination" -InformationAction Continue
        & $using:ghPath api --hostname github.com --method GET `
            -H 'Accept: application/vnd.github.raw+json' `
            -f "ref=$using:branch" $remotePath > $destination
        $exitCode = $LASTEXITCODE
        $seconds = [int]((Get-Date) - $downloadStartedAt).TotalSeconds
        if ($exitCode -eq 0) {
            Write-Information ("Downloaded {0} in {1}s" -f $destination, $seconds) -InformationAction Continue
        }
        else {
            Write-Information ("Failed {0} after {1}s" -f $destination, $seconds) -InformationAction Continue
        }

        [pscustomobject]@{
            Destination = $destination
            ExitCode = $exitCode
        }
    } -ThrottleLimit ([int]$concurrency -as [int]))

    $failed = @($results | Where-Object { $_.ExitCode -ne 0 })
    $elapsed = [int]((Get-Date) - $startedAt).TotalSeconds
    Write-Information "Elapsed time: ${elapsed}s" -InformationAction Continue
    if ($failed.Count -gt 0) {
        return 1
    }

    return 0
}
