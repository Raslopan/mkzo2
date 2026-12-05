$ErrorActionPreference = 'Stop'
$vbox = 'C:/Program Files/Oracle/VirtualBox/VBoxManage.exe'
$iso = Join-Path $env:USERPROFILE 'Downloads/debian-13.4.0-amd64-netinst.iso'
$vmRoot = Join-Path $PSScriptRoot '.virtualbox'
$passwordFile = Join-Path $vmRoot 'guest-password.txt'
$adapter = 'VirtualBox Host-Only Ethernet Adapter'

function Invoke-VBox {
    & $vbox @args
    if ($LASTEXITCODE -ne 0) { throw "VBoxManage failed ($LASTEXITCODE)." }
}

if (!(Test-Path -LiteralPath $iso)) { throw "Missing Debian ISO: $iso" }
$registered = Invoke-VBox list vms
foreach ($name in 'mkzo2-pbx-a', 'mkzo2-pbx-b') {
    if ($registered -match ('^"' + $name + '" ') -or (Test-Path (Join-Path $vmRoot $name))) {
        throw "VM or VM directory already exists: $name"
    }
}

New-Item -ItemType Directory -Force -Path $vmRoot | Out-Null
$password = [Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(20))
Set-Content -LiteralPath $passwordFile -Value $password -NoNewline
foreach ($side in 'a', 'b') {
    $name = "mkzo2-pbx-$side"
    $port = if ($side -eq 'a') { 2221 } else { 2222 }
    $disk = Join-Path $vmRoot "$name/$name.vdi"
    Invoke-VBox createvm --name $name --ostype Debian13_64 --basefolder $vmRoot --register
    Invoke-VBox modifyvm $name --memory 2048 --cpus 2 --nic1 nat --nic2 hostonly --hostonlyadapter2 $adapter --natpf1 "ssh,tcp,127.0.0.1,$port,,22" --boot1 dvd --boot2 disk
    Invoke-VBox createmedium disk --filename $disk --size 16384 --format VDI
    Invoke-VBox storagectl $name --name SATA --add sata --controller IntelAhci
    Invoke-VBox storageattach $name --storagectl SATA --port 0 --device 0 --type hdd --medium $disk
    Invoke-VBox storageattach $name --storagectl SATA --port 1 --device 0 --type dvddrive --medium emptydrive
    & $vbox unattended install $name --iso $iso --user labadmin --password-file $passwordFile --hostname "pbx-$side.lab" --locale en_US --country CZ --time-zone Europe/Prague |
        ForEach-Object { if ($_ -notmatch '^\s*(user-password|password|admin-password)\s*=') { $_ } }
    if ($LASTEXITCODE -ne 0) { throw "Unattended installation failed for $name ($LASTEXITCODE)." }
    $preseed = Get-ChildItem -LiteralPath (Join-Path $vmRoot $name) -Filter '*-preseed.cfg' -File | Select-Object -First 1
    if (!$preseed) { throw "VirtualBox did not produce a Debian preseed for $name." }
    [IO.File]::AppendAllText($preseed.FullName, "`ntasksel tasksel/first multiselect standard`nd-i pkgsel/include string openssh-server sudo`n")
    Invoke-VBox startvm $name --type headless
}
