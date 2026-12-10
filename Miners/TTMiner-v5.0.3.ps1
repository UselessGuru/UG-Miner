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
Version:        6.9.11
Version date:   2026/12/10
#>

if (-not ($Devices = $Session.EnabledDevices.Where{ $_.OpenCL.ComputeCapability -ge "5.0" })) { return }

$URL = "https://github.com/UselessGuru/UG-Miner-Binaries/releases/download/TT-Miner/ttminer503.7z"
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\TT-Miner.exe"
$DeviceEnumerator = "Type_Vendor_Index"

$Algorithms = @(
#   @{ Algorithm = "Eaglesong";    MinMemGiBfree = 2;    WarmupTimes = @(30, 60); ExcludePools = @(); Arguments = " -algo EAGLESONG" } # ASIC
    @{ Algorithm = "Ethash";       MinMemGiBfree = 1.22; WarmupTimes = @(45, 60); ExcludePools = @(); Arguments = " -algo ETHASH -intensity 15" }
    @{ Algorithm = "KawPow";       MinMemGiBfree = 1.22; WarmupTimes = @(90, 60); ExcludePools = @(); Arguments = " -algo KAWPOW" }
#   @{ Algorithm = "Lyra2RE3";     MinMemGiBfree = 2;    WarmupTimes = @(30, 60); ExcludePools = @(); Arguments = " -algo LYRA2V3" } # ASIC
#   @{ Algorithm = "MTP";          MinMemGiBfree = 3;    WarmupTimes = @(30, 60); ExcludePools = @(); Arguments = " -algo MTP -intensity 21" } # Algorithm is dead
    @{ Algorithm = "ProgPowEpic";  MinMemGiBfree = 1.22; WarmupTimes = @(45, 60); ExcludePools = @(); Arguments = " -coin EPIC" }
    @{ Algorithm = "ProgPowSero";  MinMemGiBfree = 1.22; WarmupTimes = @(45, 60); ExcludePools = @(); Arguments = " -coin SERO" }
    @{ Algorithm = "ProgPowVeil";  MinMemGiBfree = 1.22; WarmupTimes = @(45, 60); ExcludePools = @(); Arguments = " -coin VEIL" }
    @{ Algorithm = "ProgPowZ";     MinMemGiBfree = 1.22; WarmupTimes = @(60, 60); ExcludePools = @(); Arguments = " -coin ZANO" }
    @{ Algorithm = "UbqHash";      MinMemGiBfree = 1.22; WarmupTimes = @(45, 60); ExcludePools = @(); Arguments = " -algo UBQHASH -intensity 15" }
)

$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithm] }
$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithm].PoolPorts[0] }
$Algorithms = $Algorithms.Where{ $_.Algorithm -ne "Ethash" -or $MinerPools[0][$_.Algorithm].Epoch -le 384 } # Miner supports Ethash up to epoch 384
$Algorithms = $Algorithms.Where{ $_.Algorithm -ne "EtcHash" -or $MinerPools[0][$_.Algorithm].Epoch -lt 383 } # Miner supports EtcHash up to epoch 382
$Algorithms = $Algorithms.Where{ $_.Algorithm -ne "KawPow" -or $MinerPools[0][$_.Algorithm].DAGsizeGiB -lt "4" } # Miner supports Kawpow up to 4GB

if ($Algorithms) { 

    ($Devices | Group-Object -Property Model).ForEach{ 
        $MinerDevices = $_.Group
        $Model = $MinerDevices[0].Model

        $MinerAPIPort = $Session.MinerBaseAPIport + ($MinerDevices.Id | Sort-Object -Bottom 1)

        $Algorithms.ForEach{ 
            # $ExcludePools = $_.ExcludePools
            # foreach ($Pool in $MinerPools[0][$_.Algorithm].Where{ $_.PoolPorts[0] -and $ExcludePools -notcontains $_.Name -and $_.Algorithm -notin @("Ethash", "KawPow") -or (<# Miner supports Ethash up to epoch 384 #>$_.Algorithm -eq "Ethash" -and $_.Epoch -le 384) -or (<# Miner supports Kawpow up to 4GB #>$_.Algorithm -eq "KawPow" -and $_.DAGsizeGiB -lt 4) })){ 
            foreach ($Pool in $MinerPools[0][$_.Algorithm].Where{ $_.PoolPorts[0] -and "Ethash", "KawPow" -notcontains $_.Algorithm -or (<# Miner supports Ethash up to epoch 384 #>$_.Algorithm -eq "Ethash" -and $_.Epoch -le 384) -or (<# Miner supports Kawpow up to 4GB #>$_.Algorithm -eq "KawPow" -and $_.DAGsizeGiB -lt 4) }) { 

                $MinMemGiBfree = $_.MinMemGiBfree + $Pool.DAGsizeGiB
                if ($AvailableMinerDevices = $MinerDevices.Where{ $_.MemoryGiBfree -ge $MinMemGiBfree }) { 

                    $MinerName = "$Name-$($AvailableMinerDevices.Count)x$Model-$($Pool.AlgorithmVariant)"

                    if ("CLO", "ETC", "ETH", "ETP", "EXP", "MUSIC", "PIRL", "RVN", "TCR", "UBQ", "VBK", "ZCOIN", "ZELS" -contains $Pool.Currency) { 
                        $Arguments = " -coin $($Pool.Currency)$($_.Arguments -replace " -algo \w+")"
                    }
                    else { 
                        $Arguments = $_.Arguments
                    }
                    if ($AvailableMinerDevices.Where{ $_.MemoryGiBfree -le 2 }) { $Arguments = $Arguments -replace " -intensity [0-9]+" }

                    $Arguments = if ($Pool.Protocol -like "ethproxy*" -or $_.Algorithm -eq "ProgPowZ") { "$Arguments -pool stratum1+tcp://" } else { "$Arguments -pool stratum+tcp://" }
                    $Arguments = "$Arguments$($Pool.Host):$($Pool.PoolPorts[0]) -user $($Pool.User) -pass $($Pool.Pass)"
                    if ($_.Algorithm -match $Session.RegexAlgoHasDAG) { $Arguments = "$Arguments -daginfo" }

                    # Allow more time to build larger DAGs, must use type cast to keep values in $_
                    $WarmupTimes = [UInt16[]]$_.WarmupTimes
                    $WarmupTimes[0] += [UInt16]($Pool.DAGsizeGiB * 2)

                    @{ 
                        API         = "EthMiner"
                        Arguments   = "$Arguments -PRT 1 -PRS 0 -api-bind 127.0.0.1:$($MinerAPIPort) -device $(($AvailableMinerDevices.$DeviceEnumerator | Sort-Object -Unique).ForEach{ '{0:x}' -f $_ } -join ",")"
                        DeviceNames = $AvailableMinerDevices.Name
                        DownloadURL = $URL
                        Fee         = @(0) # Dev fee
                        Name        = $MinerName
                        Path        = $Path
                        Port        = $MinerAPIPort
                        Type        = "NVIDIA"
                        WarmupTimes = $WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
                        Workers     = @(@{ Pool = $Pool })
                    }
                }
            }
        }
    }
}