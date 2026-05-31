-- ModuleScript: ReplicatedStorage/Modules/GameConfig
-- REPLACE all placeholder IDs with your real Gamepass and Badge IDs from Creator Hub.

return {
	-- Race settings
	NUM_LINES        = 10,
	MIN_PLAYERS      = 1, -- TEMP: set back to 2 before publishing
	MAX_PLAYERS      = 8,
	COUNTDOWN_TIME   = 5,   -- seconds before race starts
	INTERMISSION_TIME = 15, -- seconds between games

	-- Flash timing
	FLASH_WINDOW       = 2.0, -- seconds after flash that a normal tap is valid
	FLASH_EXTRA_WINDOW = 0.4, -- extra seconds granted by Reflex Boost
	FLASH_MIN_DELAY    = 1.5, -- minimum wait between flashes (seconds)
	FLASH_MAX_DELAY    = 4.0, -- maximum wait between flashes (seconds)

	-- Ability cooldowns
	ELIMINATOR_COOLDOWN = 30, -- seconds

	-- Track geometry
	TRACK_START_Z  = -55,
	TRACK_LENGTH   = 110, -- studs from line 1 to line 10
	LANE_SPACING   = 8,   -- studs between player lanes

	-- ══════════════════════════════════════════
	-- GAMEPASS IDs  (replace with real IDs)
	-- ══════════════════════════════════════════
	GAMEPASSES = {
		ELIMINATOR     = 0, -- 300 R$ — send one player to line 1
		DOUBLE_TROUBLE = 0, -- 500 R$ — send two players to line 1
		CHAOS_MODE     = 0, -- 800 R$ — scramble all positions
		IMMUNITY_SHIELD= 0, -- 150 R$ — block one incoming kill
		REFLEX_BOOST   = 0, -- 50  R$ — wider tap window
	},

	-- ══════════════════════════════════════════
	-- BADGE IDs  (replace with real IDs)
	-- ══════════════════════════════════════════
	BADGES = {
		ROOKIE_TAPPER  = 0, -- win 1 race
		COMEBACK_KING  = 0, -- win after being sent back
		UNKILLABLE     = 0, -- survive an incoming kill via Immunity Shield
		THE_MENACE     = 0, -- troll-kill 10 players total
		PURE_REFLEXES  = 0, -- win without using any gamepass ability
	},
}
