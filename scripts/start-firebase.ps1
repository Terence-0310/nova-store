# Firebase Emulator Suite for development: Auth, Firestore, Realtime Database.
# Runs on this machine only (project id "demo-nova"): no Google account, no cost, data is not kept.
# Needs Node.js and JDK 21.
#   .\scripts\start-firebase.ps1              -> run until Ctrl+C; UI: http://localhost:4000
#   .\scripts\start-firebase.ps1 -TestRules   -> check the security rules, then stop
#
# The Firestore emulator cannot read files from a path with non-ASCII characters, so the project is
# mapped to a temporary drive letter (subst) while it runs.
param([switch]$TestRules, [string]$Drive = 'M')
. "$PSScriptRoot\_common.ps1"

if (Test-Path "${Drive}:\") { throw "Drive ${Drive}: is already in use (subst ${Drive}: /d removes a leftover mapping, or pass -Drive <free letter>)" }
subst "${Drive}:" $NovaRoot
$code = 1
try {
    Push-Location "${Drive}:\mobile"
    $ErrorActionPreference = 'Continue'   # the CLI writes notices to stderr
    if ($TestRules) {
        & npx.cmd -y $FirebaseTools emulators:exec --project demo-nova 'python -I firebase/test_rules.py'
    } else {
        & npx.cmd -y $FirebaseTools emulators:start --project demo-nova
    }
    $code = $LASTEXITCODE
} finally {
    Pop-Location
    subst "${Drive}:" /d
}
exit $code
