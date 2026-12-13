"""Runs automatically when the McpLabToolset plugin's Python path is mounted (PythonScriptPlugin)."""

from mcplab_toolset import toolsets

toolsets.registration.register()
