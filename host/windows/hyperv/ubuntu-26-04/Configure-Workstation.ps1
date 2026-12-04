function Test-WorkstationMenuTerminal([int]$Rows) {
    return $Host.Name -eq 'ConsoleHost' -and -not [Console]::IsInputRedirected -and
        -not [Console]::IsOutputRedirected -and [Console]::WindowHeight -ge $Rows -and [Console]::WindowWidth -ge 64
}

function Read-WorkstationMenu($Catalog, [hashtable]$Selection) {
    $options = @($Catalog.languages) + @($Catalog.components)
    $menu = $Catalog.menu
    $groups = @(
        @{ Title = 'Languages'; Options = $Catalog.languages }
        @{ Title = 'Tools'; Options = $Catalog.components }
    )
    $index = 0
    while (Test-WorkstationMenuTerminal ($options.Count + 8)) {
        Clear-Host
        Write-Host $menu.title -ForegroundColor Cyan
        Write-Host $menu.instructions
        $offset = 0
        foreach ($group in $groups) {
            Write-Host $group.Title -ForegroundColor Cyan
            foreach ($option in $group.Options) {
                $mark = if ($selection.ContainsKey($option.id)) { 'x' } else { ' ' }
                $prefix = if ($offset -eq $index) { '>' } else { ' ' }
                $line = '{0} [{1}] {2}' -f $prefix, $mark, $option.label
                if ($offset -eq $index) {
                    Write-Host $line -ForegroundColor Black -BackgroundColor Cyan
                } elseif ($mark -eq 'x') {
                    Write-Host $line -ForegroundColor Green
                } else {
                    Write-Host $line
                }
                $offset++
            }
        }
        Write-Host ('Selected: ' + $Selection.Count)
        Write-Host $menu.navigation -ForegroundColor Cyan
        Write-Host $menu.exit_keys
        try { $key = [Console]::ReadKey($true).Key } catch [InvalidOperationException] { break }
        switch ($key) {
            UpArrow { $index = ($index + $options.Count - 1) % $options.Count }
            DownArrow { $index = ($index + 1) % $options.Count }
            Spacebar {
                $id = $options[$index].id
                if ($selection.ContainsKey($id)) { $selection.Remove($id) } else { $selection[$id] = $true }
            }
            Enter {
                Clear-Host
                return $Selection
            }
            Escape { return $null }
        }
    }

    while ($true) {
        Write-Host $menu.title -ForegroundColor Cyan
        Write-Host $menu.instructions
        $number = 0
        foreach ($group in $groups) {
            Write-Host $group.Title -ForegroundColor Cyan
            foreach ($option in $group.Options) {
                $number++
                $mark = if ($selection.ContainsKey($option.id)) { 'x' } else { ' ' }
                Write-Host ('  {0,2}. [{1}] {2}' -f $number, $mark, $option.label)
            }
        }
        $answer = ([string](Read-Host $menu.number_prompt)).Trim()
        if (-not $answer) { return $selection }
        if ($answer -eq 's') { return $null }
        if ($answer -eq '-') {
            $Selection = @{}
            continue
        }
        $chosen = @{}
        $valid = $true
        foreach ($part in $answer.Split(',')) {
            $number = 0
            if ($part.Trim() -notmatch '^[0-9]{1,2}$' -or
                -not [int]::TryParse($part.Trim(), [ref]$number) -or $number -lt 1 -or $number -gt $options.Count) {
                $valid = $false
                break
            }
            $chosen[$options[$number - 1].id] = $true
        }
        if ($valid) { $Selection = $chosen }
        else { Write-Host 'Enter valid item numbers from the list.' -ForegroundColor Yellow }
    }
}

function Write-WorkstationReview($Catalog, [string[]]$Languages, [string[]]$Components, [string[]]$Added) {
    Write-Host $Catalog.menu.review_title -ForegroundColor Cyan
    Write-Host 'Base Ubuntu tools, shell and security setup: Included'
    $groups = @(
        @{ Title = 'Languages'; Options = $Catalog.languages; Chosen = $Languages }
        @{ Title = 'Tools'; Options = $Catalog.components; Chosen = $Components }
    )
    foreach ($group in $groups) {
        $options = @($group.Options | Where-Object { $_.id -in $group.Chosen })
        Write-Host ''
        Write-Host ('{0} ({1})' -f $group.Title, $options.Count) -ForegroundColor Cyan
        if (-not $options.Count) { Write-Host '  None selected' }
        foreach ($option in $options) {
            $required = if ($option.id -in $Added) { ' (added as a dependency)' } else { '' }
            Write-Host ("  [x] " + $option.label + $required)
            if ($option.PSObject.Properties['detail']) { Write-Host ('      ' + $option.detail) }
        }
    }
    Write-Host ''
}

