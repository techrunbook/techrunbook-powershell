<#
.SYNOPSIS
    Finds which computer is locking out an Active Directory account (Event 4740).

.DESCRIPTION
    Read-only. Queries the Security log on the PDC Emulator for Event ID 4740
    ("A user account was locked out") and reports the Caller Computer Name for
    each lockout of the specified user, plus a count per caller computer.

    Event 4740 is recorded on the PDC Emulator, so that is where this script
    looks. If the ActiveDirectory module is not available, pass the PDC
    Emulator name with -DomainController.

    This script changes nothing: it does not unlock the account or modify AD.

.PARAMETER Identity
    The sAMAccountName of the account that keeps locking out, e.g. jdoe.

.PARAMETER DomainController
    Optional. The PDC Emulator to query. Auto-discovered when omitted.

.PARAMETER HoursBack
    How far back to search. Default: 24 hours.

.EXAMPLE
    .\Find-AccountLockoutSource.ps1 -Identity jdoe

.EXAMPLE
    .\Find-AccountLockoutSource.ps1 -Identity jdoe -HoursBack 72

.NOTES
    Author : Bilal Khan, TechRunbook (https://techrunbook.in)
    Video  : Account Keeps Locking Out? Find the Source (Event 4740)
             https://youtu.be/ShgEea3e3XQ
    Requires: rights to read the Security event log on the PDC Emulator
              (typically Domain Admins or delegated event-log readers).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Identity,

    [string]$DomainController,

    [ValidateRange(1, 720)]
    [int]$HoursBack = 24
)

$ErrorActionPreference = 'Stop'

# --- Locate the PDC Emulator (4740 events land there) -----------------------
if (-not $DomainController) {
    if (Get-Module -ListAvailable -Name ActiveDirectory) {
        Import-Module ActiveDirectory
        $DomainController = (Get-ADDomain).PDCEmulator
    }
    else {
        throw "ActiveDirectory module not found. Re-run with -DomainController <PDC-Emulator-Name>."
    }
}

Write-Verbose "Querying $DomainController for Event 4740, user '$Identity', last $HoursBack hour(s)."

$filter = @{
    LogName   = 'Security'
    Id        = 4740
    StartTime = (Get-Date).AddHours(-$HoursBack)
}

try {
    $events = Get-WinEvent -ComputerName $DomainController -FilterHashtable $filter -ErrorAction Stop
}
catch {
    if ($_.Exception.Message -match 'No events were found') {
        Write-Warning "No Event 4740 lockouts found on $DomainController in the last $HoursBack hour(s)."
        return
    }
    throw
}

# --- Parse the named fields out of each event --------------------------------
$results = foreach ($event in $events) {
    $xml  = [xml]$event.ToXml()
    $data = @{}
    foreach ($node in $xml.Event.EventData.Data) {
        $data[$node.Name] = $node.'#text'
    }

    if ($data['TargetUserName'] -eq $Identity) {
        [PSCustomObject]@{
            TimeCreated    = $event.TimeCreated
            UserName       = $data['TargetUserName']
            CallerComputer = $data['CallerComputerName']
            DomainController = $DomainController
        }
    }
}

if (-not $results) {
    Write-Warning "Event 4740 lockouts exist on $DomainController, but none for '$Identity' in the last $HoursBack hour(s)."
    return
}

$results | Sort-Object TimeCreated

Write-Host ""
Write-Host "Lockouts by caller computer for '$Identity' (last $HoursBack hour(s)):" -ForegroundColor Cyan
$results |
    Group-Object CallerComputer |
    Sort-Object Count -Descending |
    Select-Object @{ Name = 'CallerComputer'; Expression = { $_.Name } }, Count |
    Format-Table -AutoSize

Write-Host "Next step: on the top caller computer, look for stale saved credentials"
Write-Host "(Credential Manager, mapped drives, services, scheduled tasks, mobile mail)."
