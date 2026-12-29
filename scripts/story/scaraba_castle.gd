extends RefCounted
## The switch for the Scaraba castle chapter (docs/scaraba-castle-plan.md). Off until its rooms are registered and its
## beats are wired: while off, every beat of the chapter is quiet and the old Scaraba and Valkoog story runs.

## (static so a test can turn the chapter on for one run)
static var live := false


## True while Sable is held somewhere: her arena is shut and she is not in it.
static func arena_shut() -> bool:
	return live and GameState.flag("leader_missing") and not GameState.flag("sable_rescued")