function Read-WorkstationConfiguration([string]$CatalogPath) {
    if (-not $CatalogPath) { $CatalogPath = Join-Path $PSScriptRoot '..\..\..\..\ansible\setup-options.json' }
    $catalog = Get-Content -LiteralPath $CatalogPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $selection = @{}
    $record = [pscustomobject]@{Enabled=$false;State='Pending';GitName='';GitEmail='';Languages=@();Components=@();SourceHash=''}
    do {
        $selection = Read-WorkstationMenu $catalog $selection
        if ($null -eq $selection) { return $record }
        $languages = @($catalog.languages | Where-Object { $selection.ContainsKey($_.id) } | ForEach-Object id)
        $selectedTools = @($catalog.components | Where-Object { $selection.ContainsKey($_.id) })
        $components = @($selectedTools | ForEach-Object id)
        $required = @(
            foreach ($option in $selectedTools) {
                if ($option.PSObject.Properties['requires']) { $option.requires }
            }
        )
        $added = @($required | Where-Object { $_ -notin $languages } | Select-Object -Unique)
        $languages += $added
        Write-WorkstationReview $catalog $languages $components $added
        do {
            $answer = ([string](Read-Host $catalog.menu.review_prompt)).Trim()
        } while ($answer -notin @('', 'a', 'b', 's'))
        if ($answer -eq 's') { return $record }
    } while ($answer -ne 'a')

    if ('dotfiles' -in $components) {
        do { $record.GitName = (Read-Host 'Git author name').Trim() } while (-not $record.GitName -or $record.GitName -match '[\r\n]')
        do { $record.GitEmail = (Read-Host 'Git author email').Trim() } while ($record.GitEmail -notmatch '^[^\s@]+@[^\s@]+$')
    }
    $record.Enabled = $true
    $record.Languages = $languages
    $record.Components = $components
    return $record
}


function New-WorkstationBundle([string]$Path) {
    $repository=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..\..'))
    if(-not(Get-Command git.exe -ErrorAction SilentlyContinue)){throw 'Git is required to package this checkout.'}
    $files=@(& git.exe -C $repository -c core.quotepath=false ls-files -- ansible dotfiles ansible.cfg)
    if($LASTEXITCODE -ne 0){throw 'Could not list the checkout source files.'}
    if('ansible/site.yml' -notin $files -or 'ansible.cfg' -notin $files){throw 'Workstation playbook/configuration is missing.'}
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $archive=[IO.Compression.ZipFile]::Open($Path,[IO.Compression.ZipArchiveMode]::Create)
    try{
        foreach($name in @($files)+@('THIRD_PARTY_NOTICES.md','configure-workstation.py')){
            if($name -eq 'ansible/host_vars/localhost.yml'){continue}
            if($name -match '(^/|\\|(^|/)\.\.(/|$)|[\r\n])'){throw 'Invalid source archive path.'}
            $source=if($name -eq 'configure-workstation.py'){Join-Path $PSScriptRoot $name}else{Join-Path $repository $name}
            Assert-PackerPath $source
            if(-not(Test-Path -LiteralPath $source -PathType Leaf)){throw "Tracked source file is missing: $name"}
            $bytes=[IO.File]::ReadAllBytes($source)
            # Normalize UTF-8 text for Linux while retaining binary assets byte for byte.
            try {
                $encoding = [Text.UTF8Encoding]::new($false, $true)
                $text = $encoding.GetString($bytes).TrimStart([char]0xFEFF)
                if (-not $text.Contains([string][char]0)) {
                    $bytes = $encoding.GetBytes($text.Replace("`r`n", "`n"))
                }
            } catch [Text.DecoderFallbackException] {}
            $entry=$archive.CreateEntry($name)
            $stream=$entry.Open()
            try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
        }
    }finally{$archive.Dispose()}
}

