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
Version:        6.9.18
Version date:   2027/01/01
#>

# The miner could hang on exit, for example after --benchmark.
# On Linux, the miner now finds its own folder when started through PATH, so it finds the CUDA kernels and the tuning file.
# The mmpOS launcher script now starts the miner. Before, it only prepared the command.
# On Windows, the launcher picks up a miner left running after the launcher crashed, instead of starting a second one.

if (-not ($Devices = $Session.EnabledDevices.Where{ $_.Type -eq "CPU" -or $_.Type -eq "INTEL" -or ($_.Type -eq "AMD" -and $_.OpenCL.ClVersion -match "OpenCL C [2\.\d+]") -or ($_.OpenCL.ComputeCapability -ge "5.0" -and $_.OpenCL.DriverVersion -ge "510.00") })) { return }

$URL = "https://github.com/TMKCodes/Hoominer/releases/download/0.7.0/hoominer-0.7.0-windows.zip"
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\hoominer.exe"
$DeviceEnumerator = "Bus"

$Algorithms = @(
    @{ Algorithm = "HooHashPepew"; Type = "AMD"; MinMemGiBfree = 2; WarmupTimes = @(90, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(); Arguments = " --algorithm pepepow" }

    # @{ Algorithm = "HooHashPepew"; Type = "CPU"; MinMemGiBfree = 2; WarmupTimes = @(90, 15); ExcludePools = @(); Arguments = " --algorithm pepepow" }

    @{ Algorithm = "HooHashPepew"; Type = "INTEL"; MinMemGiBfree = 2; WarmupTimes = @(90, 30); ExcludeGPUarchitectures = " "; ExcludePools = @(); Arguments = " --algorithm pepepow" }

    @{ Algorithm = "HooHashPepew"; Type = "NVIDIA"; MinMemGiBfree = 2; WarmupTimes = @(90, 30); ExcludeGPUarchitectures = "^Pascal$"; ExcludePools = @(); Arguments = " --algorithm pepepow" }
)

$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithm] }
$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithm].PoolPorts[0] }

if ($Algorithms) { 

    ($Devices | Group-Object -Property Type, Model).ForEach{ 
        $MinerDevices = $_.Group
        $Model = $MinerDevices[0].Model
        $Type = $MinerDevices[0].Type

        $MinerAPIPort = $Session.MinerBaseAPIport + ($MinerDevices.Id | Sort-Object -Bottom 1)

        $Algorithms.Where{ $_.Type -eq $Type }.ForEach{ 
            $ExcludeGPUarchitectures = $_.ExcludeGPUarchitectures
            if ($SupportedMinerDevices = $MinerDevices.Where{ $_.Type -eq "CPU" -or $_.Architecture -notmatch $ExcludeGPUarchitectures }) { 

                $MinerName = "$Name-$($SupportedMinerDevices.Count)x$Model-$($Pool.AlgorithmVariant)"

                $Arguments = if ($_.Type -eq "CPU") { "$($_.Arguments) --disable-gpu --cpu-threads $($SupportedMinerDevices.CIM.NumberOfLogicalProcessors - $Session.Config.CPUMiningReserveCPUcore)" } else { "$($_.Arguments) --disable-cpu --gpu-autotune off --gpu-ids $(($SupportedMinerDevices.$DeviceEnumerator | Sort-Object -Unique).ForEach{ '{0:d}' -f $_ } -join ',')" }

                # $ExcludePools = $_.ExcludePools
                # foreach ($Pool in $MinerPools[0][$_.Algorithm].Where{ $_.PoolPorts[0] -and $ExcludePools -notcontains $_.Name }) { 
                foreach ($Pool in $MinerPools[0][$_.Algorithm].Where{ $_.PoolPorts[0] }) { 

                    @{ 
                        API         = "HooMiner"
                        Arguments   = "$Arguments --stratum $(if ($Pool.PoolPorts[1]) { "stratum+ssl://$($Pool.Host):$($Pool.PoolPorts[1])" } else { "stratum+tcp://$($Pool.Host):$($Pool.PoolPorts[0])" }) --user $($Pool.User) --password $($Pool.Pass) --api-bind 127.0.0.1 --api-port $MinerAPIPort"
                        DeviceNames = $SupportedMinerDevices.Name
                        DownloadURL = $URL
                        Fee         = @(0.01) # Dev fee
                        Name        = $MinerName
                        Path        = $Path
                        Port        = $MinerAPIPort
                        Type        = $Type
                        WarmupTimes = $_.WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
                        Workers     = @(@{ Pool = $Pool })
                    }
                }
            }
        }
    }
}