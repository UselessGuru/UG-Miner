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

if (-not ($Devices = $Session.EnabledDevices.Where{ $_.Type -eq "AMD" -and $_.OpenCL.ClVersion -match "OpenCL C [2\.\d+]" -and $_.Architecture -ne "RDNA3" })) { return }

$URL = "https://github.com/UselessGuru/UG-Miner-Binaries/releases/download/TeamRedMiner/teamredminer-v0.10.21-win.zip"
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\teamredminer.exe"
$DeviceEnumerator = "Type_Vendor_Slot"

$Algorithms = @(
    @{ Algorithms = @("Autolykos2", "");                   SecondaryAlgorithmPrefix = "";        Fee = @(0.02);       MinMemGiBfree = 0.77; WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@("Kryptex"), @());                      Arguments = " --algo=autolykos2" } # Kryptex fails to parse server rpc
    @{ Algorithms = @("Autolykos2", "Blake3");             SecondaryAlgorithmPrefix = "alph";    Fee = @(0.02, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@("Kryptex"), @("NiceHash"));            Arguments = " --algo=autolykos2" } # Kryptex fails to parse server rpc
    @{ Algorithms = @("Autolykos2", "FishHash");           SecondaryAlgorithmPrefix = "iron";    Fee = @(0.02, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@("Kryptex"), @("NiceHash", "Kryptex")); Arguments = " --algo=autolykos2" } # Pools with support at this time are Herominers, Flexpool and Kryptex, Kryptex disconnects
    @{ Algorithms = @("Autolykos2", "HeavyHashKarlsen");   SecondaryAlgorithmPrefix = "karlsen"; Fee = @(0.02, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@("Kryptex"), @());                      Arguments = " --algo=autolykos2" } # Kryptex fails to parse server rpc
