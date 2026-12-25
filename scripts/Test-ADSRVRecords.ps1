<#
.SYNOPSIS
    Checks the Active Directory SRV records clients need to find a domain controller.

.DESCRIPTION
    Read-only. Queries the LDAP, Kerberos, kpasswd and Global Catalog SRV
    records for a domain and reports, for every record returned, the target
    host, port, priority and weight - and whether that target still resolves
    to an IP address. A record pointing at a decommissioned DC is the classic
    cause of "logon failed" while DNS itself looks healthy.

    This script changes nothing: it only performs DNS lookups.

.PARAMETER DomainName
    The AD domain to test, e.g. contoso.com. Defaults to the current
    computer's DNS domain ($env:USERDNSDOMAIN).

.PARAMETER DnsServer
    Optional. Query this DNS server directly instead of the configured one.
    Useful to compare what a client sees vs. what the DC's DNS returns.

.EXAMPLE
    .\Test-ADSRVRecords.ps1

.EXAMPLE
    .\Test-ADSRVRecords.ps1 -DomainName contoso.com -DnsServer 10.0.0.10

.NOTES
    Author : Bilal Khan, TechRunbook (https://techrunbook.in)
    Guide  : Windows Server DNS Troubleshooting Checklist
             https://techrunbook.in/articles/windows-server-dns-troubleshooting.html
    Video  : DNS Breaks Everything: The 5-Minute SRV Check
             https://youtu.be/Gd7C8qH1MhI
    Requires: Windows with the DnsClient module (Resolve-DnsName).
#>
[CmdletBinding()]
param(
    [string]$DomainName = $env:USERDNSDOMAIN,

    [string]$DnsServer
)

$ErrorActionPreference = 'Stop'

if (-not $DomainName) {
    throw "No domain detected. Re-run with -DomainName <your.domain>."
}

$queries = @(
    "_ldap._tcp.dc._msdcs.$DomainName"
    "_kerberos._tcp.dc._msdcs.$DomainName"
    "_ldap._tcp.$DomainName"
    "_kerberos._tcp.$DomainName"
    "_kpasswd._tcp.$DomainName"
    "_gc._tcp.$DomainName"
)

$resolveParams = @{}
if ($DnsServer) { $resolveParams['Server'] = $DnsServer }

$results = foreach ($query in $queries) {
    try {
        $records = Resolve-DnsName -Name $query -Type SRV @resolveParams -ErrorAction Stop |
            Where-Object { $_.Type -eq 'SRV' }

        if (-not $records) {
            [PSCustomObject]@{
                Query          = $query
                Status         = 'FAIL - no SRV records'
                Target         = $null
                Port           = $null
                Priority       = $null
                Weight         = $null
                TargetResolves = $false
            }
            continue
        }

        foreach ($record in $records) {
            $targetResolves = $false
            try {
                $a = Resolve-DnsName -Name $record.NameTarget -Type A @resolveParams -ErrorAction Stop |
                    Where-Object { $_.Type -eq 'A' }
                $targetResolves = [bool]$a
            }
            catch {
                $targetResolves = $false
            }

            [PSCustomObject]@{
                Query          = $query
                Status         = if ($targetResolves) { 'OK' } else { 'WARN - target does not resolve' }
                Target         = $record.NameTarget
                Port           = $record.Port
                Priority       = $record.Priority
                Weight         = $record.Weight
                TargetResolves = $targetResolves
            }
        }
    }
    catch {
        [PSCustomObject]@{
            Query          = $query
            Status         = "FAIL - $($_.Exception.Message)"
            Target         = $null
            Port           = $null
            Priority       = $null
            Weight         = $null
            TargetResolves = $false
        }
    }
}

$results | Format-Table -AutoSize

$bad = $results | Where-Object { $_.Status -ne 'OK' }
if ($bad) {
    Write-Warning "$($bad.Count) problem(s) found. A WARN usually means an SRV record still points at a retired DC - remove the stale record in DNS Manager, then re-test."
}
else {
    Write-Host "All SRV records returned and every target resolves." -ForegroundColor Green
}
