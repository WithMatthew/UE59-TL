"""Toolset registration for McpLab (pattern: Engine/Plugins/Experimental/Toolsets/*/Content/Python)."""

from toolset_registry.registration import Registration

from mcplab_toolset.toolsets.level_tools import McpLabLevelTools

registration = Registration([McpLabLevelTools])