#   @{ Algorithms = @("Autolykos2", "HeavyHashKaspa");     SecondaryAlgorithmPrefix = "kas";     Fee = @(0.02, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@("Kryptex"), @());                      Arguments = " --algo=autolykos2" } # Kryptex fails to parse server rpc, HeavyHashKaspa is ASIC
    @{ Algorithms = @("Autolykos2", "HeavyHashPyrin");     SecondaryAlgorithmPrefix = "pyrin";   Fee = @(0.02, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@("Kryptex"), @());                      Arguments = " --algo=autolykos2" } # Kryptex fails to parse server rpc
    @{ Algorithms = @("Blake3", "");                       SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@("NiceHash"), @());            Arguments = " --algo=alph" }
    @{ Algorithms = @("Chukwa", "");                       SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=trtl_chukwa" }
    @{ Algorithms = @("Chukwa2", "");                      SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=trtl_chukwa2" }
    @{ Algorithms = @("CryptonightCcx", "");               SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cn_conceal --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" }
    @{ Algorithms = @("CryptonightHeavy", "");             SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cn_heavy --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" }
    @{ Algorithms = @("CryptonightHaven", "");             SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cn_haven --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" }
    @{ Algorithms = @("CryptonightHeavyTube", "");         SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cn_saber --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" }
#   @{ Algorithms = @("CryptonightR", "");                 SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cnr --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" } # ASIC
    @{ Algorithms = @("CryptonightV1", "");                SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cnv8 --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" }
    @{ Algorithms = @("CryptonightDouble", "");            SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 4.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cnv8_dbl --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" } # XmRig-v6.25.0 is fastest
    @{ Algorithms = @("CryptonightHalf", "");              SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cnv8_half --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" }
    @{ Algorithms = @("CryptonightTurtle", "");            SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cnv8_trtl --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" }
    @{ Algorithms = @("CryptonightRwz", "");               SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cnv8_rwz --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" }
    @{ Algorithms = @("CryptonightUpx", "");               SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 3.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cnv8_upx2 --auto_tune=QUICK --auto_tune_runs=2 --allow_large_alloc --no_lean" }
    @{ Algorithms = @("CuckarooD29", "");                  SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cuckarood29_grin" } # 2GB is not enough
#   @{ Algorithms = @("Cuckatoo31", "");                   SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 3.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=cuckatoo31_grin" } # ASIC
    @{ Algorithms = @("EtcHash", "");                      SecondaryAlgorithmPrefix = "";        Fee = @(0.01);       MinMemGiBfree = 0.77; WarmupTimes = @(45, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=etchash" } # PhoenixMiner-v6.2c is fastest
    @{ Algorithms = @("EtcHash", "Blake3");                SecondaryAlgorithmPrefix = "alph";    Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @("NiceHash"));            Arguments = " --algo=etchash" }
    @{ Algorithms = @("EtcHash", "FishHash");              SecondaryAlgorithmPrefix = "iron";    Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @("NiceHash", "Kryptex")); Arguments = " --algo=etchash" } # Pools with support at this time are Herominers, Flexpool and Kryptex, Kryptex disconnects
    @{ Algorithms = @("EtcHash", "HeavyHashKarlsen");      SecondaryAlgorithmPrefix = "karlsen"; Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=etchash" }
#   @{ Algorithms = @("EtcHash", "HeavyHashKaspa");        SecondaryAlgorithmPrefix = "kas";     Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=etchash" } # HeavyHashKaspa is ASIC
    @{ Algorithms = @("EtcHash", "HeavyHashPyrin");        SecondaryAlgorithmPrefix = "pyrin";   Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=etchash" }
    @{ Algorithms = @("Ethash", "");                       SecondaryAlgorithmPrefix = "";        Fee = @(0.01);       MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=ethash" } # PhoenixMiner-v6.2c is fastest
    @{ Algorithms = @("Ethash", "Blake3");                 SecondaryAlgorithmPrefix = "alph";    Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @("NiceHash"));            Arguments = " --algo=ethash" }
    @{ Algorithms = @("Ethash", "FishHash");               SecondaryAlgorithmPrefix = "iron";    Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @("NiceHash", "Kryptex")); Arguments = " --algo=ethash" } # Pools with support at this time are Herominers, Flexpool and Kryptex, Kryptex disconnects
    @{ Algorithms = @("Ethash", "HeavyHashKarlsen");       SecondaryAlgorithmPrefix = "karlsen"; Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=ethash" }
#   @{ Algorithms = @("Ethash", "HeavyHashKaspa");         SecondaryAlgorithmPrefix = "kas";     Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=ethash" } # HeavyHashKaspa is ASIC
    @{ Algorithms = @("Ethash", "HeavyHashPyrin");         SecondaryAlgorithmPrefix = "pyrin";   Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=ethash" }
    @{ Algorithms = @("EthashSHA256", "");                 SecondaryAlgorithmPrefix = "";        Fee = @(0.01);       MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=abel" }
    @{ Algorithms = @("EthashSHA256", "Blake3");           SecondaryAlgorithmPrefix = "alph";    Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @("NiceHash"));            Arguments = " --algo=abel" }
    @{ Algorithms = @("EthashSHA256", "FishHash");         SecondaryAlgorithmPrefix = "iron";    Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @("NiceHash", "Kryptex")); Arguments = " --algo=abel" } # Pools with support at this time are Herominers, Flexpool and Kryptex, Kryptex disconnects
    @{ Algorithms = @("EthashSHA256", "HeavyHashKarlsen"); SecondaryAlgorithmPrefix = "karlsen"; Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=abel" }
#   @{ Algorithms = @("EthashSHA256", "HeavyHashKaspa");   SecondaryAlgorithmPrefix = "kas";     Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=abel" } # HeavyHashKaspa is ASIC
    @{ Algorithms = @("EthashSHA256", "HeavyHashPyrin");   SecondaryAlgorithmPrefix = "pyrin";   Fee = @(0.01, 0.01); MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=abel" }
    @{ Algorithms = @("FiroPow", "");                      SecondaryAlgorithmPrefix = "";        Fee = @(0.02);       MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = "^RDNA3$";         ExcludePools = @(@(), @());                      Arguments = " --algo=firopow" } # Wildrig-v0.50.9.1 is fastest on Polaris
    @{ Algorithms = @("FishHash", "");                     SecondaryAlgorithmPrefix = "";        Fee = @(0.01);       MinMemGiBfree = 0.77; WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@("NiceHash", "Kryptex"), @()); Arguments = " --algo=ironfish" } # Pools with support at this time are Herominers, Flexpool and Kryptex, Kryptex disconnects
    @{ Algorithms = @("KawPow", "");                       SecondaryAlgorithmPrefix = "";        Fee = @(0.02);       MinMemGiBfree = 0.77; WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=kawpow" } # Wildrig-v0.50.9.1 is fastest on Polaris
    @{ Algorithms = @("HeavyHashKarlsen", "");             SecondaryAlgorithmPrefix = "";        Fee = @(0.01);       MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=karlsen" }
#   @{ Algorithms = @("HeavyHashKaspa", "");               SecondaryAlgorithmPrefix = "";        Fee = @(0.01);       MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=kas" } # HeavyHashKaspa is ASIC
    @{ Algorithms = @("HeavyHashPyrin", "");               SecondaryAlgorithmPrefix = "";        Fee = @(0.01);       MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = " ";               ExcludePools = @(@(), @());                      Arguments = " --algo=pyrin" }
#   @{ Algorithms = @("Lyra2Z", "");                       SecondaryAlgorithmPrefix = "";        Fee = @(0.03);       MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=lyra2z" } # ASIC
#   @{ Algorithms = @("Lyra2RE3", "");                     SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=lyra2rev3" } # ASIC
#   @{ Algorithms = @("MTP", "");                          SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(45, 45); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=mtp" } # Algorithm is dead
    @{ Algorithms = @("Nimiq", "");                        SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 4.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA3$";  ExcludePools = @(@(), @());                      Arguments = " --algo=nimiq" }
    @{ Algorithms = @("Phi2", "");                         SecondaryAlgorithmPrefix = "";        Fee = @(0.03);       MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=phi2" }
    @{ Algorithms = @("VertHash", "");                     SecondaryAlgorithmPrefix = "";        Fee = @(0.02);       MinMemGiBfree = 4.0;  WarmupTimes = @(75, 15); ExcludeGPUarchitectures = "^GCN1$";          ExcludePools = @(@(), @());                      Arguments = " --algo=verthash --verthash_file=..\.$($Session.VertHashDatPath)" }
#   @{ Algorithms = @("X16r", "");                         SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 4.0;  WarmupTimes = @(60, 60); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=x16r" } # ASIC
    @{ Algorithms = @("X16rv2", "");                       SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 4.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=x16rv2" }
    @{ Algorithms = @("X16s", "");                         SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=x16s" }
    @{ Algorithms = @("X16rt", "");                        SecondaryAlgorithmPrefix = "";        Fee = @(0.025);      MinMemGiBfree = 2.0;  WarmupTimes = @(60, 15); ExcludeGPUarchitectures = "^GCN1$|^RDNA\d$"; ExcludePools = @(@(), @());                      Arguments = " --algo=x16rt" } # FPGA
)

$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithms[0]] }
$Algorithms = $Algorithms.Where{ -not $_.Algorithms[1] -or $MinerPools[1][$_.Algorithms[1]] }
$Algorithms = $Algorithms.Where{ $_.Algorithms[0] -ne "EtcHash" -or $MinerPools[0][$_.Algorithms[0]].Epoch -lt 383 } # Miner supports EtcHash up to epoch 382

if ($Algorithms) { 

    ($Devices | Group-Object -Property Model).ForEach{ 
        $MinerDevices = $_.Group
        $Model = $MinerDevices[0].Model

        $MinerAPIPort = $Session.MinerBaseAPIport + ($MinerDevices.Id | Sort-Object -Bottom 1)

        $Algorithms.ForEach{ 
            $ExcludeGPUarchitectures = $_.ExcludeGPUarchitectures
            if ($SupportedMinerDevices = $MinerDevices.Where{ $_.Architecture -notmatch $ExcludeGPUarchitectures }) { 

                if ($_.Algorithms -contains "VertHash" -and ([System.IO.FileInfo]$Session.VertHashDatPath).Length -ne 1283457024) { 
                    $PrerequisitePath = $Session.VertHashDatPath
                    $PrerequisiteURL  = "https://github.com/UselessGuru/UG-Miner-Extras/releases/download/VertHashDataFile/VertHash.dat"
                }
                else { 
                    $PrerequisitePath = ""
                    $PrerequisiteURL  = ""
                }

                $ExcludePools = $_.ExcludePools
                foreach ($Pool0 in $MinerPools[0][$_.Algorithms[0]].Where{ $ExcludePools[0] -notcontains $_.Name }) { 
                    foreach ($Pool1 in $MinerPools[1][$_.Algorithms[1]].Where{ $ExcludePools[1] -notcontains $_.Name }) { 

                        $MinMemGiBfree = $_.MinMemGiBfree + $Pool0.DAGsizeGiB + $Pool1.DAGsizeGiB
                        if ($AvailableMinerDevices = $SupportedMinerDevices.Where{ $_.MemoryGiBfree -ge $MinMemGiBfree }) { 

                            $MinerName = "$Name-$($AvailableMinerDevices.Count)x$Model-$($Pool0.AlgorithmVariant)$(if ($Pool1) { "&$($Pool1.AlgorithmVariant)" })"

                            $Arguments = "$($_.Arguments) --pool_force_ensub --url=$(if ($Pool0.PoolPorts[1]) { "stratum+ssl://$($Pool0.Host):$($Pool0.PoolPorts[1])" } else { "stratum+tcp://$($Pool0.Host):$($Pool0.PoolPorts[0])" })"
                            switch ($Pool0.Protocol) { 
                                "ethstratumnh" { $Arguments = "$Arguments --eth_stratum_mode=nicehash"; break }
                            }
                            $Arguments = "$Arguments --user=$($Pool0.User) --pass=$($Pool0.Pass)"

                            if ($_.SecondaryAlgorithmPrefix) { 
                                $Arguments = "$Arguments --$($_.SecondaryAlgorithmPrefix)_start"
                                $Arguments = "$Arguments --url=$(if ($Pool1.PoolPorts[1]) { "stratum+ssl://$($Pool1.Host):$($Pool1.PoolPorts[1])" } else { "stratum+tcp://$($Pool1.Host):$($Pool1.PoolPorts[0])" })"
                                $Arguments = "$Arguments --user=$($Pool1.User) --pass=$($Pool1.Pass)"
                                $Arguments = "$Arguments --$($_.SecondaryAlgorithmPrefix)_end"
                            }
                            if ($_.Algorithms[0] -match '^Et(c)hash.+' -and $AvailableMinerDevices.Model -notmatch "^Radeon RX [0-9]{3} .+") { $_.Fee = @(0.0075) } # Polaris cards 0.75%

                            # Allow more time to build larger DAGs, must use type cast to keep values in $_
                            $WarmupTimes = [UInt16[]]$_.WarmupTimes
                            $WarmupTimes[0] += [UInt16](($Pool0.DAGsizeGiB + $Pool1.DAGsizeGiB) * 2)

                            @{ 
                                API              = "Xgminer"
                                Arguments        = "$Arguments --no_gpu_monitor --init_style=3 --hardware=gpu --api_listen=127.0.0.1:$MinerAPIPort --devices=$(($AvailableMinerDevices.$DeviceEnumerator | Sort-Object -Unique).ForEach{ '{0:d}' -f $_ } -join ',')"
                                DeviceNames      = $AvailableMinerDevices.Name
                                DownloadURL      = $URL
                                Fee              = $_.Fee # Dev fee
                                Name             = $MinerName
                                Path             = $Path
                                Port             = $MinerAPIPort
                                PrerequisitePath = $PrerequisitePath
                                PrerequisiteURL  = $PrerequisiteURL
                                Type             = "AMD"
                                WarmupTimes      = $WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
                                Workers          = @(($Pool0, $Pool1).ForEach{ if ($_) { @{ Pool = $_ } } })
                            }
                        }
                    }
                }
            }
        }
    }
}