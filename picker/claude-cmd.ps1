# Run by picker\bin\claude.cmd (Command Prompt): loads the picker and runs it.
. "$PSScriptRoot\picker.ps1"
claude @args
exit $LASTEXITCODE
