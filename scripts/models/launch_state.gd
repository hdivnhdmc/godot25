class_name LaunchState
## Enumerates real launch button and process lifecycle states.

const READY_TO_PLAY := "READY_TO_PLAY"
const CHECKING_FILES := "CHECKING_FILES"
const PREPARING_JAVA := "PREPARING_JAVA"
const PREPARING_GAME := "PREPARING_GAME"
const LAUNCHING := "LAUNCHING"
const GAME_RUNNING := "GAME_RUNNING"
const GAME_CLOSED := "GAME_CLOSED"
const LAUNCH_FAILED := "LAUNCH_FAILED"


static func label_for(state: String) -> String:
	match state:
		READY_TO_PLAY: return "PLAY"
		CHECKING_FILES: return "Checking Files..."
		PREPARING_JAVA: return "Preparing Java..."
		PREPARING_GAME: return "Preparing Game..."
		LAUNCHING: return "Launching..."
		GAME_RUNNING: return "Game Running (Stop)"
		GAME_CLOSED: return "Game Closed — Play Again"
		LAUNCH_FAILED: return "Launch Failed — Retry"
		_: return "PLAY"
