extends RefCounted
class_name RtsTypes

# Shared RTS domain constants and enums for Phase 1 foundation.
# Keep M1A2 Abrams excluded; do not define unverified Ural-MRAP placeholder stats here.

const SAVE_SCHEMA_RTS_VERSION: int = 2

const FACTION_PLAYER := "player"
const FACTION_ALLY := "ally"
const FACTION_CIVILIAN := "civilian"
const FACTION_ZOMBIE := "zombie"
const FACTION_NEUTRAL := "neutral"

const UNIT_CLASS_INFANTRY := "infantry"
const UNIT_CLASS_APC := "apc"
const UNIT_CLASS_RECON := "recon"
const UNIT_CLASS_LOGISTICS := "logistics"
const UNIT_CLASS_COMMAND := "command"
const UNIT_CLASS_AIR := "air"
const UNIT_CLASS_TRANSPORT := "transport"
const UNIT_CLASS_ENGINEER := "engineer"
const UNIT_CLASS_MEDIC := "medic"

const CMD_NONE := "none"
const CMD_STOP := "stop"
const CMD_HOLD := "hold"
const CMD_MOVE := "move"
const CMD_ATTACK_MOVE := "attack_move"
const CMD_ATTACK_TARGET := "attack_target"
const CMD_FOLLOW := "follow"
const CMD_INTERACT := "interact"

const VALID_COMMANDS := [
	CMD_NONE,
	CMD_STOP,
	CMD_HOLD,
	CMD_MOVE,
	CMD_ATTACK_MOVE,
	CMD_ATTACK_TARGET,
	CMD_FOLLOW,
	CMD_INTERACT,
]

static func is_valid_command(cmd_type: String) -> bool:
	return cmd_type in VALID_COMMANDS
