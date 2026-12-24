
function Format-NetValue {
  param([int]$Value)

  switch ($Value) {
    { $_ -gt 0 } { "$([char]27)[32m$Value$([char]27)[0m"; break }
    { $_ -lt 0 } { "$([char]27)[33m$Value$([char]27)[0m"; break }
    default { [string]$Value }
  }
}

filter Format-NetStat {
  process {
    $a, $d, $f = $_ -split "`t", 3
    if ($a -and $a -ne '-') {
      $net = [int]$a - [int]$d
      [pscustomobject]@{ Net = Format-NetValue $net; Added = [int]$a; Deleted = [int]$d; File = $f }
    }
  }
}

function Add-NetStatTotal {
  param([object[]]$Rows)

  $Rows
  if ($Rows.Count -gt 0) {
    $added = [int](($Rows | Measure-Object -Property Added -Sum).Sum)
    $deleted = [int](($Rows | Measure-Object -Property Deleted -Sum).Sum)
    [pscustomobject]@{
      Net = '---'
      Added = ''
      Deleted = ''
      File = ''
    }
    [pscustomobject]@{
      Net = Format-NetValue ($added - $deleted)
      Added = $added
      Deleted = $deleted
      File = 'Total'
    }
  }
}

function git-show-stat {
  $tableHeader = $PSStyle.Formatting.TableHeader
  try {
    $PSStyle.Formatting.TableHeader = ''
    $rows = @(git show --numstat --format= @args | Format-NetStat)
    Add-NetStatTotal $rows | Format-Table
  }
  finally {
    $PSStyle.Formatting.TableHeader = $tableHeader
  }
}
function git-diff-stat {
  $tableHeader = $PSStyle.Formatting.TableHeader
  try {
    $PSStyle.Formatting.TableHeader = ''
    $rows = @(git diff --numstat @args | Format-NetStat)
    Add-NetStatTotal $rows | Format-Table
  }
  finally {
    $PSStyle.Formatting.TableHeader = $tableHeader
  }
}
