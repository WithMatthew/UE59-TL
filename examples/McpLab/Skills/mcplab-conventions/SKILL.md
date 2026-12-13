---
name: mcplab-conventions
description: Team conventions for agents editing the McpLab level through MCP. Read before making any change in the editor.
---

# McpLab agent conventions

This skill is served by the editor itself (ToolsetRegistry Markdown skill loader, `<Project>/Skills/`, see
`Engine/Extras/AgentTools/Skills/README.md`), so every MCP client connected to this editor can list it through
AgentSkillToolset (`ListSkills`, `GetSkills`) without any client-side setup.

1. Inspect first: use `McpLabLevelTools.count_actors_by_class` / `find_actors_by_tag` before editing.
2. Say what you will change, then call one WRITE tool per logical change, so each is one undo step.
3. Tag every actor you create with `agent`; the user reviews them with `find_actors_by_tag("agent")`.
4. Do not save packages or touch source control; the user does that after review.
5. Code execution, shell, file-system and source-control submit tools are blocked in this project
   (`Config/DefaultGame.ini`). Do not try to work around that; ask the user instead.