function Invoke-UbuntuWorkstation([object]$Record, [string]$IdentityFile, [string]$KnownHostsFile) {
    if(-not $Record.Workstation.Enabled -or $Record.Workstation.State -eq 'Complete'){return}
    $directory=Join-Path $Record.Root 'workstation'
    Assert-PackerPath $directory
    if(-not(Test-Path -LiteralPath $directory)){New-Item -ItemType Directory -Path $directory|Out-Null}
    $bundle=Join-Path $directory 'source.zip'
    if(-not $Record.Workstation.SourceHash){
        if(Test-Path -LiteralPath $bundle){throw 'Unrecorded source bundle retained; inspect before retrying.'}
        $temporary=$bundle+'.partial'
        try{
            New-WorkstationBundle $temporary
            [IO.File]::Move($temporary,$bundle)
        }finally{if(Test-Path -LiteralPath $temporary){Remove-Item -LiteralPath $temporary}}
        $Record.Workstation.SourceHash=(Get-FileHash -LiteralPath $bundle).Hash.ToLowerInvariant()
        Save-WVMRecord $Record
    }
    if((Get-FileHash -LiteralPath $bundle).Hash -ine $Record.Workstation.SourceHash){throw 'Recorded Workstation source bundle changed.'}
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $archive=[IO.Compression.ZipFile]::OpenRead($bundle)
    $runner=Join-Path $directory 'configure-workstation.py'
    try{
        $entry=$archive.GetEntry('configure-workstation.py')
        if(-not $entry){throw 'Bundle runner is missing.'}
        $reader=New-Object IO.StreamReader($entry.Open())
        try{Save-PackerText $runner $reader.ReadToEnd()}finally{$reader.Dispose()}
    }finally{$archive.Dispose()}
    $ssh=Join-Path ([Environment]::SystemDirectory) 'OpenSSH\ssh.exe'
    $scp=Join-Path ([Environment]::SystemDirectory) 'OpenSSH\scp.exe'
    $options=@('-F','NUL','-i',$IdentityFile,'-o','BatchMode=yes','-o','IdentityAgent=none','-o','IdentitiesOnly=yes','-o','ForwardAgent=no','-o','ClearAllForwardings=yes','-o','PermitLocalCommand=no','-o','StrictHostKeyChecking=yes','-o',('HostKeyAlias=workstation-ubuntu-'+$Record.Token),'-o',('UserKnownHostsFile="'+$KnownHostsFile.Replace('\','/')+'"'),'-o','GlobalKnownHostsFile=NUL','-o','ConnectTimeout=15')
    $target=$Record.UserName+'@'+$Record.Address
    $remote='.local/state/workstation-bootstrap/'+$Record.Token+'/configure'
    $verify='case $(cat /etc/workstation-bootstrap-id 2>/dev/null) in ''{0}'') umask 077 && mkdir -p ''{1}'' ;; *) exit 20 ;; esac' -f $Record.Token,$remote
    & $ssh @options $target $verify
    if($LASTEXITCODE){throw 'Guest identity could not be verified before Workstation configuration.'}
    & $scp @options $bundle ($target+':'+$remote+'/source.zip')
    if($LASTEXITCODE){throw 'Workstation source upload failed; VM retained.'}
    & $scp @options $runner ($target+':'+$remote+'/configure-workstation.py')
    if($LASTEXITCODE){throw 'Workstation runner upload failed; VM retained.'}
    $settings=@{git_user_name=$Record.Workstation.GitName;git_user_email=$Record.Workstation.GitEmail;components=@($Record.Workstation.Components);languages=@($Record.Workstation.Languages)}|ConvertTo-Json -Compress
    $encoded=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($settings))
    $Record.Workstation.State='Running';Save-WVMRecord $Record
    Write-Host 'Configuring Workstation inside Ubuntu. Enter your sudo password in the guest prompt.'
    $command="python3 '$remote/configure-workstation.py' '$remote/source.zip' '$($Record.Workstation.SourceHash)' '$($Record.Token)' '$encoded'"
    & $ssh -t @options $target $command
    if($LASTEXITCODE){throw 'Workstation configuration stopped; the VM is ready. Retry with wvm configure VM_NAME.'}
    $Record.Workstation.State='Complete';Save-WVMRecord $Record
    Write-Host 'Workstation configuration completed. Open a new SSH session for shell/group changes.'
}
