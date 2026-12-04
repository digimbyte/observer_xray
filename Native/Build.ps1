$ErrorActionPreference = 'Stop'
& gcc -shared -O2 -Wall -Wextra -static-libgcc -s -o (Join-Path $PSScriptRoot '..\ObserverRecovery.dll') (Join-Path $PSScriptRoot 'ObserverRecovery.c')
if ($LASTEXITCODE -ne 0) { throw 'ObserverRecovery build failed.' }
& gcc -shared -O2 -Wall -Wextra -static-libgcc -s -o (Join-Path $PSScriptRoot '..\ObserverRender.dll') (Join-Path $PSScriptRoot 'ObserverRender.c')
if ($LASTEXITCODE -ne 0) { throw 'ObserverRender build failed.' }
& gcc -shared -O2 -Wall -Wextra -static-libgcc -s -o (Join-Path $PSScriptRoot '..\ObserverFireSword.dll') (Join-Path $PSScriptRoot 'ObserverFireSword.c')
if ($LASTEXITCODE -ne 0) { throw 'ObserverFireSword build failed.' }
