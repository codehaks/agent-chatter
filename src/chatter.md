---
description: Agent Chatter - switch the voice cast, preview it, or turn it off
argument-hint: "[profile] [en|fa|mix] | random [profiles...] [en|fa|mix] | preview | off"
allowed-tools: Bash(pwsh -NoProfile -File {{CHATTER_HOME}}/chatter.ps1:*)
---

!`pwsh -NoProfile -File {{CHATTER_HOME}}/chatter.ps1 $ARGUMENTS`

The output above comes from Agent Chatter. Show it to the user as-is, in a code block if it is a list. Do not run any other command.
