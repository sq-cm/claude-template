@echo off
:: Run once after cloning to configure your local instance.
::
:: Maintainer install: set CLAUDE_TEMPLATE_MAINTAINER=1 before running.
:: Maintainer mode keeps push enabled and skips the read-only gate.

setlocal

:: Work in the vault this script lives in, whatever folder it was run from.
cd /d "%~dp0" || exit /b 1
if not exist "AGENTS.md" (
  echo [FAIL] This doesn't look like the vault folder: "%CD%"
  exit /b 1
)
if not exist ".githooks\" (
  echo [FAIL] This doesn't look like the vault folder: "%CD%"
  exit /b 1
)
if not exist ".git" (
  echo [FAIL] This doesn't look like the vault folder: "%CD%"
  exit /b 1
)

echo === Vault install ===

if "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" (
  echo   Maintainer mode detected ^(CLAUDE_TEMPLATE_MAINTAINER=1^)
  echo   Push will remain enabled.
) else (
  :: 1. Block push to upstream (this is someone else's template repo)
  git remote get-url origin >nul 2>&1
)

:: The origin check, the set-url, and the %RESOLVED_PUSH% set-then-read below
:: are each their own top-level statement, never sharing a ( ) block with
:: another one -- without EnableDelayedExpansion (this script never turns it
:: on, see the setlocal line above), a variable inside a parenthesised block
:: is expanded once when the block is parsed, not when it runs, so a
:: same-block read would see the value from before this script started. A
:: second, unrelated trap: `exit /b` two ( ) levels deep (an inner if nested
:: inside the outer else above) does not propagate its exit code to the
:: process when this script is run directly rather than `call`ed -- confirmed
:: empirically -- so this check also had to move out to its own top-level
:: statement. Mirrors the git-hooks verification block below, which nests
:: only one level deep and does not hit either trap.
if not "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" if errorlevel 1 (
  echo [FAIL] No 'origin' remote -- cannot block push. Clone this repo with git and re-run.
  exit /b 1
)
if not "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" git remote set-url --push origin no_push
if not "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" for /f "delims=" %%i in ('git remote get-url --push origin') do set RESOLVED_PUSH=%%i
if not "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" if "%RESOLVED_PUSH%"=="no_push" (
  echo [OK] Push to upstream blocked ^(fetch-only^)
) else (
  echo [FAIL] Push NOT blocked -- push URL is '%RESOLVED_PUSH%' ^(expected 'no_push'^)
  exit /b 1
)

:: 2. Activate git hooks
git config core.hooksPath .githooks
for /f "delims=" %%i in ('git config --get core.hooksPath') do set RESOLVED_HOOKS=%%i
if "%RESOLVED_HOOKS%"==".githooks" (
  echo [OK] Git hooks activated ^(core.hooksPath=%RESOLVED_HOOKS%^)
) else (
  echo [FAIL] Git hooks NOT activated -- got: '%RESOLVED_HOOKS%' ^(expected '.githooks'^)
  exit /b 1
)

:: 2a. Executable bits -- Windows note.
::     install.sh runs chmod +x on .githooks/, .claude/hooks/*.sh, Vault/Scripts/*.sh,
::     and .claude/skills/**/*.sh after this block. Exec bits do not exist on Windows,
::     so that step is a deliberate no-op here. Executable permissions are managed via
::     the committed git index mode (100755) and .gitattributes; no working-tree chmod
::     is required on Windows and none is attempted.
::
:: 2b. Ignore working-tree exec-bit changes (stops phantom mode-diff noise on Windows).
::     Local-only config -- git can't version it, so each clone sets it here.
git config core.fileMode false
set "RESOLVED_FILEMODE="
for /f "delims=" %%i in ('git config --get core.fileMode') do set RESOLVED_FILEMODE=%%i
if "%RESOLVED_FILEMODE%"=="false" (
  echo [OK] core.fileMode=false ^(exec-bit diff noise suppressed^)
) else (
  echo [FAIL] core.fileMode NOT set -- got: '%RESOLVED_FILEMODE%' ^(expected 'false'^)
  exit /b 1
)

:: Steps 3-3b check each operation before printing [OK]. Every check is its own
:: top-level statement, gated by a flag set from "if not exist" on the
:: destination (the SEED_NOTES pattern), for the reason in the comment above
:: the push block. The size reads (the ~z modifier) give a file's size in
:: bytes, or nothing when the file does not exist.

:: 3. Copy env file if not present
set "SEED_ENV=no"
if not exist .env set "SEED_ENV=yes"
if "%SEED_ENV%"=="no" echo      .env already exists, skipping
set "SAMPLE_SIZE="
if "%SEED_ENV%"=="yes" for %%F in (".env.example") do set "SAMPLE_SIZE=%%~zF"
if "%SEED_ENV%"=="yes" if "%SAMPLE_SIZE%"=="" (
  echo [FAIL] .env.example is missing -- cannot create .env
  exit /b 1
)
if "%SEED_ENV%"=="yes" if "%SAMPLE_SIZE%"=="0" (
  echo [FAIL] .env.example is empty -- cannot create .env
  exit /b 1
)
if "%SEED_ENV%"=="yes" copy ".env.example" ".env" >nul
if "%SEED_ENV%"=="yes" if errorlevel 1 (
  echo [FAIL] Could not copy .env.example to .env
  exit /b 1
)
set "DEST_SIZE="
if "%SEED_ENV%"=="yes" for %%F in (".env") do set "DEST_SIZE=%%~zF"
if "%SEED_ENV%"=="yes" if "%DEST_SIZE%"=="" (
  echo [FAIL] .env is missing after the copy
  exit /b 1
)
if "%SEED_ENV%"=="yes" if "%DEST_SIZE%"=="0" (
  echo [FAIL] .env is empty after the copy
  exit /b 1
)
if "%SEED_ENV%"=="yes" echo [OK] .env created -- open it and add your credentials

:: 3a. Seed per-clone local memory if not present (gitignored; MEMORY.md stays template-owned)
set "SEED_CTX=no"
if not exist "Vault\Memory\context.md" set "SEED_CTX=yes"
if "%SEED_CTX%"=="no" echo      Vault\Memory\context.md already exists, skipping
set "SAMPLE_SIZE="
if "%SEED_CTX%"=="yes" for %%F in ("Vault\Memory\context.example.md") do set "SAMPLE_SIZE=%%~zF"
if "%SEED_CTX%"=="yes" if "%SAMPLE_SIZE%"=="" (
  echo [FAIL] Vault\Memory\context.example.md is missing -- cannot create Vault\Memory\context.md
  exit /b 1
)
if "%SEED_CTX%"=="yes" if "%SAMPLE_SIZE%"=="0" (
  echo [FAIL] Vault\Memory\context.example.md is empty -- cannot create Vault\Memory\context.md
  exit /b 1
)
if "%SEED_CTX%"=="yes" copy "Vault\Memory\context.example.md" "Vault\Memory\context.md" >nul
if "%SEED_CTX%"=="yes" if errorlevel 1 (
  echo [FAIL] Could not copy Vault\Memory\context.example.md to Vault\Memory\context.md
  exit /b 1
)
set "DEST_SIZE="
if "%SEED_CTX%"=="yes" for %%F in ("Vault\Memory\context.md") do set "DEST_SIZE=%%~zF"
if "%SEED_CTX%"=="yes" if "%DEST_SIZE%"=="" (
  echo [FAIL] Vault\Memory\context.md is missing after the copy
  exit /b 1
)
if "%SEED_CTX%"=="yes" if "%DEST_SIZE%"=="0" (
  echo [FAIL] Vault\Memory\context.md is empty after the copy
  exit /b 1
)
if "%SEED_CTX%"=="yes" echo [OK] Vault\Memory\context.md created from template -- your local team memory

:: 3b. Seed the scratchpad Workspace\Inbox\Notes.md if not present (gitignored; yours to edit freely).
::     Skipped while an old-layout Notes.md is waiting to be moved there: seeding would make the move stop on a clash.
set "OLD_NOTES="
set "MOVE_CMD=bash Vault/Scripts/migrate-to-workspace.sh"
if exist "Notes\Personal\Notes.md" set "OLD_NOTES=Notes\Personal\Notes.md"
if exist "Notes\Personal\Notes.md" set "MOVE_CMD=bash Vault/Scripts/migrate-notes-to-inbox.sh, then bash Vault/Scripts/migrate-to-workspace.sh"
if exist "Inbox\Team\Notes.md" set "OLD_NOTES=Inbox\Team\Notes.md"
if exist "Inbox\Personal\Notes.md" set "OLD_NOTES=Inbox\Personal\Notes.md"
if exist "Inbox\Notes.md" set "OLD_NOTES=Inbox\Notes.md"
set "SEED_NOTES=yes"
if defined OLD_NOTES set "SEED_NOTES=pending"
if exist "Workspace\Inbox\Notes.md" set "SEED_NOTES=exists"
if "%SEED_NOTES%"=="yes" if not exist "Workspace\Inbox" mkdir "Workspace\Inbox"
if "%SEED_NOTES%"=="yes" if not exist "Workspace\Inbox\" (
  echo [FAIL] Could not create the folder Workspace\Inbox
  exit /b 1
)
set "SAMPLE_SIZE="
if "%SEED_NOTES%"=="yes" for %%F in ("Resources\Onboarding\Notes.example.md") do set "SAMPLE_SIZE=%%~zF"
if "%SEED_NOTES%"=="yes" if "%SAMPLE_SIZE%"=="" (
  echo [FAIL] Resources\Onboarding\Notes.example.md is missing -- cannot create Workspace\Inbox\Notes.md
  exit /b 1
)
if "%SEED_NOTES%"=="yes" if "%SAMPLE_SIZE%"=="0" (
  echo [FAIL] Resources\Onboarding\Notes.example.md is empty -- cannot create Workspace\Inbox\Notes.md
  exit /b 1
)
if "%SEED_NOTES%"=="yes" copy "Resources\Onboarding\Notes.example.md" "Workspace\Inbox\Notes.md" >nul
if "%SEED_NOTES%"=="yes" if errorlevel 1 (
  echo [FAIL] Could not copy Resources\Onboarding\Notes.example.md to Workspace\Inbox\Notes.md
  exit /b 1
)
set "DEST_SIZE="
if "%SEED_NOTES%"=="yes" for %%F in ("Workspace\Inbox\Notes.md") do set "DEST_SIZE=%%~zF"
if "%SEED_NOTES%"=="yes" if "%DEST_SIZE%"=="" (
  echo [FAIL] Workspace\Inbox\Notes.md is missing after the copy
  exit /b 1
)
if "%SEED_NOTES%"=="yes" if "%DEST_SIZE%"=="0" (
  echo [FAIL] Workspace\Inbox\Notes.md is empty after the copy
  exit /b 1
)
if "%SEED_NOTES%"=="yes" echo [OK] Workspace\Inbox\Notes.md created from template -- your personal scratchpad
if "%SEED_NOTES%"=="exists" echo      Workspace\Inbox\Notes.md already exists, skipping
if "%SEED_NOTES%"=="pending" echo      Workspace\Inbox\Notes.md not seeded -- your %OLD_NOTES% moves there at your next Claude Code session, or run: %MOVE_CMD%

echo.
if "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" (
  echo Maintainer install complete.
  echo   - pre-commit + pre-push hooks honour CLAUDE_TEMPLATE_MAINTAINER=1 -- your commits and pushes work normally.
  echo   - Make it persistent: setx CLAUDE_TEMPLATE_MAINTAINER 1 ^(new shells only -- restart your terminal to pick it up^)
) else (
  echo Teammate install complete.
  echo   - You can edit Workspace\ freely -- it's gitignored.
  echo   - Commits touching other paths are blocked by .githooks\pre-commit.
  echo   - Pushes are blocked ^(push URL set to 'no_push' + pre-push hook^).
  echo   - Template updates arrive automatically ^(at most once a day, at session start^). Run /update in Claude Code to pull now.
)
echo.
echo Next steps:
echo   1. Open Claude Code in this folder. SessionStart hook runs /onboard automatically.
echo   2. If onboarding flow didn't appear, run /onboard manually.
echo   3. New users: read Resources\Onboarding\team-onboarding-guide.md
echo   4. Maintainers/ops: see Resources\Onboarding\SETUP.md

endlocal
