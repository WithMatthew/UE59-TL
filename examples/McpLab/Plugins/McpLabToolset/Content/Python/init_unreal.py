"""Runs automatically when the McpLabToolset plugin's Python path is mounted (PythonScriptPlugin)."""

import unreal

from mcplab_toolset import toolsets

# Registration.register() returns False (silently) when the ToolsetRegistry is not available.
if not toolsets.registration.register():
    unreal.log_warning('McpLab: ToolsetRegistry not available; McpLabLevelTools was NOT registered. '
                       'Is the ToolsetRegistry plugin enabled?')
else:
    unreal.log('McpLab: registered McpLabLevelTools')
