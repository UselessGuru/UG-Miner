<#
Copyright (c) 2018-2026 UselessGuru

UG-Miner is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

UG-Miner is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program. If not, see <http://www.gnu.org/licenses/>.
#>

<#
Product:        UG-Miner
File:           \Includes\Downloader.ps1
Version:        6.9.10
Version date:   2026/12/05
#>

using module .\Includes\Include.psm1

function Expand-WebRequest { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$URL,
        [Parameter (Mandatory = $false)]
        [String]$Path = ""
    )

    # Set current path used by .net methods to the same as the script's path
    [Environment]::CurrentDirectory = $ExecutionContext.SessionState.Path.CurrentFileSystemLocation

    if (-not $Path) { $Path = Join-Path ".\Downloads" ([IO.FileInfo](Split-Path $URL -Leaf)).BaseName }
    if (-not [System.IO.Directory]::Exists(".\Downloads")) { New-Item "Downloads" -ItemType "directory" | Out-Null }
    $FileName = Join-Path ".\Downloads" (Split-Path $URL -Leaf)

    if ([System.IO.File]::Exists($FileName)) { Remove-Item $FileName }
    Invoke-WebRequest -Uri $URL -OutFile $FileName -TimeoutSec 5 2>$null 3>$null 4>$null 5>$null 6>$null  

    if (".msi", ".exe" -contains ([IO.FileInfo](Split-Path $URL -Leaf)).Extension) { 
        Start-Process $FileName "-qb" -Wait | Out-Null
    }
    else { 
        $Path_Old = (Join-Path (Split-Path (Split-Path $Path)) ([IO.FileInfo](Split-Path $URL -Leaf)).BaseName)
        $Path_New = Split-Path $Path

        if ([System.IO.Directory]::Exists($Path_Old)) { Remove-Item $Path_Old -Recurse -Force }
        Start-Process ".\Utils\7z" "x `"$([IO.Path]::GetFullPath($FileName))`" -o`"$([IO.Path]::GetFullPath($Path_Old))`" -y -spe" -Wait -WindowStyle Hidden | Out-Null

        if ([System.IO.Directory]::Exists($Path_New)) { Remove-Item $Path_New -Recurse -Force }

        # Use first (topmost) directory, some miners, e.g. ClaymoreDual_v11.9, contain multiple miner binaries for different driver versions in various subdirs
        $Path_Old = ((Get-ChildItem -Path $Path_Old -File -Recurse).Where{ $_.Name -eq $(Split-Path $Path -Leaf) }).Directory | Select-Object -First 1

        if ($Path_Old) { 
            (Move-Item $Path_Old $Path_New -PassThru).ForEach{ $_.LastWriteTime = [DateTime]::Now }
            $Path_Old = (Join-Path (Split-Path (Split-Path $Path)) ([IO.FileInfo](Split-Path $URL -Leaf)).BaseName)
            if ([System.IO.File]::Exists($Path_Old)) {[System.IO.Directory]::Delete($Path_Old, $true) }
        }
        else { 
            throw "Error: Cannot find '$Path'."
        }
    }
}

# $Config = $args.Config
$DownloadList = $args.DownloadList
$Session = $args.Session

$ProgressPreference = "SilentlyContinue"

($DownloadList | Select-Object).ForEach{ 
    $URL = $_.URL
    $Path = $_.Path
    $Searchable = $_.Searchable
    $Type = $_.Type

    if (-not [System.IO.File]::Exists($Path)) { 
        try { 
            Write-Message -Level Info "Downloader: Initiated download of $Type from '$URL'."

            if ($URL -and (Split-Path $URL -Leaf) -eq (Split-Path $Path -Leaf)) { 
                New-Item (Split-Path $Path) -ItemType Directory | Out-Null
                Invoke-WebRequest -Uri $URL -OutFile $Path -ErrorAction Stop 2>$null 3>$null 4>$null 5>$null 6>$null  
            }
            else { 
                [Void](Expand-WebRequest -URL $URL $Path -ErrorAction Stop)
            }
            Write-Message -Level Info "Downloader: Installed $Type '$($Path.Replace("$($Session.MainPath)\", ''))'."
            if (Get-Command "Unblock-File" -ErrorAction Ignore) { $Path | Unblock-File }
        }
        catch { 
            $Path_Old = $null

            if ($URL) { 
                if (-not [System.IO.File]::Exists([System.IO.Path]::Combine($Session.MainPath, 'Downloads', [System.IO.Path]::GetFileName($URL)))) { 
                    Write-Message -Level Warn "Downloader: Cannot download '$URL'."
                }
            }
            else { Write-Message -Level Warn "Downloader: Cannot download '$(Split-Path $Path -Leaf)'." }

            if ($Searchable) { 
                Write-Message -Level Info "Downloader: Searching for $Type $(Split-Path $Path -Leaf) on local computer..."

                ($Path_Old = Get-PSDrive -PSProvider FileSystem).ForEach{ Get-ChildItem -Path $_.Root -Include (Split-Path $Path -Leaf) -Recurse } | Sort-Object -Property LastWriteTimeUtc -Descending | Select-Object -First 1
                $Path_New = $Path
            }

            if ($Path_Old) { 
                if ([System.IO.Directory]::Exists($(Split-Path $Path_New))) { (Split-Path $Path_New) | Remove-Item -Recurse -Force }
                (Split-Path $Path_Old) | Copy-Item -Destination (Split-Path $Path_New) -Recurse -Force
                Write-Message -Level Info "Downloader: Copied $Type '$($Path.Replace("$($Session.MainPath)\", ''))' from local repository '$PathOld'."
            }
            else { 
                if ($URL) { 
                    if ([System.IO.File]::Exists("$($Session.MainPath)\Downloads\$(Split-Path $URL -Leaf)")) { 
                        Write-Message -Level Warn "Downloader: Cannot find $Type '$(Split-Path $Path -Leaf)' in downloaded package '$($Session.MainPath)\Downloads\$(Split-Path $URL -Leaf)'."
                    }
                }
                else { Write-Message -Level Warn "Downloader: Cannot find $Type '$($Path.Replace("$($Session.MainPath)\", ''))'." }
            }
        }
    }
}

Write-Message -Level Info "Downloader: All tasks complete."