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
Version:        6.9.15
Version date:   2026/12/25
#>

# Faster pearl on Nvidia 2xxx, 3xxx series. +5-20%.
# EPIC-ProgPow: mining starts faster.
# KawPow, FiroPow, MeowPow, EvrProgPow and ProgPowZ: no more invalid shares after an epoch change (AMD and NVIDIA).
# API: NVIDIA cards show their temperature, fan, clocks and power when only some CUDA cards are selected (-cu); --templimit now reads the right card.

if (-not ($Devices = $Session.EnabledDevices.Where{ $_.Type -eq "AMD" -or ($_.OpenCL.ComputeCapability -ge "7.5" -and $_.CUDAversion -ge [System.Version]"12.9") })) { return }

$URL = "https://github.com/sp-hash/TeamBlackMiner/releases/download/v2.50/TeamBlackMiner_2_50_cuda_12.9.7z"
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\TBMiner.exe"

$DeviceSelector = @{ AMD = " --cl-devices"; NVIDIA = " --cuda-devices" }
$DeviceEnumerator = @{ AMD = "Type_Vendor_Id"; NVIDIA = "Vendor_Slot" }

$Algorithms = @(
    @{ Algorithms = @("EtcHash", "");            SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo etchash" }
    @{ Algorithms = @("EtcHash", "EthashB3");    SecondaryAlgorithmPrefix = "ethb3"; Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = "^RDNA2$";        ExcludePools = @(@(), @());          Arguments = " --algo etc+ethb3" }
    @{ Algorithms = @("EtcHash", "EvrProgPow");  SecondaryAlgorithmPrefix = "evr";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo etc+evr" }
    @{ Algorithms = @("EtcHash", "FiroPow");     SecondaryAlgorithmPrefix = "firo";  Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo etc+firo" }
    @{ Algorithms = @("EtcHash", "KawPow");      SecondaryAlgorithmPrefix = "rvn";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo etc+rvn" }
    @{ Algorithms = @("EtcHash", "MeowPow");     SecondaryAlgorithmPrefix = "meow";  Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo etc+meow" }
    @{ Algorithms = @("EtcHash", "VertHash");    SecondaryAlgorithmPrefix = "vtc";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(75, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo etc+vtc" }
    @{ Algorithms = @("Ethash", "");             SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo ethash" }
    @{ Algorithms = @("Ethash", "EthashB3");     SecondaryAlgorithmPrefix = "ethb3"; Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = "^RDNA2$";        ExcludePools = @(@(), @());          Arguments = " --algo eth+ethb3" }
    @{ Algorithms = @("Ethash", "EvrProgPow");   SecondaryAlgorithmPrefix = "evr";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo eth+evr" }
    @{ Algorithms = @("Ethash", "FiroPow");      SecondaryAlgorithmPrefix = "firo";  Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo eth+firo" }
    @{ Algorithms = @("Ethash", "KawPow");       SecondaryAlgorithmPrefix = "rvn";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo eth+rvn" }
    @{ Algorithms = @("Ethash", "MeowPow");      SecondaryAlgorithmPrefix = "meow";  Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo eth+meow" }
    @{ Algorithms = @("Ethash", "VertHash");     SecondaryAlgorithmPrefix = "vtc";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(45, 60); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo eth+vtc" }
    @{ Algorithms = @("EthashB3", "");           SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(20, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo ethashb3" }
    @{ Algorithms = @("EthashB3", "FiroPow");    SecondaryAlgorithmPrefix = "firo";  Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(20, 30); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo ethb3+firo" }
    @{ Algorithms = @("EthashB3", "EvrProgPow"); SecondaryAlgorithmPrefix = "evr";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(20, 30); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo ethb3+evr" }
    @{ Algorithms = @("EthashB3", "KawPow");     SecondaryAlgorithmPrefix = "rvn";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(20, 45); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo ethb3+rvn" }
    @{ Algorithms = @("EthashB3", "MeowPow");    SecondaryAlgorithmPrefix = "meow";  Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(20, 45); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo ethb3+meow" }
    @{ Algorithms = @("EthashB3", "VertHash");   SecondaryAlgorithmPrefix = "vtc";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = ""; WarmupTimes = @(20, 30); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo ethb3+vtc" }
    @{ Algorithms = @("EvrProgPow", "");         SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo evrprogpow" }
    @{ Algorithms = @("FiroPow", "");            SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo firopow" }
    @{ Algorithms = @("KawPow", "");             SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo kawpow" }
    @{ Algorithms = @("MeowPow", "");            SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo meowpow" }
    @{ Algorithms = @("Octopus", "");            SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo octopus" }
    @{ Algorithms = @("PearlHash", "");          SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(90, 0);  ExcludeGPUarchitectures = "^GCN.+|^RDNA2$"; ExcludePools = @(@("Kryptex"), @()); Arguments = " --algo pearl" } # No hashrate at pool shown
    @{ Algorithms = @("Poseidon2", "");          SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 2;    Tuning = ""; WarmupTimes = @(90, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo quantus" }
#   @{ Algorithms = @("Poseidon2", "VertHash");  SecondaryAlgorithmPrefix = "vtc";   Type = "AMD"; Fee = @(0.005, 0.005); MinMemGiBfree = 2;    Tuning = ""; WarmupTimes = @(90, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo quantus+vtc" } # No hashrate for VTC
    @{ Algorithms = @("ProgPowEpic", "");        SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo epicpow" }
    @{ Algorithms = @("ProgPowZ ", "");          SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = ""; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo progpowz" }
    @{ Algorithms = @("VertHash", "");           SecondaryAlgorithmPrefix = "";      Type = "AMD"; Fee = @(0.005);        MinMemGiBfree = 3.0;  Tuning = ""; WarmupTimes = @(30, 0);  ExcludeGPUarchitectures = " ";              ExcludePools = @(@(), @());          Arguments = " --algo verthash" }
 
    @{ Algorithms = @("EtcHash", "");            SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo etchash" }
    @{ Algorithms = @("EtcHash", "EthashB3");    SecondaryAlgorithmPrefix = "ethb3"; Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo etc+ethb3" }
    @{ Algorithms = @("EtcHash", "EvrProgPow");  SecondaryAlgorithmPrefix = "evr";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo etc+evr" }
    @{ Algorithms = @("EtcHash", "FiroPow");     SecondaryAlgorithmPrefix = "firo";  Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo etc+firo" }
    @{ Algorithms = @("EtcHash", "KawPow");      SecondaryAlgorithmPrefix = "rvn";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo etc+rvn --kernel 1" }
    @{ Algorithms = @("EtcHash", "MeowPow");     SecondaryAlgorithmPrefix = "meow";  Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo etc+meow" }
    @{ Algorithms = @("EtcHash", "VertHash");    SecondaryAlgorithmPrefix = "vtc";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(75, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo etc+vtc" }
    @{ Algorithms = @("Ethash", "");             SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo ethash" }
    @{ Algorithms = @("Ethash", "EthashB3");     SecondaryAlgorithmPrefix = "ethb3"; Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo eth+ethb3" }
    @{ Algorithms = @("Ethash", "EvrProgPow");   SecondaryAlgorithmPrefix = "evr";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo eth+evr" }
    @{ Algorithms = @("Ethash", "FiroPow");      SecondaryAlgorithmPrefix = "firo";  Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo eth+firo" }
    @{ Algorithms = @("Ethash", "KawPow");       SecondaryAlgorithmPrefix = "rvn";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 20); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo eth+rvn" }
    @{ Algorithms = @("Ethash", "MeowPow");      SecondaryAlgorithmPrefix = "meow";  Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 20); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo eth+meow" }
    @{ Algorithms = @("Ethash", "VertHash");     SecondaryAlgorithmPrefix = "vtc";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(45, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo eth+vtc" }
    @{ Algorithms = @("EthashB3", "");           SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(20, 60); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo ethashb3" }
    @{ Algorithms = @("EthashB3", "EvrProgPow"); SecondaryAlgorithmPrefix = "evr";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(20, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo ethb3+evr" }
    @{ Algorithms = @("EthashB3", "FiroPow");    SecondaryAlgorithmPrefix = "firo";  Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(20, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo ethb3+firo" }
    @{ Algorithms = @("EthashB3", "KawPow");     SecondaryAlgorithmPrefix = "rvn";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(20, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo ethb3+rvn" }
    @{ Algorithms = @("EthashB3", "MeowPow");    SecondaryAlgorithmPrefix = "meow";  Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(20, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo ethb3+meow" }
    @{ Algorithms = @("EthashB3", "VertHash");   SecondaryAlgorithmPrefix = "vtc";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.85; Tuning = " --tweak 2"; WarmupTimes = @(20, 45); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo ethb3+vtc" }
    @{ Algorithms = @("EvrProgPow", "");         SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo evrprogpow" }
    @{ Algorithms = @("FiroPow", "");            SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(30, 30); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo firopow" }
    @{ Algorithms = @("KawPow", "");             SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(30, 30); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo kawpow" }
    @{ Algorithms = @("MeowPow", "");            SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(30, 30); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo meowpow" }
    @{ Algorithms = @("Octopus", "");            SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo octopus" }
    @{ Algorithms = @("PearlHash", "");          SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(90, 0);  ExcludeGPUarchitectures = " "; ExcludePools = @(@("Kryptex"), @()); Arguments = " --algo pearl" } # No hashrate at pool shown
    @{ Algorithms = @("PearlHash", "VertHash");  SecondaryAlgorithmPrefix = "vtc";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(90, 0);  ExcludeGPUarchitectures = " "; ExcludePools = @(@("Kryptex"), @()); Arguments = " --algo pearl+vtc" } # No hashrate at pool shown
    @{ Algorithms = @("Poseidon2", "");          SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(90, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo quantus" }
    @{ Algorithms = @("Poseidon2", "VertHash");  SecondaryAlgorithmPrefix = "vtc";   Type = "NVIDIA"; Fee = @(0.005, 0.005); MinMemGiBfree = 1.51; Tuning = " --tweak 2"; WarmupTimes = @(90, 30); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo quantus+vtc" }
    @{ Algorithms = @("ProgPowEpic", "");        SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo epicpow" }
    @{ Algorithms = @("ProgPowZ ", "");          SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 1.24; Tuning = " --tweak 2"; WarmupTimes = @(30, 15); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo progpowz" }
    @{ Algorithms = @("VertHash", "");           SecondaryAlgorithmPrefix = "";      Type = "NVIDIA"; Fee = @(0.005);        MinMemGiBfree = 3.0;  Tuning = " --tweak 2"; WarmupTimes = @(45, 0);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());          Arguments = " --algo verthash" }
)

$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithms[0]] }
$Algorithms = $Algorithms.Where{ -not $_.Algorithms[1] -or $MinerPools[1][$_.Algorithms[1]] }

if ($Algorithms) { 

    ($Devices | Group-Object -Property Type, Model).ForEach{ 
        $MinerDevices = $_.Group
        $Model = $MinerDevices[0].Model
        $Type = $MinerDevices[0].Type

        $MinerAPIPort = $Session.MinerBaseAPIport + ($MinerDevices.Id | Sort-Object -Bottom 1)

        $Algorithms.Where{ $_.Type -eq $Type }.ForEach{ 
            $ExcludeGPUarchitectures = $_.ExcludeGPUarchitectures
            if ($SupportedMinerDevices = $MinerDevices.Where{ $_.Architecture -notmatch $ExcludeGPUarchitectures }) { 

                $ExcludePools = $_.ExcludePools
                foreach ($Pool0 in $MinerPools[0][$_.Algorithms[0]].Where{ $ExcludePools[0] -notcontains $_.Name }) { 
                    foreach ($Pool1 in $MinerPools[1][$_.Algorithms[1]].Where{ $ExcludePools[1] -notcontains $_.Name }) { 

                        # Dual algorithm mining: Both pools must support same protocol (SSL or non-SSL) :-(
                        if (-not $_.Algorithms[1] -or ($Pool0.PoolPorts[0] -and $Pool1.PoolPorts[0]) -or ($Pool0.PoolPorts[1] -and $Pool1.PoolPorts[1])) { 

                            $MinMemGiBfree = $_.MinMemGiBfree + $Pool0.DAGsizeGiB + $Pool1.DAGsizeGiB
                            if ($AvailableMinerDevices = $SupportedMinerDevices.Where{ $_.MemoryGiBfree -ge $MinMemGiBfree }) { 

                                $MinerName = "$Name-$($AvailableMinerDevices.Count)x$Model-$($Pool0.AlgorithmVariant)$(if ($Pool1) { "&$($Pool1.AlgorithmVariant)$(if ($_.Intensity) { "-$($_.Intensity)" })"})"

                                $Arguments = "$($_.Arguments) --hostname $($Pool0.Host) --wallet $($Pool0.User)"
                                $Arguments = if (($Pool0.PoolPorts[1] -and -not $_.Algorithms[1]) -or ($Pool0.PoolPorts[1] -and $Pool1.PoolPorts[1])) { "$Arguments --ssl --ssl-verify-none --ssl-port $($Pool0.PoolPorts[1])" } else { "$Arguments --port $($Pool0.PoolPorts[0])" }
                                if ($Pool0.Pass) { $Arguments = "$Arguments --server-passwd $($Pool0.Pass)" }

                                if ($_.SecondaryAlgorithmPrefix) { 
                                    $Arguments = "$Arguments --$($_.SecondaryAlgorithmPrefix)-hostname $($Pool1.Host) --$($_.SecondaryAlgorithmPrefix)-wallet $($Pool1.User) --$($_.SecondaryAlgorithmPrefix)-passwd $($Pool1.Pass)"
                                    $Arguments = if ($Pool0.PoolPorts[1] -and $Pool1.PoolPorts[1]) { "$Arguments --$($_.SecondaryAlgorithmPrefix)-port $($Pool1.PoolPorts[1])" } else { "$Arguments --$($_.SecondaryAlgorithmPrefix)-port $($Pool1.PoolPorts[0])" }
                                    if ($_.Intensity) { $Arguments = "$Arguments --dual-xintensity $($_.Intensity)" }
                                }

                                # Allow more time to build larger DAGs, must use type cast to keep values in $_
                                $WarmupTimes = [UInt16[]]$_.WarmupTimes
                                $WarmupTimes[0] += [UInt16](($Pool0.DAGsizeGiB + $Pool1.DAGsizeGiB) * 5)

                                # Apply tuning parameters
                                if ($Session.ApplyMinerTweaks) { $Arguments = "$Arguments$($_.Tuning)" }

                                @{ 
                                    API              = "TeamBlackMiner"
                                    Arguments        = "$Arguments --api --api-version 1.4 --api-port $MinerAPIPort$($DeviceSelector.$Type) [$((($AvailableMinerDevices.($DeviceEnumerator.$Type) | Sort-Object -Unique).ForEach{ '{0:x}' -f $_ }) -join ',')]"
                                    DeviceNames      = $AvailableMinerDevices.Name
                                    DownloadURL = $URL
                                    Fee              = $_.Fee # Dev fee
                                    MinerURL         = "http://127.0.0.1:$($MinerAPIPort)/summary"
                                    Name             = $MinerName
                                    Path             = $Path
                                    Port             = $MinerAPIPort
                                    Type             = $Type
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
}