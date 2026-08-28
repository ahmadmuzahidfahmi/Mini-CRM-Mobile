<#
.SYNOPSIS
  Smoke-tests the Mini CRM API the mobile app talks to.

.DESCRIPTION
  Pings the public route, logs in for a Sanctum token, then hits every
  endpoint the app uses and prints the HTTP status for each. Anything that
  isn't 2xx is flagged. Works on Windows PowerShell 5.1 and PowerShell 7+.

.EXAMPLE
  powershell -File tool\api_smoke_test.ps1
  powershell -File tool\api_smoke_test.ps1 -BaseUrl "http://10.0.2.2/Mini%20CRM/public/api" -User "Admin" -Password "88888888"
#>

param(
  [string]$BaseUrl  = "https://minicrm.it.com/api",
  [string]$User      = "Admin",
  [string]$Password  = "88888888"
)

$script:pass = 0
$script:fail = 0

function Invoke-Check {
  param($Method, $Url, $Headers, $Body)

  $code = -1
  try {
    $p = @{ Method = $Method; Uri = $Url; Headers = $Headers; UseBasicParsing = $true }
    if ($Body) { $p.Body = $Body; $p.ContentType = "application/json" }
    $resp = Invoke-WebRequest @p
    $code = [int]$resp.StatusCode
  } catch {
    if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
  }

  $ok = ($code -ge 200 -and $code -lt 300)
  if ($ok) { $script:pass++ } else { $script:fail++ }
  $mark = if ($ok) { "PASS" } else { "FAIL" }
  Write-Host ("{0,-4} {1,4}  {2,-6} {3}" -f $mark, $code, $Method, $Url)
}

Write-Host "Mini CRM API smoke test -> $BaseUrl`n"

$json = @{ Accept = "application/json" }

# 1. Public ping
Invoke-Check "GET" "$BaseUrl/test" $json $null

# 2. Login
$token = $null
try {
  $loginBody = @{ User_Name = $User; password = $Password } | ConvertTo-Json
  $login = Invoke-RestMethod -Method POST -Uri "$BaseUrl/login" -Headers $json -Body $loginBody -ContentType "application/json"
  $token = $login.token
  if (-not $token) { throw "no token in response" }
  Write-Host ("PASS  200  POST   $BaseUrl/login  (role: {0})" -f $login.user.role)
  $script:pass++
} catch {
  Write-Host "FAIL   --  POST   $BaseUrl/login  -> $($_.Exception.Message)"
  $script:fail++
  Write-Host "`nCannot continue without a token."
  exit 1
}

$auth = @{ Accept = "application/json"; Authorization = "Bearer $token" }

# 3. Authenticated endpoints the app calls
Invoke-Check "GET" "$BaseUrl/user"         $auth $null
Invoke-Check "GET" "$BaseUrl/profile"      $auth $null
Invoke-Check "GET" "$BaseUrl/users?page=1" $auth $null
Invoke-Check "GET" "$BaseUrl/customers"    $auth $null
Invoke-Check "GET" "$BaseUrl/leads"        $auth $null
Invoke-Check "GET" "$BaseUrl/contacts"     $auth $null
Invoke-Check "GET" "$BaseUrl/activities"   $auth $null

Write-Host "`n$($script:pass) passed, $($script:fail) failed"
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
