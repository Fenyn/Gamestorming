@echo off
rem Starts Claude Code in this repo with the in-game bug channel turned on.
rem Extra arguments pass through, for example: claude-bugs.cmd --continue
cd /d "%~dp0..\.."
claude --dangerously-load-development-channels server:bug-channel %*
