extends RefCounted
## The switch for the Scaraba castle chapter (docs/scaraba-castle-plan.md): on, the chapter replaces the old Scaraba and
## Valkoog story.

## (static so a test can turn the chapter off for one run)
static var live := true


## True while Sable is held somewhere: her arena is shut and she is not in it.
static func arena_shut() -> bool:
	return live and GameState.flag("leader_missing") and not GameState.flag("sable_rescued")
