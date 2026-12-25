<#
.SYNOPSIS
    Compares computer clocks against a domain controller for Kerberos tolerance.

.DESCRIPTION
    Read-only. Kerberos rejects authentication when the clock difference
    between client and domain controller exceeds the tolerance (5 minutes by
    default in Active Directory; your domain policy may differ). This script
    reads the current time from this computer (and any computers you list)
    and from a domain controller, then reports the skew in seconds and
    whether it is inside the tolerance.

    Remote times are read with Invoke-Command (WinRM). If WinRM is not
    available on a target, the script reports that instead of guessing -
    use 'w32tm stripchart /computer:<DC> /samples:3 /dataonly' on that
    machine as the manual fallback.

    This script changes nothing: it does not resync or set any clock.

.PARAMETER ComputerName
    Computers to check. Default: this computer only.

.PARAMETER DomainController
    The DC to compare against. Defaults to the logon server
    ($env:LOGONSERVER) when available.

.PARAMETER MaxSkewMinutes
    Tolerance to test against. Default: 5 (the AD Kerberos default).

.EXAMPLE
    .\Test-KerberosClockSkew.ps1

.EXAMPLE
    .\Test-KerberosClockSkew.ps1 -ComputerName PC01,PC02 -DomainController DC01

.NOTES
    Author : Bilal Khan, TechRunbook (https://techrunbook.in)
#>
[CmdletBinding()]
param(
    [string[]]$ComputerName = @($env:COMPUTERNAME),

    [string]$DomainController = ($env:LOGONSERVER -replace '^\\\\', ''),

    [ValidateRange(1, 60)]
    [int]$MaxSkewMinutes = 5
)

$ErrorActionPreference = 'Stop'

if (-not $DomainController) {
    throw "No domain controller detected. Re-run with -DomainController <DC-Name>."
}

function Get-RemoteTime {
    param([string]$Name)

    if ($Name -eq $env:COMPUTERNAME) {
        return Get-Date
    }
    Invoke-Command -ComputerName $Name -ScriptBlock { Get-Date } -ErrorAction Stop
}

try {
    $dcTime = Get-RemoteTime -Name $DomainController
}
catch {
    throw "Could not read the time from domain controller '$DomainController' (WinRM required for a remote DC): $($_.Exception.Message)"
}

Write-Verbose "Domain controller $DomainController time: $dcTime"

$results = foreach ($computer in $ComputerName) {
    try {
        $localTime = Get-RemoteTime -Name $computer
        $skewSeconds = [math]::Round(($localTime - $dcTime).TotalSeconds, 1)

        [PSCustomObject]@{
            Computer        = $computer
            ComputerTime    = $localTime
            DomainController = $DomainController
            DCTime          = $dcTime
            SkewSeconds     = $skewSeconds
            WithinTolerance = ([math]::Abs($skewSeconds) -le ($MaxSkewMinutes * 60))
        }
    }
    catch {
        [PSCustomObject]@{
            Computer        = $computer
            ComputerTime    = $null
            DomainController = $DomainController
            DCTime          = $dcTime
            SkewSeconds     = $null
            WithinTolerance = $null
        }
        Write-Warning "Could not read time from '$computer' (WinRM required): $($_.Exception.Message)"
        Write-Warning "Manual fallback on $computer : w32tm stripchart /computer:$DomainController /samples:3 /dataonly"
    }
}

$results | Format-Table -AutoSize

$failed = $results | Where-Object { $_.WithinTolerance -eq $false }
if ($failed) {
    Write-Warning "$($failed.Count) computer(s) outside the $MaxSkewMinutes-minute Kerberos tolerance. Check the time source with 'w32tm query /source' before forcing a resync."
}
elseif ($results.WithinTolerance -contains $true) {
    Write-Host "Checked computers are inside the $MaxSkewMinutes-minute Kerberos tolerance." -ForegroundColor Green
}
