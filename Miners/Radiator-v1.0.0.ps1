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
Version:        6.9.10
Version date:   2026/12/05
#>

if (-not ($Devices = $Session.EnabledDevices.Where{ $_.OpenCL.ComputeCapability -ge "5.0" })) { return }

$URL = switch ($Session.DriverVersion.CUDA) { 
    { $_ -ge [System.Version]"11.6" } { "https://github.com/xiaolin1579/radiator/releases/download/v1.0.0/Radiator1.0.0_cuda11.6_Win64.zip"; break }
    { $_ -ge [System.Version]"11.2" } { "https://github.com/xiaolin1579/radiator/releases/download/v1.0.0/Radiator1.0.0_cuda11.2_Win64.zip"; break }
    default { return }
}
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\ccminer.exe"
$DeviceEnumerator = "Type_Vendor_Index"

$Algorithms = @(
    @{ Algorithm = "SHA512256d"; MinMemGiBfree = 2; WarmupTimes = @(90, 0); ExcludeGPUarchitectures = "^Other$"; ExcludePools = @(); Arguments = " --algo=rad" }
    @{ Algorithm = "SHA256dt";   MinMemGiBfree = 2; WarmupTimes = @(90, 0); ExcludeGPUarchitectures = " ";       ExcludePools = @(); Arguments = " --algo=novo" }
)

$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithm] }
$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithm].PoolPorts[0] }

if ($Algorithms) { 

    ($Devices | Group-Object -Property Model).ForEach{ 
        $MinerDevices = $_.Group
        $Model = $MinerDevices[0].Model

        $MinerAPIPort = $Session.MinerBaseAPIport + ($MinerDevices.Id | Sort-Object -Bottom 1)

        $Algorithms.ForEach{ 
            $ExcludeGPUarchitectures = $_.ExcludeGPUarchitectures
            $MinMemGiBfree = $_.MinMemGiBfree
            if ($AvailableMinerDevices = $MinerDevices.Where{ $_.MemoryGiBfree -ge $MinMemGiBfree -and $_.Architecture -notmatch $ExcludeGPUarchitectures }) { 

                $DeviceIDs = ($AvailableMinerDevices.$DeviceEnumerator | Sort-Object -Unique).ForEach{ '{0:x}' -f $_ } -join ','
                $MinerName = "$Name-$($AvailableMinerDevices.Count)x$Model-$($_.Algorithm)"

                # $ExcludePools = $_.ExcludePools
                # foreach ($Pool in $MinerPools[0][$_.Algorithm].Where{ $_.PoolPorts[0] -and $ExcludePools -notcontains $_.Name }) { 
                foreach ($Pool in $MinerPools[0][$_.Algorithm].Where{ $_.PoolPorts[0] }) { 

                    $Arguments = $_.Arguments
                    if ($_.Algorithm -eq "SHA512256d" -and $AvailableMinerDevices.Where{ $_.MemoryGiBfree -le 2 }) { $Arguments = "$Arguments --intensity 27.1" } # Default intensity is too high for 2GB cards

                    @{ 
                        API         = "CcMiner"
                        Arguments   = "$Arguments --url stratum+tcp://$($Pool.Host):$($Pool.PoolPorts[0]) --user $($Pool.User) --pass $($Pool.Pass) --timeout 50000 --retry-pause 1 --api-bind $MinerAPIPort --devices $DeviceIDs"
                        DeviceNames = $AvailableMinerDevices.Name
                        DownloadURL = $URL
                        Fee         = @(0) # Dev fee
                        Name        = $MinerName
                        Path        = $Path
                        Port        = $MinerAPIPort
                        Type        = "NVIDIA"
                        WarmupTimes = $_.WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
                        Workers     = @(@{ Pool = $Pool })
                    }
                }
            }
        }
    }
}