@AGENTS.md

## Claude Code

- Project skills are links in `.claude/skills/` to folders in `.agents/skills/`. To add a skill, put it in `.agents/skills/<name>/` and link it with `ln -s ../../.agents/skills/<name> .claude/skills/<name>`, so Codex and Claude share one copy.
- `.mcp.json` declares the Aseprite MCP server, the same one as `.codex/config.toml`. When you change its version, change both files.
