function Get-WVMUbuntuClientSSHDirectory([object]$Record) {
    if ($Record.Token -cnotmatch '^[a-f0-9]{32}$' -or
        $Record.OwnerSID -cne [Security.Principal.WindowsIdentity]::GetCurrent().User.Value) {
        throw 'Ubuntu SSH client ownership differs.'
    }
    $directory = Join-Path $HOME ('.ssh\workstation-ubuntu-' + $Record.Token)
    Assert-UbuntuPath $directory
    return $directory
}

function Assert-WVMUbuntuClientSSHAccess([string]$Path, [string]$OwnerSID, [switch]$AllowOtherRead) {
    Assert-UbuntuPath $Path
    $acl = Get-Acl -LiteralPath $Path
    $descriptor = [Security.AccessControl.RawSecurityDescriptor]::new($acl.GetSecurityDescriptorBinaryForm(), 0)
    $trustedSIDs = @($OwnerSID, 'S-1-5-18', 'S-1-5-32-544')
    if ($null -eq $descriptor.Owner -or $descriptor.Owner.Value -notin $trustedSIDs -or
        $null -eq $descriptor.DiscretionaryAcl) {
        throw "Unsafe Ubuntu SSH owner or access list; path retained: $Path"
    }

    $otherRights = 0
    if ($AllowOtherRead) {
        # Win32 OpenSSH maps public-key read access to FILE_GENERIC_READ | FILE_EXECUTE.
        $otherRights = [int][Security.AccessControl.FileSystemRights]::ReadAndExecute -bor
            [int][Security.AccessControl.FileSystemRights]::Synchronize
    }
    # Windows PowerShell 5.1 needs numeric operands for the byte-backed AceFlags enum.
    $inheritOnlyFlag = [int][Security.AccessControl.AceFlags]::InheritOnly
    foreach ($ace in $descriptor.DiscretionaryAcl) {
        if ($AllowOtherRead -and (([int]($ace.AceFlags) -band $inheritOnlyFlag) -ne 0)) { continue }
        if ($ace -isnot [Security.AccessControl.QualifiedAce] -or
            ($ace.AceQualifier -eq 'AccessAllowed' -and $ace.SecurityIdentifier.Value -notin $trustedSIDs -and
             ($ace.AccessMask -band (-bnot $otherRights)))) {
            throw "Unsafe Ubuntu SSH permissions; path retained: $Path"
        }
    }
}

function Initialize-WVMUbuntuClientSSH([object]$Record) {
    $directory = Get-WVMUbuntuClientSSHDirectory $Record
    $parent = Split-Path -Parent $directory
    [IO.Directory]::CreateDirectory($parent) | Out-Null
    Assert-WVMUbuntuClientSSHAccess $parent $Record.OwnerSID -AllowOtherRead
    if (-not (Test-Path -LiteralPath $directory -PathType Container)) { New-WVMPrivateDirectory $directory }
    Assert-WVMUbuntuClientSSHAccess $directory $Record.OwnerSID

    foreach ($name in @('ssh-ed25519', 'ssh-ed25519.pub', 'known_hosts')) {
        $path = Join-Path $directory $name
        Assert-UbuntuPath $path
        if (Test-Path -LiteralPath $path) {
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Expected a regular Ubuntu SSH file: $path" }
            Assert-WVMUbuntuClientSSHAccess $path $Record.OwnerSID -AllowOtherRead:($name -ceq 'ssh-ed25519.pub')
        }
    }

    # Keep the previous alias usable until the new key has passed the pinned SSH probe.
    foreach ($name in @('ssh-ed25519', 'ssh-ed25519.pub')) {
        $old = Join-Path $Record.Root $name
        $new = Join-Path $directory $name
        Assert-UbuntuPath $old
        if (-not (Test-Path -LiteralPath $old)) { continue }
        $isPublicKey = $name -ceq 'ssh-ed25519.pub'
        Assert-WVMUbuntuClientSSHAccess $old $Record.OwnerSID -AllowOtherRead:$isPublicKey
        if (-not (Test-Path -LiteralPath $new)) {
            $partial = $new + '.partial'
            Assert-UbuntuPath $partial
            if (Test-Path -LiteralPath $partial -PathType Leaf) { Remove-Item -LiteralPath $partial }
            try {
                [IO.File]::Copy($old, $partial)
                Assert-WVMUbuntuClientSSHAccess $partial $Record.OwnerSID -AllowOtherRead:$isPublicKey
                [IO.File]::Move($partial, $new)
            } finally {
                if (Test-Path -LiteralPath $partial -PathType Leaf) { Remove-Item -LiteralPath $partial }
            }
        }
        if ((Get-FileHash -LiteralPath $old).Hash -cne (Get-FileHash -LiteralPath $new).Hash) {
            throw 'The old and new Ubuntu SSH identities differ; both locations were retained.'
        }
    }
    return $directory
}

function Publish-WVMUbuntuClientSSH([object]$Record, [string]$Directory) {
    # The SSH config writer uses Root as the directory containing the client files.
    Set-UbuntuSSHConfig ([pscustomobject]@{
        Phase = $Record.Phase; Name = $Record.Name; Token = $Record.Token
        UserName = $Record.UserName; Address = $Record.Address; Root = $Directory
    })

    foreach ($name in @('ssh-ed25519', 'ssh-ed25519.pub', 'known_hosts')) {
        $old = Join-Path $Record.Root $name
        Assert-UbuntuPath $old
        if (Test-Path -LiteralPath $old -PathType Leaf) { Remove-Item -LiteralPath $old }
    }
}

function Remove-WVMUbuntuClientSSH([object]$Record) {
    $directory = Get-WVMUbuntuClientSSHDirectory $Record
    if (-not (Test-Path -LiteralPath $directory -PathType Container)) { return }
    Assert-WVMUbuntuClientSSHAccess (Split-Path -Parent $directory) $Record.OwnerSID -AllowOtherRead
    Assert-WVMUbuntuClientSSHAccess $directory $Record.OwnerSID
    foreach ($name in @('ssh-ed25519', 'ssh-ed25519.pub', 'known_hosts', 'ssh-ed25519.partial', 'ssh-ed25519.pub.partial')) {
        $path = Join-Path $directory $name
        Assert-UbuntuPath $path
        if (Test-Path -LiteralPath $path -PathType Leaf) { Remove-Item -LiteralPath $path }
    }
    if (-not @(Get-ChildItem -LiteralPath $directory -Force).Count) {
        Remove-Item -LiteralPath $directory
    }
}
