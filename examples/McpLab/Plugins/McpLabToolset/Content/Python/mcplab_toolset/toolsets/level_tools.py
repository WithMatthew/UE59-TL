"""McpLab: a small toolset that demonstrates READ vs WRITE tools.

Learning points (see docs/30-mcp/03-writing-tools.md):
  * A toolset is a UClass deriving from unreal.ToolsetDefinition; each tool is a
    static, fully type-annotated method decorated with @toolset_registry.tool_call.
  * The docstring (summary + Args/Returns) becomes the tool description that the
    agent reads. Write it for the model, not for humans only.
  * mode= is baked into the schema as annotations.accessMode; MCP derives
    readOnlyHint from it. Omitting mode means EXECUTE (the most dangerous class).
  * Tools run on the game thread. Keep them short; the editor is blocked meanwhile.
  * Undo is NOT automatic: wrap mutations in unreal.ScopedEditorTransaction.
  * Raise exceptions for errors; the registry turns them into tool errors.
"""

import unreal

import toolset_registry

_MAX_RESULTS = 500
_AGENT_TAG = 'agent'


@unreal.ustruct()
class McpLabClassCount(unreal.StructBase):
    """How many actors of one class are in the editor level."""
    class_name = unreal.uproperty(str, meta={'ToolTip': 'Actor class name, e.g. StaticMeshActor'})
    count = unreal.uproperty(int)


def _actor_subsystem() -> unreal.EditorActorSubsystem:
    return unreal.get_editor_subsystem(unreal.EditorActorSubsystem)


def _class_count(class_name: str, count: int) -> McpLabClassCount:
    # Same construction style as ToolsetRegistry's demo_toolset.py: default-construct, then assign.
    entry = McpLabClassCount()
    entry.class_name = class_name
    entry.count = count
    return entry


@unreal.uclass()
class McpLabLevelTools(unreal.ToolsetDefinition):
    """Inspect and make small, undoable edits to actors in the currently open editor level."""

    @toolset_registry.tool_call(mode=unreal.ToolAccessMode.READ)
    @staticmethod
    def count_actors_by_class(class_filter: str = '') -> list[McpLabClassCount]:
        """Counts actors in the open editor level, grouped by class, largest first.

        Args:
            class_filter: Optional case-insensitive substring; only classes whose
                name contains it are returned. Empty means all classes.
        Returns:
            One entry per class with its actor count.
        """
        counts: dict[str, int] = {}
        needle = class_filter.lower()
        for actor in _actor_subsystem().get_all_level_actors():
            name = actor.get_class().get_name()
            if needle and needle not in name.lower():
                continue
            counts[name] = counts.get(name, 0) + 1
        ordered = sorted(counts.items(), key=lambda kv: (-kv[1], kv[0]))
        return [_class_count(k, v) for k, v in ordered]

    @toolset_registry.tool_call(mode=unreal.ToolAccessMode.READ)
    @staticmethod
    def find_actors_by_tag(tag: str) -> list[str]:
        """Finds actors in the open editor level that carry an actor tag.

        Args:
            tag: Exact actor tag (FName), e.g. "agent".
        Returns:
            Object paths of matching actors (at most 500).
        """
        if not tag:
            raise ValueError('tag must not be empty')
        wanted = unreal.Name(tag)
        found = [a.get_path_name() for a in _actor_subsystem().get_all_level_actors()
                 if wanted in a.tags]
        return found[:_MAX_RESULTS]

    @toolset_registry.tool_call(mode=unreal.ToolAccessMode.WRITE)
    @staticmethod
    def spawn_point_light(location: unreal.Vector, label: str, intensity: float = 5000.0) -> str:
        """Spawns one PointLight in the open editor level as a single undoable transaction.

        The actor is tagged "agent" so agent-made changes can be found and reviewed
        later with find_actors_by_tag("agent").

        Args:
            location: World location in centimetres.
            label: Outliner label for the new actor (non-empty).
            intensity: Light intensity in the light's units; 0 to 100000.
        Returns:
            Object path of the spawned actor.
        """
        if not label:
            raise ValueError('label must not be empty')
        if not 0.0 <= intensity <= 100000.0:
            raise ValueError('intensity must be within 0..100000')

        with unreal.ScopedEditorTransaction('McpLab: spawn point light'):
            actor = _actor_subsystem().spawn_actor_from_class(unreal.PointLight, location)
            if actor is None:
                raise RuntimeError('spawn failed (is a level open?)')
            actor.set_actor_label(label)
            actor.set_editor_property('tags', list(actor.tags) + [unreal.Name(_AGENT_TAG)])
            actor.point_light_component.set_editor_property('intensity', intensity)
        return actor.get_path_name()
