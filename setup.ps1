# Student Details Manager - Automated Setup Script

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$projectRoot = Get-Location
$tomcatUrl = "https://dlcdn.apache.org/tomcat/tomcat-9/v9.0.112/bin/apache-tomcat-9.0.112.zip"
$tomcatZip = "tomcat.zip"
$tomcatDirName = "apache-tomcat-9.0.112"
$tomcatHome = Join-Path $projectRoot $tomcatDirName

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "   Student Details Manager - Auto Setup   " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

# 1. Download Tomcat
if (-not (Test-Path $tomcatHome)) {
    Write-Host "`n[1/6] Downloading Apache Tomcat 9..." -ForegroundColor Yellow
    Import-Module BitsTransfer
    Start-BitsTransfer -Source $tomcatUrl -Destination $tomcatZip -DisplayName "Downloading Tomcat"
    
    # 2. Extract Tomcat
    Write-Host "[2/6] Extracting Tomcat..." -ForegroundColor Yellow
    Expand-Archive -Path $tomcatZip -DestinationPath $projectRoot -Force
    Remove-Item $tomcatZip
}
else {
    Write-Host "`n[1-2/6] Tomcat already exists. Skipping download." -ForegroundColor Green
}

# 2.5 Configure Tomcat Port (8081)
Write-Host "[2.5/6] Configuring Tomcat Port to 8081..." -ForegroundColor Yellow
$serverXml = Join-Path $tomcatHome "conf\server.xml"
if (Test-Path $serverXml) {
    $xmlContent = Get-Content $serverXml -Raw
    # Replace the Connector port
    $xmlContent = $xmlContent -replace 'port="8080"', 'port="8081"'
    Set-Content -Path $serverXml -Value $xmlContent
}

# 3. Ask for MySQL Password
Write-Host "`n[3/6] Database Configuration" -ForegroundColor Yellow
$mysqlPass = Read-Host "Enter your MySQL 'root' password (leave empty if none)"

# 3.5 Automate Database Setup
Write-Host "[3.5/6] Automating Database Setup..." -ForegroundColor Yellow
$mysqlExe = "mysql"
# Try to find mysql in common paths if not in PATH
if (-not (Get-Command $mysqlExe -ErrorAction SilentlyContinue)) {
    $commonPaths = @(
        "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe",
        "C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe",
        "C:\xampp\mysql\bin\mysql.exe"
    )
    foreach ($path in $commonPaths) {
        if (Test-Path $path) {
            $mysqlExe = "`"$path`""
            break
        }
    }
}

if ($mysqlExe -ne "mysql" -or (Get-Command "mysql" -ErrorAction SilentlyContinue)) {
    Write-Host "Found MySQL at: $mysqlExe"
    $sqlFile = Join-Path $projectRoot "database_setup.sql"
    if ($mysqlPass) {
        $cmd = "cmd /c `"$mysqlExe -u root -p$mysqlPass < $sqlFile`""
    } else {
        $cmd = "cmd /c `"$mysqlExe -u root < $sqlFile`""
    }
    
    try {
        Invoke-Expression $cmd
        Write-Host "Database setup completed successfully!" -ForegroundColor Green
    } catch {
        Write-Host "Warning: Failed to execute database setup automatically. You may need to run database_setup.sql manually." -ForegroundColor Red
    }
} else {
    Write-Host "Warning: MySQL client not found in PATH or common locations. Please run database_setup.sql manually in MySQL Workbench." -ForegroundColor Red
}

# 4. Update DBConnection.java
Write-Host "[4/6] Updating DBConnection.java..." -ForegroundColor Yellow
$dbFile = Join-Path $projectRoot "src\com\student\util\DBConnection.java"
$dbContent = [System.IO.File]::ReadAllText($dbFile)
# Improved Regex to handle comments and whitespace
$passRegex = '(private\s+static\s+final\s+String\s+PASSWORD\s*=\s*").*?(";)'
if ($dbContent -match $passRegex) {
    $dbContent = [regex]::Replace($dbContent, $passRegex, "`${1}$mysqlPass`${2}")
    [System.IO.File]::WriteAllText($dbFile, $dbContent)
    Write-Host "Updated password in DBConnection.java to: $mysqlPass" -ForegroundColor Green
} else {
    Write-Host "Warning: Could not find PASSWORD variable in DBConnection.java" -ForegroundColor Red
}

# 5. Update and Run deploy.bat
Write-Host "[5/6] Updating and Running deploy.bat..." -ForegroundColor Yellow
$deployFile = Join-Path $projectRoot "deploy.bat"
if (Test-Path $deployFile) {
    $deployContent = Get-Content $deployFile -Raw
    $deployContent = $deployContent -replace 'set "TOMCAT_HOME=.*"', "set `"TOMCAT_HOME=$tomcatHome`""
    Set-Content -Path $deployFile -Value $deployContent
}

# Run deploy.bat
cd $projectRoot
./deploy.bat

# 6. Start Tomcat and Open Website
Write-Host "`n[6/6] Starting Server and Opening Browser..." -ForegroundColor Yellow
$startupBat = Join-Path $tomcatHome "bin\startup.bat"

# Start Tomcat in a new window
# Use cmd /c to ensure it launches correctly
Start-Process "cmd.exe" -ArgumentList "/c `"$startupBat`""

# Wait a bit for Tomcat to start
Write-Host "Waiting 8 seconds for server to initialize..."
Start-Sleep -Seconds 8

# Open Browser
Start-Process "http://localhost:8081/StudentDetails/list"

Write-Host "`nSuccess! Your application should be running now." -ForegroundColor Green
Write-Host "Note: If port 8081 is busy, Tomcat might fail to start. Check the Tomcat window."
