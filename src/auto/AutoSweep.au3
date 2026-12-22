#CS ===========================================================================
; Licensed under the Apache License, Version 2.0 (the 'License');
; you may not use this file except in compliance with the License.
; You may obtain a copy of the License at
; http://www.apache.org/licenses/LICENSE-2.0
;
; Unless required by applicable law or agreed to in writing, software
; distributed under the License is distributed on an 'AS IS' BASIS,
; WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
; See the License for the specific language governing permissions and
; limitations under the License.
;
; Auto sweep: the engine of the Auto bots (Auto Vanquish, Auto Explore). No recorded path is needed.
;
; - The walkable area of the map is read from the game memory (Utils-Pathing.au3).
; - Walkable cells within the cover range of the player, in walking distance (not through walls),
;   are marked as seen, so side passages are walked into rather than seen across a wall.
; - The bot walks to the nearest unseen walkable cell, along a path searched on the walkable grid.
;   Hunting foes (vanquish): foes on the compass are gone after first.
; - Foes in aggro range are fought by casting skills 1 to 8 (KillFoesInArea), like the vanquish bots.
; - Vanquish: done when the vanquish counter reaches zero (hard mode). When the whole map has been
;   seen and foes are left (patrols), the map is swept again, up to $AUTO_SWEEP_MAX_PASSES times.
;   In normal mode there is no counter: done once the whole map has been seen.
; - Explore: done once the whole map has been seen.
; - Loot is picked up after every fight. Vanquish: chests seen on the way are opened, as long as there are lockpicks.
; - Getting stuck, from the smallest to the biggest step:
;   1. on a waypoint: step aside and go again, a few times;
;   2. on a target: the cells just ahead are blocked and a path around them is searched; after
;      $AUTO_SWEEP_TARGET_FAILURES failures the spot is skipped;
;   3. no progress (nothing new seen, no kill) for $AUTO_SWEEP_NO_PROGRESS_MS: /stuck and moving around,
;      then going back the way it came, then skipping the unseen parts nearby, then the whole pass;
;   4. before finishing, skipped spots and blocked cells are tried again, $AUTO_SWEEP_RETRIES times.
; - Levels: the grid knows which planes (bridges, roofs, stairs) join; paths keep to the middle of corridors.
; - Foes are only fought and hunted when the grid has a way to them: foes on a bridge above or behind a
;   wall are left alone, instead of being attacked until the fight times out or walked at into the wall.
; - Map exits are never walked to, and straight walks are cut into legs of at most $PATHING_MAX_LEG.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include '../../lib/GWA2.au3'
#include '../../lib/GWA2_ID.au3'
#include '../../lib/Utils.au3'
#include '../../lib/Utils-Agents.au3'
#include '../../lib/Utils-Pathing.au3'
#include '../../lib/Utils-Completion.au3'

Opt('MustDeclareVars', True)

; Hard limit of a run
Global Const $AUTO_SWEEP_MAX_DURATION_MS = 3 * 60 * 60 * 1000
; Foes closer than this are fought
Global Const $AUTO_SWEEP_FIGHT_RANGE = $WIDE_PLAYER_AGGRO_RANGE
; Foes closer than this are hunted
Global Const $AUTO_SWEEP_HUNT_RANGE = $RANGE_COMPASS
; Foes are only hunted when the walk to them is at most this long (a foe close by in a straight line can be a long
; way round, back over ground already seen)
Global Const $AUTO_SWEEP_HUNT_WALK = 1.5 * $RANGE_COMPASS
; Unconnected parts of the map smaller than this (cells) are not walked to
Global Const $AUTO_SWEEP_MIN_PIECE = 10
; Unconnected parts of the map further than this in a straight line are not walked to
Global Const $AUTO_SWEEP_MAX_STRAIGHT = 3000
; Walks to unseen parts longer than this are told in the log
Global Const $AUTO_SWEEP_LONG_TRIP = 3000
; Foes this close on the player's level are fought even where the grid sees no way to them
Global Const $AUTO_SWEEP_CLOSE_RANGE = 600
Global Const $AUTO_SWEEP_FIGHT_TIMEOUT_MS = 3 * 60 * 1000
Global Const $AUTO_SWEEP_MAX_PASSES = 3
; Rounds over the skipped spots and blocked cells before finishing a pass
Global Const $AUTO_SWEEP_RETRIES = 2
; Failures on one target before its spot is skipped
Global Const $AUTO_SWEEP_TARGET_FAILURES = 3
; Without progress (nothing new seen, no kill) for this long, the next rescue step is taken
Global Const $AUTO_SWEEP_NO_PROGRESS_MS = 60000
; Positions kept to go back the way the player came, one every $AUTO_SWEEP_CRUMB_SPACING
Global Const $AUTO_SWEEP_CRUMBS = 40
Global Const $AUTO_SWEEP_CRUMB_SPACING = 800
Global Const $AUTO_SWEEP_BACKTRACK_DISTANCE = 1500
Global Const $AUTO_SWEEP_MAX_WIPES = 5
Global Const $AUTO_SWEEP_DEAD_TIMEOUT_MS = 120000
Global Const $AUTO_SWEEP_WAYPOINT_PRECISION = 150
; Not moving for this long while walking: the move is sent again; after a few times, the target is given up
Global Const $AUTO_SWEEP_STUCK_MS = 1500
Global Const $AUTO_SWEEP_STUCK_RETRIES = 4
; Cells blocked on each side across the way the player was going when it ran into a wall
Global Const $AUTO_SWEEP_BLOCK_WIDTH = 2
; Moves sent with the waypoint's plane, or with plane 0 like the game's own minimap moves (the game then finds
; the plane). Plane 0: sending the planes made the player walk into walls in game.
Global Const $AUTO_SWEEP_SEND_PLANE = False
; Chests closer than this are opened when hunting, if the walk to them is at most $AUTO_SWEEP_CHEST_WALK
Global Const $AUTO_SWEEP_CHEST_RANGE = $RANGE_SPIRIT
Global Const $AUTO_SWEEP_CHEST_WALK = 1.5 * $RANGE_SPIRIT
; Cells around a target that could not be reached are skipped, in cells
Global Const $AUTO_SWEEP_SKIP_RADIUS = 3

; Results of a walk
Global Const $AUTO_SWEEP_WALK_ARRIVED = 'arrived'
Global Const $AUTO_SWEEP_WALK_FIGHT = 'fight'
Global Const $AUTO_SWEEP_WALK_FOE = 'foe'
Global Const $AUTO_SWEEP_WALK_CHEST = 'chest'
Global Const $AUTO_SWEEP_WALK_SEEN = 'seen'
Global Const $AUTO_SWEEP_WALK_STUCK = 'stuck'
Global Const $AUTO_SWEEP_WALK_STOP = 'stop'
Global Const $AUTO_SWEEP_WALK_GOAL = 'goal'

; Sweep settings, set by the bot: hunt the foes on the compass, finish on the vanquish counter,
; distance within which walkable cells count as seen, name of the bot in the logs
Global $auto_sweep_hunt_foes = True
Global $auto_sweep_vanquish = True
Global $auto_sweep_cover_range = 2000
Global $auto_sweep_name = 'Auto sweep'
; Set by a bot looking for something: function called while sweeping and walking, which ends them by returning True. Null: none.
Global $auto_sweep_goal = Null
; Same for fights: function called during fights, which ends them by returning True, foes left or not. Null: none.
Global $auto_sweep_fight_goal = Null

; Per cell of the walkable grid: 1 when seen / skipped
Global $auto_sweep_seen[1]
Global $auto_sweep_skipped[1]
Global $auto_sweep_seen_count = 0
; Cartography: instead of the cells around the player, the cells from which nothing is left to uncover on the world map
; count as seen. Square of the world map of each cell, and per square: 1 when standing there would uncover something,
; 1 when the player stood there. The window of squares starts at first column, first row.
Global $auto_sweep_cartography = False
Global $auto_sweep_cell_tile[1]
Global $auto_sweep_tile_useful[1]
Global $auto_sweep_tile_visited[1]
Global $auto_sweep_tile_column = 0, $auto_sweep_tile_row = 0, $auto_sweep_tile_columns = 0, $auto_sweep_tile_rows = 0
Global $auto_sweep_tile_anchor = Null
Global $auto_sweep_tile_timer = 0
Global Const $AUTO_SWEEP_TILE_REFRESH_MS = 700
; Foes that could not be reached or killed: agent ID -> True
Global $auto_sweep_ignored_foes[]
; Failed walks to chests: agent ID -> count, $AUTO_SWEEP_TARGET_FAILURES once done with
Global $auto_sweep_chest_failures[]
Global $auto_sweep_last_mark_x = Null
Global $auto_sweep_last_mark_y = Null
Global $auto_sweep_wipes = 0
; Where the last walk got stuck: player position and the waypoint it was going to
Global $auto_sweep_stuck_x = 0, $auto_sweep_stuck_y = 0, $auto_sweep_stuck_to_x = 0, $auto_sweep_stuck_to_y = 0, $auto_sweep_stuck_plane = 0
; Target that failed last and how many times in a row
Global $auto_sweep_failed_target = -1
Global $auto_sweep_failure_count = 0
; No-progress watchdog
Global $auto_sweep_progress_value = -1
Global $auto_sweep_progress_timer = 0
Global $auto_sweep_rescue_level = 0
; Positions the player went through, newest at $auto_sweep_crumb_next - 1
Global $auto_sweep_crumb_positions[$AUTO_SWEEP_CRUMBS][3]
Global $auto_sweep_crumb_count = 0
Global $auto_sweep_crumb_next = 0


;~ Sweeps the current map: hunting foes and finishing on the vanquish counter (explorable areas only), or exploring it
;~ (towns and outposts too)
Func AutoSweepStart($huntFoes, $vanquish, $coverRange, $name)
	$auto_sweep_hunt_foes = $huntFoes
	$auto_sweep_vanquish = $vanquish
	$auto_sweep_cover_range = $coverRange
	$auto_sweep_name = $name
	Local $mapType = GetMapType()
	If $mapType <> $ID_EXPLORABLE And ($huntFoes Or $vanquish Or $mapType <> $ID_OUTPOST) Then
		Error($name & ': ' & ($huntFoes Or $vanquish ? 'walk into an explorable area' : 'wait for the map to load') & ', then press Start')
		Return $PAUSE
	EndIf
	If Not PathingLoadMap() Then Return $PAUSE
	PathingUnblockAll()
	Info('Picture of the walkable area: ' & PathingDumpMap())
	If Not PathingIsWalkable(AutoSweepPlayerCell()) Then Warn('The player is not on a walkable cell of the grid: the walkable area may be read wrong')
	AutoSweepForgetOpenedChests()
	AutoSweepReset()
	Return AutoSweepRun()
EndFunc


;~ Uncovers the world map from the current map: like exploring it, but only walking to where something is left to uncover
Func AutoSweepCartography($name)
	If Not PathingLoadMap() Then Return $PAUSE
	$auto_sweep_cartography = AutoSweepTilesInit()
	If Not $auto_sweep_cartography Then
		Error($name & ': the world map cannot be read here')
		Return $FAIL
	EndIf
	Local $result = AutoSweepStart(False, False, 1000, $name)
	$auto_sweep_cartography = False
	Return $result
EndFunc


;~ Square of the world map of every cell of the grid, False when the current map is not on the world map
Func AutoSweepTilesInit()
	$auto_sweep_tile_anchor = WorldMapAnchor()
	If Not IsArray($auto_sweep_tile_anchor) Then Return False
	If Not CartographyLoadMask(DllStructGetData(GetAreaInfoByID(GetMapID()), 'continent')) Or Not CartographyRead() Then Return False
	Local $n = PathingCellCount()
	Local $tiles[$n]
	Local $anchorX = $auto_sweep_tile_anchor[0], $anchorY = $auto_sweep_tile_anchor[1]
	$auto_sweep_tile_column = CartographyColumn($anchorX + $pathing_min_x / $WORLD_MAP_UNIT)
	$auto_sweep_tile_row = CartographyRow($anchorY - ($pathing_min_y + $pathing_height * $pathing_cell) / $WORLD_MAP_UNIT)
	$auto_sweep_tile_columns = CartographyColumn($anchorX + ($pathing_min_x + $pathing_width * $pathing_cell) / $WORLD_MAP_UNIT) - $auto_sweep_tile_column + 1
	$auto_sweep_tile_rows = CartographyRow($anchorY - $pathing_min_y / $WORLD_MAP_UNIT) - $auto_sweep_tile_row + 1
	For $cell = 0 To $n - 1
		$tiles[$cell] = -1
		If Not $pathing_walkable[$cell] Then ContinueLoop
		$tiles[$cell] = AutoSweepTileAt(PathingCellX($cell), PathingCellY($cell))
	Next
	Local $count = $auto_sweep_tile_columns * $auto_sweep_tile_rows
	Local $useful[$count], $visited[$count]
	$auto_sweep_cell_tile = $tiles
	$auto_sweep_tile_useful = $useful
	$auto_sweep_tile_visited = $visited
	Return True
EndFunc


;~ Index of the square of the world map a position of the current map is in, -1 when it is out of the window
Func AutoSweepTileAt($x, $y)
	Local $column = CartographyColumn($auto_sweep_tile_anchor[0] + $x / $WORLD_MAP_UNIT) - $auto_sweep_tile_column
	Local $row = CartographyRow($auto_sweep_tile_anchor[1] - $y / $WORLD_MAP_UNIT) - $auto_sweep_tile_row
	If $column < 0 Or $row < 0 Or $column >= $auto_sweep_tile_columns Or $row >= $auto_sweep_tile_rows Then Return -1
	Return $row * $auto_sweep_tile_columns + $column
EndFunc


;~ Squares ([n][2] column, row) that can be uncovered from the walkable area, as of AutoSweepTilesInit. They are up to
;~ one square outside of the rectangle of the map. $exploredToo: False for those not uncovered yet only.
Func AutoSweepTilesToUncover($exploredToo = True)
	Local $columns = $auto_sweep_tile_columns, $rows = $auto_sweep_tile_rows
	Local $standable[$columns * $rows]
	For $cell = 0 To PathingCellCount() - 1
		If $auto_sweep_cell_tile[$cell] >= 0 And $pathing_walkable[$cell] <> 3 Then $standable[$auto_sweep_cell_tile[$cell]] = 1
	Next
	Local $squares[($columns + 2) * ($rows + 2)][2], $count = 0
	For $row = -1 To $rows
		For $column = -1 To $columns
			If Not AutoSweepTileCounts($auto_sweep_tile_column + $column, $auto_sweep_tile_row + $row) Then ContinueLoop
			If Not $exploredToo And CartographyIsExplored($auto_sweep_tile_column + $column, $auto_sweep_tile_row + $row) Then ContinueLoop
			Local $near = False
			For $r = _Max(0, $row - 1) To _Min($rows - 1, $row + 1)
				For $c = _Max(0, $column - 1) To _Min($columns - 1, $column + 1)
					If $standable[$r * $columns + $c] Then $near = True
				Next
			Next
			If Not $near Then ContinueLoop
			$squares[$count][0] = $auto_sweep_tile_column + $column
			$squares[$count][1] = $auto_sweep_tile_row + $row
			$count += 1
		Next
	Next
	ReDim $squares[$count][2]
	Return $squares
EndFunc


;~ True when a square can be uncovered from the current map
Func AutoSweepTileCounts($column, $row)
	Local Static $mapID = -1, $rectangle
	If $mapID <> $pathing_map_id Then
		$rectangle = WorldMapRectangle(GetAreaInfoByID($pathing_map_id))
		$mapID = $pathing_map_id
	EndIf
	If $column < CartographyColumn($rectangle[0]) - 1 Or $column > Ceiling($rectangle[2] / $CARTOGRAPHY_SQUARE) Then Return False
	If $row < CartographyRow($rectangle[1]) - 1 Or $row > Ceiling($rectangle[3] / $CARTOGRAPHY_SQUARE) Then Return False
	Return CartographyCanUncover($column, $row)
EndFunc


;~ Reads what is uncovered, and marks as seen the cells from which nothing is left to uncover
Func AutoSweepTilesRefresh($force = False)
	If Not $force And TimerDiff($auto_sweep_tile_timer) < $AUTO_SWEEP_TILE_REFRESH_MS Then Return
	$auto_sweep_tile_timer = TimerInit()
	If Not CartographyRead() Then Return
	Local $columns = $auto_sweep_tile_columns, $rows = $auto_sweep_tile_rows
	; Squares left to uncover, with one more around the window
	Local $left[$columns + 2][$rows + 2]
	For $row = 0 To $rows + 1
		For $column = 0 To $columns + 1
			Local $x = $auto_sweep_tile_column + $column - 1, $y = $auto_sweep_tile_row + $row - 1
			$left[$column][$row] = Not CartographyIsExplored($x, $y) And AutoSweepTileCounts($x, $y)
		Next
	Next
	Local $changed = $force
	For $row = 0 To $rows - 1
		For $column = 0 To $columns - 1
			Local $tile = $row * $columns + $column
			Local $useful = 0
			If Not $auto_sweep_tile_visited[$tile] Then
				For $r = $row To $row + 2
					For $c = $column To $column + 2
						If $left[$c][$r] Then $useful = 1
					Next
				Next
			EndIf
			If $useful <> $auto_sweep_tile_useful[$tile] Then $changed = True
			$auto_sweep_tile_useful[$tile] = $useful
		Next
	Next
	If Not $changed Then Return
	For $cell = 0 To PathingCellCount() - 1
		If $auto_sweep_seen[$cell] == 1 Or Not $pathing_walkable[$cell] Then ContinueLoop
		If $auto_sweep_cell_tile[$cell] >= 0 Then
			If $auto_sweep_tile_useful[$auto_sweep_cell_tile[$cell]] Then ContinueLoop
		EndIf
		$auto_sweep_seen[$cell] = 1
		If $pathing_walkable[$cell] <> 3 Then $auto_sweep_seen_count += 1
	Next
EndFunc


;~ Arrived at a cell to uncover what is around its square: once the game had time to uncover it, the square is done with,
;~ or only the cell when the player stopped just outside of the square
Func AutoSweepTileArrived($target)
	If Not $auto_sweep_cartography Or $auto_sweep_seen[$target] == 1 Then Return
	Local $tile = $auto_sweep_cell_tile[$target]
	Local $me = GetMyAgent()
	Local $inside = $tile >= 0 And AutoSweepTileAt(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y')) == $tile
	Local $timer = TimerInit()
	While $inside And TimerDiff($timer) < 3000
		Sleep(500)
		AutoSweepTilesRefresh(True)
		If $auto_sweep_seen[$target] == 1 Then Return
	WEnd
	If $inside Then
		$auto_sweep_tile_visited[$tile] = 1
		AutoSweepTilesRefresh(True)
	Else
		$auto_sweep_seen[$target] = 1
		$auto_sweep_seen_count += 1
	EndIf
EndFunc


;~ Pathing Map Dump (dev tool): reads the walkable area of the current map and writes it as text
Func AutoSweepDumpPathingFarm()
	If Not PathingLoadMap(True) Then Return $PAUSE
	Local $filePath = PathingDumpMap()
	If $filePath <> '' Then Notice('Walkable area written to ' & $filePath)
	Local $cell = AutoSweepPlayerCell()
	If PathingIsWalkable($cell) Then
		Notice('The player stands on a walkable cell: the walkable area looks right')
	Else
		Warn('The player does not stand on a walkable cell: the walkable area may be read wrong')
	EndIf
	If GetMapType() <> $ID_LOADING Then
		Local $start = AutoSweepAgentCell(GetMyAgent())
		If $start <> -1 Then
			PathingSearchFrom($start)
			Info('Walkable cells reachable from the player: ' & $pathing_order_count & ' of ' & $pathing_walkable_count)
		EndIf
	EndIf
	Return $PAUSE
EndFunc


Func AutoSweepReset()
	Local $n = PathingCellCount()
	Local $seen[$n], $skipped[$n]
	$auto_sweep_seen = $seen
	$auto_sweep_skipped = $skipped
	$auto_sweep_seen_count = 0
	Local $ignored[]
	$auto_sweep_ignored_foes = $ignored
	Local $chestFailures[]
	$auto_sweep_chest_failures = $chestFailures
	$auto_sweep_last_mark_x = Null
	$auto_sweep_last_mark_y = Null
	$auto_sweep_wipes = 0
	$auto_sweep_failed_target = -1
	$auto_sweep_failure_count = 0
	$auto_sweep_crumb_count = 0
	$auto_sweep_crumb_next = 0
	If $auto_sweep_cartography Then AutoSweepTilesRefresh(True)
	AutoSweepNoteProgress()
EndFunc


;~ Main loop: hunt foes in sight (vanquish), otherwise walk to the nearest unseen part of the map
Func AutoSweepRun()
	Local $mapID = GetMapID(), $mapType = GetMapType()
	Local $pass = 1
	Local $retry = 0
	Local $runTimer = TimerInit()
	Local $progressTimer = TimerInit()
	Local $offGrid = 0
	While $runtime_status == 'RUNNING'
		; The type too: a mission has the same map ID as its outpost
		If GetMapID() <> $mapID Or GetMapType() <> $mapType Then
			Error('Left ' & PathingMapName($mapID) & ', stopping')
			Return $FAIL
		EndIf
		If $auto_sweep_vanquish And AutoSweepIsVanquished() Then
			Notice(PathingMapName($mapID) & ' has been vanquished in ' & ConvertTimeToMinutesString(TimerDiff($runTimer)))
			Return $SUCCESS
		EndIf
		If TimerDiff($runTimer) > $AUTO_SWEEP_MAX_DURATION_MS Then
			Error('Took too long: ' & AutoSweepProgress())
			Return $FAIL
		EndIf
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		If AutoSweepGoalReached() Then Return $SUCCESS
		If TimerDiff($progressTimer) > 60000 Then
			Info(AutoSweepProgress())
			$progressTimer = TimerInit()
		EndIf

		MaintainOptionalBoosts()
		AutoSweepMarkSeen(True)
		If AutoSweepFoesInFightRange() > 0 Then
			If AutoSweepFight() == $FAIL Then Return $FAIL
			ContinueLoop
		EndIf
		AutoSweepWatchdog()

		Local $me = GetMyAgent()
		Local $start = PathingNearestWalkableCell(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'), 6, DllStructGetData($me, 'Plane'))
		If $start == -1 Then
			$offGrid += 1
			If $offGrid > 5 Then
				Error('The player keeps being out of the walkable area: it is probably read wrong, run Pathing Map Dump to check it')
				Return $FAIL
			EndIf
			Warn('The player is out of the walkable area, trying to get back on it')
			TryToGetUnstuck(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'), 6000)
			ContinueLoop
		EndIf
		$offGrid = 0
		PathingSearchFrom($start)

		; Foes in sight first
		If $auto_sweep_hunt_foes Then
			Local $foe = AutoSweepHuntTarget($me)
			If $foe <> Null Then
				AutoSweepHunt($foe)
				ContinueLoop
			EndIf
		EndIf

		; Then the chests nearby
		Local $chest = AutoSweepChestTarget($me)
		If $chest <> Null Then
			AutoSweepOpenChest($chest)
			ContinueLoop
		EndIf

		; Then the nearest unseen part of the map that can be reached
		Local $target = AutoSweepNearestUnseenReachedCell()
		If $target <> -1 Then
			Local $trip = PathingStepsTo($target) * $pathing_cell
			If $trip > $AUTO_SWEEP_LONG_TRIP Then Info('Nothing unseen nearby: walking ' & $trip & ' to (' & Round(PathingCellX($target)) & ', ' & Round(PathingCellY($target)) & ')')
			Local $result = AutoSweepWalkPath(PathingPathTo($target), $target, 0)
			If $result == $AUTO_SWEEP_WALK_STUCK Then AutoSweepTargetFailed($target)
			If $result == $AUTO_SWEEP_WALK_ARRIVED Then AutoSweepTileArrived($target)
			ContinueLoop
		EndIf

		; Then unseen parts that the grid does not connect: straight there when close, the game finds the way.
		; Tiny pieces and far ones are left: a straight walk there mostly runs into walls.
		$target = AutoSweepNearestUnseenCell()
		If $target <> -1 Then
			Local $piece = PathingConnectedCells($target)
			If UBound($piece) < $AUTO_SWEEP_MIN_PIECE Then
				For $i = 0 To UBound($piece) - 1
					$auto_sweep_skipped[$piece[$i]] = 1
				Next
				ContinueLoop
			EndIf
			Local $straight = ComputeDistance(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'), PathingCellX($target), PathingCellY($target))
			If $straight > $AUTO_SWEEP_MAX_STRAIGHT Then
				For $i = 0 To UBound($piece) - 1
					$auto_sweep_skipped[$piece[$i]] = 1
				Next
				Info('No way along the grid to the part of the map at (' & Round(PathingCellX($target)) & ', ' & Round(PathingCellY($target)) _
					& '), ' & Round($straight) & ' away: leaving its ' & UBound($piece) & ' cells')
				ContinueLoop
			EndIf
			Info('Going to an unconnected part of the map at (' & Round(PathingCellX($target)) & ', ' & Round(PathingCellY($target)) & ')')
			$result = AutoSweepWalkPath(AutoSweepDirectPath(PathingCellX($target), PathingCellY($target), PathingCellPlane($target)), $target, 0)
			If $result == $AUTO_SWEEP_WALK_STUCK Or $result == $AUTO_SWEEP_WALK_ARRIVED Then AutoSweepSkipUnconnected($target)
			ContinueLoop
		EndIf

		; Nothing left to walk to: the spots that could not be reached and the blocked cells are tried again
		Local $skipped = AutoSweepSkippedUnseenCount()
		If $retry < $AUTO_SWEEP_RETRIES Then
			Local $unblocked = PathingUnblockAll()
			If $skipped > 0 Or $unblocked > 0 Then
				$retry += 1
				Notice(AutoSweepProgress() & ': trying the spots that could not be reached again (' & $retry & '/' & $AUTO_SWEEP_RETRIES & ')')
				AutoSweepClearSkipped()
				ContinueLoop
			EndIf
		EndIf

		; The whole map has been seen, but for the spots that could not be reached
		If Not $auto_sweep_vanquish Then
			Notice('Exploration done in ' & ConvertTimeToMinutesString(TimerDiff($runTimer)) & ': ' & AutoSweepProgress())
			If $auto_sweep_seen_count < $pathing_walkable_count Then
				Info('The rest of the walkable area could not be reached (other levels, closed gates, edges of the map)')
				Info('Picture of what was not seen: ' & AutoSweepDumpUnseen())
			EndIf
			Return $SUCCESS
		EndIf
		If Not GetIsHardMode() Then
			Notice('The whole map has been seen in ' & ConvertTimeToMinutesString(TimerDiff($runTimer)))
			Return $SUCCESS
		EndIf
		If $pass >= $AUTO_SWEEP_MAX_PASSES Then
			Error('Swept the map ' & $pass & ' times and ' & GetFoesToKill() & ' foe(s) are still left')
			Return $FAIL
		EndIf
		$pass += 1
		$retry = 0
		Notice('Whole map seen, ' & GetFoesToKill() & ' foe(s) left: sweeping again (pass ' & $pass & ')')
		Local $wipes = $auto_sweep_wipes
		PathingUnblockAll()
		AutoSweepReset()
		$auto_sweep_wipes = $wipes
	WEnd
	Return $PAUSE
EndFunc


;~ Vanquish counter of an explorable area in hard mode at zero, after at least one kill (it reads 0 while the map loads)
Func AutoSweepIsVanquished()
	If GetMapType() <> $ID_EXPLORABLE Or Not GetIsHardMode() Then Return False
	Return GetFoesKilled() > 0 And GetFoesToKill() == 0
EndFunc


;~ True once the bot found what it is looking for
Func AutoSweepGoalReached()
	If Not IsFunc($auto_sweep_goal) Then Return False
	Return $auto_sweep_goal()
EndFunc


Func AutoSweepProgress()
	Local $text = 'Seen ' & Round(100 * $auto_sweep_seen_count / _Max(1, $pathing_walkable_count)) & '% of the map'
	If $auto_sweep_vanquish And GetIsHardMode() Then $text &= ', ' & GetFoesKilled() & ' foes killed, ' & GetFoesToKill() & ' left'
	Return $text
EndFunc


Func AutoSweepPlayerCell()
	Local $me = GetMyAgent()
	Return PathingCellAt(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'), DllStructGetData($me, 'Plane'))
EndFunc


;~ Nearest walkable cell to an agent, on its plane when there is one there
Func AutoSweepAgentCell($agent, $maxRadius = 6)
	Return PathingNearestWalkableCell(DllStructGetData($agent, 'X'), DllStructGetData($agent, 'Y'), $maxRadius, DllStructGetData($agent, 'Plane'))
EndFunc


;~ Marks the walkable cells around the player as seen, in walking distance (only after moving a bit, unless forced)
Func AutoSweepMarkSeen($force = False)
	Local $me = GetMyAgent()
	Local $x = DllStructGetData($me, 'X'), $y = DllStructGetData($me, 'Y')
	If $auto_sweep_cartography Then
		AutoSweepDropCrumb($x, $y, DllStructGetData($me, 'Plane'))
		AutoSweepTilesRefresh()
		Return
	EndIf
	If Not $force And $auto_sweep_last_mark_x <> Null Then
		If ComputeDistance($x, $y, $auto_sweep_last_mark_x, $auto_sweep_last_mark_y) < $pathing_cell / 2 Then Return
	EndIf
	$auto_sweep_last_mark_x = $x
	$auto_sweep_last_mark_y = $y
	Local $plane = DllStructGetData($me, 'Plane')
	AutoSweepDropCrumb($x, $y, $plane)

	; Up to 4 squares: next to a map exit, the cells around the player are not walkable
	Local $start = PathingNearestWalkableCell($x, $y, 4, $plane)
	If $start == -1 Then Return
	; Paths along the grid are up to about 1.4 times longer than straight lines
	Local $cells = PathingCellsWithin($start, Ceiling(1.4 * $auto_sweep_cover_range / $pathing_cell), $auto_sweep_cover_range)
	For $i = 0 To UBound($cells) - 1
		Local $cell = $cells[$i]
		If $auto_sweep_seen[$cell] == 1 Then ContinueLoop
		$auto_sweep_seen[$cell] = 1
		$auto_sweep_seen_count += 1
	Next
EndFunc


;~ Remembers the positions the player went through, to go back the way it came
Func AutoSweepDropCrumb($x, $y, $plane)
	; Just out of the map: the position is already one of the next map
	If GetMapID() <> $pathing_map_id Or GetMapType() <> $pathing_map_type Then Return
	If $auto_sweep_crumb_count > 0 Then
		Local $last = Mod($auto_sweep_crumb_next - 1 + $AUTO_SWEEP_CRUMBS, $AUTO_SWEEP_CRUMBS)
		If ComputeDistance($x, $y, $auto_sweep_crumb_positions[$last][0], $auto_sweep_crumb_positions[$last][1]) < $AUTO_SWEEP_CRUMB_SPACING Then Return
	EndIf
	$auto_sweep_crumb_positions[$auto_sweep_crumb_next][0] = $x
	$auto_sweep_crumb_positions[$auto_sweep_crumb_next][1] = $y
	$auto_sweep_crumb_positions[$auto_sweep_crumb_next][2] = $plane
	$auto_sweep_crumb_next = Mod($auto_sweep_crumb_next + 1, $AUTO_SWEEP_CRUMBS)
	If $auto_sweep_crumb_count < $AUTO_SWEEP_CRUMBS Then $auto_sweep_crumb_count += 1
EndFunc


Func AutoSweepIsOpen($cell)
	Return $auto_sweep_seen[$cell] <> 1 And $auto_sweep_skipped[$cell] <> 1
EndFunc


;~ Walkable cells neither seen nor reached, skipped because they could not be reached
Func AutoSweepSkippedUnseenCount()
	Local $count = 0
	For $cell = 0 To PathingCellCount() - 1
		If $pathing_walkable[$cell] == 1 And $auto_sweep_seen[$cell] <> 1 And $auto_sweep_skipped[$cell] == 1 Then $count += 1
	Next
	Return $count
EndFunc


;~ Nearest walkable cell not seen yet, along the walkable grid, -1 when none can be reached
Func AutoSweepNearestUnseenReachedCell()
	For $i = 0 To $pathing_order_count - 1
		Local $cell = $pathing_order[$i]
		If AutoSweepIsOpen($cell) Then Return $cell
	Next
	Return -1
EndFunc


;~ Nearest walkable cell not seen yet, in a straight line, among those the walkable grid does not reach
Func AutoSweepNearestUnseenCell()
	Local $me = GetMyAgent()
	Local $x = DllStructGetData($me, 'X'), $y = DllStructGetData($me, 'Y')
	Local $best = -1, $bestDistance = 0
	For $cell = 0 To PathingCellCount() - 1
		If $pathing_walkable[$cell] <> 1 Or Not AutoSweepIsOpen($cell) Or PathingIsReached($cell) Then ContinueLoop
		Local $distance = ComputeDistance($x, $y, PathingCellX($cell), PathingCellY($cell))
		If $best == -1 Or $distance < $bestDistance Then
			$best = $cell
			$bestDistance = $distance
		EndIf
	Next
	Return $best
EndFunc


;~ The walk to a target got stuck: the cells just ahead are blocked so the next search goes around them;
;~ after a few failures on the same target, its spot is skipped
Func AutoSweepTargetFailed($target)
	If $target == $auto_sweep_failed_target Then
		$auto_sweep_failure_count += 1
	Else
		$auto_sweep_failed_target = $target
		$auto_sweep_failure_count = 1
	EndIf
	AutoSweepBlockAhead()
	If $auto_sweep_failure_count >= $AUTO_SWEEP_TARGET_FAILURES Then
		AutoSweepSkipAround($target)
		$auto_sweep_failed_target = -1
		$auto_sweep_failure_count = 0
	EndIf
EndFunc


;~ Blocks a stretch of the wall the player ran into, which the grid does not know about: the cells 1 to 2 cells
;~ ahead, $AUTO_SWEEP_BLOCK_WIDTH cells to each side across the way it was going, so the next path does not try the
;~ cell right next to it, bump after bump along the wall
Func AutoSweepBlockAhead()
	Local $distance = ComputeDistance($auto_sweep_stuck_x, $auto_sweep_stuck_y, $auto_sweep_stuck_to_x, $auto_sweep_stuck_to_y)
	If $distance < 1 Then Return
	Local $dx = ($auto_sweep_stuck_to_x - $auto_sweep_stuck_x) / $distance, $dy = ($auto_sweep_stuck_to_y - $auto_sweep_stuck_y) / $distance
	Local $own = PathingCellAt($auto_sweep_stuck_x, $auto_sweep_stuck_y, $auto_sweep_stuck_plane)
	For $k = 1 To 2
		Local $ahead = _Min($distance, $k * $pathing_cell)
		For $side = -$AUTO_SWEEP_BLOCK_WIDTH To $AUTO_SWEEP_BLOCK_WIDTH
			Local $cell = PathingCellAt($auto_sweep_stuck_x + $dx * $ahead - $dy * $side * $pathing_cell, _
				$auto_sweep_stuck_y + $dy * $ahead + $dx * $side * $pathing_cell, $auto_sweep_stuck_plane)
			If $cell <> -1 And $cell <> $own Then PathingBlockCell($cell)
		Next
	Next
	Info('Stuck at (' & Round($auto_sweep_stuck_x) & ', ' & Round($auto_sweep_stuck_y) & '), looking for a way around')
EndFunc


Func AutoSweepClearSkipped()
	Local $none[PathingCellCount()]
	$auto_sweep_skipped = $none
	$auto_sweep_failed_target = -1
	$auto_sweep_failure_count = 0
EndFunc


;~ Skips the open cells the last search reached within $maxSteps steps (-1: all open cells of the map)
Func AutoSweepSkipOpen($maxSteps)
	Local $count = 0
	If $maxSteps < 0 Then
		For $cell = 0 To PathingCellCount() - 1
			If $pathing_walkable[$cell] <> 1 Or Not AutoSweepIsOpen($cell) Then ContinueLoop
			$auto_sweep_skipped[$cell] = 1
			$count += 1
		Next
		Return $count
	EndIf
	For $i = 0 To $pathing_order_count - 1
		Local $cell = $pathing_order[$i]
		If $pathing_distance[$cell] > $maxSteps + 1 Then ExitLoop
		If Not AutoSweepIsOpen($cell) Then ContinueLoop
		$auto_sweep_skipped[$cell] = 1
		$count += 1
	Next
	Return $count
EndFunc


;~ A part of the map the grid does not connect could not be walked to: all of it is skipped for this round
Func AutoSweepSkipUnconnected($target)
	Local $cells = PathingConnectedCells($target)
	For $i = 0 To UBound($cells) - 1
		$auto_sweep_skipped[$cells[$i]] = 1
	Next
	Info('Could not walk to the part of the map at (' & Round(PathingCellX($target)) & ', ' & Round(PathingCellY($target)) & '), skipping its ' & UBound($cells) & ' cells')
EndFunc


;~ A target that could not be reached: the cells around it are skipped for this pass
Func AutoSweepSkipAround($target)
	Info('Could not reach (' & Round(PathingCellX($target)) & ', ' & Round(PathingCellY($target)) & '), skipping that spot')
	Local $cells = PathingCellsAround($target, $AUTO_SWEEP_SKIP_RADIUS)
	For $i = 0 To UBound($cells) - 1
		$auto_sweep_skipped[$cells[$i]] = 1
	Next
EndFunc


;~ Progress: cells seen, plus kills in hard mode
Func AutoSweepProgressValue()
	Local $value = $auto_sweep_seen_count
	If $auto_sweep_vanquish And GetIsHardMode() Then $value += 100000 * GetFoesKilled()
	Return $value
EndFunc


;~ Something happened (progress, a fight): the watchdog starts over
Func AutoSweepNoteProgress()
	$auto_sweep_progress_value = AutoSweepProgressValue()
	$auto_sweep_progress_timer = TimerInit()
	$auto_sweep_rescue_level = 0
EndFunc


;~ Without progress for a while, takes the next rescue step: /stuck and moving around, going back the way
;~ it came, skipping the unseen parts nearby, then skipping everything left in this pass
Func AutoSweepWatchdog()
	If AutoSweepProgressValue() <> $auto_sweep_progress_value Then
		AutoSweepNoteProgress()
		Return
	EndIf
	If TimerDiff($auto_sweep_progress_timer) < $AUTO_SWEEP_NO_PROGRESS_MS Then Return
	$auto_sweep_rescue_level += 1
	Local $level = $auto_sweep_rescue_level
	Local $me = GetMyAgent()
	Local $x = DllStructGetData($me, 'X'), $y = DllStructGetData($me, 'Y')
	Local $minutes = Round($level * $AUTO_SWEEP_NO_PROGRESS_MS / 60000, 1)
	Switch $level
		Case 1
			Warn('No progress for ' & $minutes & ' min at (' & Round($x) & ', ' & Round($y) & '): trying to get unstuck')
			CheckAndSendStuckCommand()
			TryToGetUnstuck($x, $y, 8000)
		Case 2
			Warn('No progress for ' & $minutes & ' min: going back the way it came')
			AutoSweepBacktrack()
		Case 3
			Local $start = AutoSweepAgentCell($me)
			If $start <> -1 Then PathingSearchFrom($start)
			Warn('No progress for ' & $minutes & ' min: leaving the unseen parts around here for later (' & AutoSweepSkipOpen(15) & ' cells)')
		Case Else
			Warn('No progress for ' & $minutes & ' min: leaving everything left for the retries (' & AutoSweepSkipOpen(-1) & ' cells)')
	EndSwitch
	; The next step comes after another full wait, and progress made meanwhile resets the steps
	$auto_sweep_progress_value = AutoSweepProgressValue()
	$auto_sweep_progress_timer = TimerInit()
EndFunc


;~ Walks back to a position the player went through, at least $AUTO_SWEEP_BACKTRACK_DISTANCE away
Func AutoSweepBacktrack()
	Local $me = GetMyAgent()
	Local $x = DllStructGetData($me, 'X'), $y = DllStructGetData($me, 'Y')
	For $i = 1 To $auto_sweep_crumb_count
		Local $index = Mod($auto_sweep_crumb_next - $i + $AUTO_SWEEP_CRUMBS, $AUTO_SWEEP_CRUMBS)
		Local $crumbX = $auto_sweep_crumb_positions[$index][0], $crumbY = $auto_sweep_crumb_positions[$index][1], $crumbPlane = $auto_sweep_crumb_positions[$index][2]
		If ComputeDistance($x, $y, $crumbX, $crumbY) < $AUTO_SWEEP_BACKTRACK_DISTANCE Then ContinueLoop
		Info('Going back to (' & Round($crumbX) & ', ' & Round($crumbY) & ')')
		Local $start = AutoSweepAgentCell($me)
		Local $target = PathingNearestWalkableCell($crumbX, $crumbY, 6, $crumbPlane)
		If $start <> -1 And $target <> -1 Then
			PathingSearchFrom($start)
			If PathingIsReached($target) Then
				AutoSweepWalkPath(PathingPathTo($target), -1, 0)
				Return
			EndIf
		EndIf
		AutoSweepWalkPath(AutoSweepDirectPath($crumbX, $crumbY, $crumbPlane), -1, 0)
		Return
	Next
	; Nowhere known to go back to: a random step
	TryToGetUnstuck($x, $y, 8000)
EndFunc


;~ Writes the grid with what was not seen: # walkable not seen, o seen, . not walkable, E next to a map exit, @ player.
;~ Returns the file path.
Func AutoSweepDumpUnseen()
	Local $filePath = @ScriptDir & '\logs\pathing-' & $pathing_map_id & '-unseen.txt'
	Local $me = GetMyAgent()
	Local $playerSquare = PathingCellAt(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'))
	Local $file = FileOpen($filePath, $FO_OVERWRITE + $FO_CREATEPATH + $FO_UTF8_NOBOM)
	If $file == -1 Then Return ''
	For $row = $pathing_height - 1 To 0 Step -1
		Local $line = ''
		For $column = 0 To $pathing_width - 1
			Local $square = $row * $pathing_width + $column
			If $square == $playerSquare Then
				$line &= '@'
				ContinueLoop
			EndIf
			; # when a walkable cell of the square (any level) was not seen
			Local $mark = '.'
			If $pathing_walkable[$square] Then
				Local $cell = $square
				While True
					If $pathing_walkable[$cell] == 3 Then
						If $mark == '.' Then $mark = 'E'
					ElseIf $auto_sweep_seen[$cell] == 1 Then
						If $mark <> '#' Then $mark = 'o'
					Else
						$mark = '#'
					EndIf
					$cell = $pathing_cell_next[$cell]
					If Not $cell Then ExitLoop
				WEnd
			EndIf
			$line &= $mark
		Next
		FileWriteLine($file, $line)
	Next
	FileClose($file)
	Return $filePath
EndFunc


;~ Foes worth hunting: alive, hostile, and not given up
Func AutoSweepFoeFilter($agent)
	If Not EnemyAgentFilter($agent) Then Return False
	Return Not MapExists($auto_sweep_ignored_foes, String(DllStructGetData($agent, 'ID')))
EndFunc


Func AutoSweepNotIgnored($agent)
	Return Not MapExists($auto_sweep_ignored_foes, String(DllStructGetData($agent, 'ID')))
EndFunc


Func AutoSweepIgnoreFoe($agent, $reason)
	Local $id = DllStructGetData($agent, 'ID')
	If $id == 0 Then Return
	Info('Giving up on foe ' & $id & ' (model ' & DllStructGetData($agent, 'ModelID') & '): ' & $reason)
	$auto_sweep_ignored_foes[String($id)] = True
EndFunc


Func AutoSweepFoesInFightRange()
	; No fights in towns and outposts
	If GetMapType() <> $ID_EXPLORABLE Then Return 0
	Return CountFoesInRangeOfAgent(GetMyAgent(), $AUTO_SWEEP_FIGHT_RANGE, AutoSweepFightFilter)
EndFunc


;~ Foes worth fighting: not given up, and standing where the player can walk to
Func AutoSweepFightFilter($agent)
	If Not AutoSweepNotIgnored($agent) Then Return False
	; Right next to the player on its level: fought, whatever the grid says around it
	Local $me = GetMyAgent()
	If DllStructGetData($agent, 'Plane') == DllStructGetData($me, 'Plane') _
		And ComputeDistance(DllStructGetData($agent, 'X'), DllStructGetData($agent, 'Y'), DllStructGetData($me, 'X'), DllStructGetData($me, 'Y')) < $AUTO_SWEEP_CLOSE_RANGE Then Return True
	Return AutoSweepCanReach($agent)
EndFunc


;~ True when the grid has a way from the player to the agent (as of the last search): not on a level the player's
;~ level does not join, not behind walls all around
Func AutoSweepCanReach($agent)
	Local $cell = AutoSweepAgentCell($agent, 3)
	If $cell == -1 Then Return False
	Return PathingIsReached($cell)
EndFunc


;~ Foe on the compass to hunt: the nearest in walking distance among those the grid has a way to, not further than
;~ $AUTO_SWEEP_HUNT_WALK along it, Null when none
Func AutoSweepHuntTarget($me)
	Local $foes = GetFoesInRangeOfAgent($me, $AUTO_SWEEP_HUNT_RANGE, AutoSweepFoeFilter)
	Local $best = Null, $bestDistance = 0, $found = False
	For $foe In $foes
		Local $cell = AutoSweepAgentCell($foe, 3)
		If $cell == -1 Or Not PathingIsReached($cell) Then ContinueLoop
		If PathingStepsTo($cell) * $pathing_cell > $AUTO_SWEEP_HUNT_WALK Then ContinueLoop
		If Not $found Or $pathing_distance[$cell] < $bestDistance Then
			$best = $foe
			$bestDistance = $pathing_distance[$cell]
			$found = True
		EndIf
	Next
	Return $best
EndFunc


;~ Straight line from the player to a position, in legs of at most $PATHING_MAX_LEG: [n][3] x, y, plane.
;~ Empty when it passes by a map exit.
Func AutoSweepDirectPath($x, $y, $plane)
	Local $me = GetMyAgent()
	Local $fromX = DllStructGetData($me, 'X'), $fromY = DllStructGetData($me, 'Y'), $fromPlane = DllStructGetData($me, 'Plane')
	If PathingSegmentNearExit($fromX, $fromY, $x, $y) Then
		Local $none[0][3]
		Info('Not walking straight to (' & Round($x) & ', ' & Round($y) & '): a map exit is on the way')
		Return $none
	EndIf
	Local $legs = _Max(1, Ceiling(ComputeDistance($fromX, $fromY, $x, $y) / $PATHING_MAX_LEG))
	Local $path[$legs][3]
	For $i = 1 To $legs
		$path[$i - 1][0] = $fromX + ($x - $fromX) * $i / $legs
		$path[$i - 1][1] = $fromY + ($y - $fromY) * $i / $legs
		$path[$i - 1][2] = $i == $legs ? $plane : $fromPlane
	Next
	Return $path
EndFunc


;~ Goes to a foe on the compass along the walkable grid (AutoSweepHuntTarget only gives foes the grid has a way to)
Func AutoSweepHunt($foe)
	Local $target = AutoSweepAgentCell($foe, 3)
	If $target == -1 Or Not PathingIsReached($target) Then
		AutoSweepIgnoreFoe($foe, 'no way to it')
		Return
	EndIf
	Info('Hunting foe ' & DllStructGetData($foe, 'ID') & ' at (' & Round(DllStructGetData($foe, 'X')) & ', ' & Round(DllStructGetData($foe, 'Y')) _
		& '), ' & PathingStepsTo($target) * $pathing_cell & ' away walking')
	Local $result = AutoSweepWalkPath(PathingPathTo($target), -1, DllStructGetData($foe, 'ID'))
	; Arriving or getting stuck without meeting it in fight range: out of reach
	If $result == $AUTO_SWEEP_WALK_ARRIVED Or $result == $AUTO_SWEEP_WALK_STUCK Then AutoSweepIgnoreFoe($foe, $result == $AUTO_SWEEP_WALK_STUCK ? 'could not reach it' : 'still out of range at its position')
EndFunc


;~ Chest to open: the nearest in walking distance among those not opened yet that the grid has a way to (as of the last
;~ search), Null when none, when not hunting, or without lockpicks
Func AutoSweepChestTarget($me)
	If Not $auto_sweep_hunt_foes Then Return Null
	Local $best = Null, $bestDistance = 0
	Local $agents = GetAgentArray($ID_AGENT_TYPE_STATIC)
	For $agent In $agents
		If $MAP_CHESTS_IDS[DllStructGetData($agent, 'GadgetID')] == Null Then ContinueLoop
		If GetDistance($me, $agent) > $AUTO_SWEEP_CHEST_RANGE Then ContinueLoop
		Local $id = DllStructGetData($agent, 'ID')
		If $chests_map[$id] == 2 Then ContinueLoop
		If MapExists($auto_sweep_chest_failures, $id) And $auto_sweep_chest_failures[$id] >= $AUTO_SWEEP_TARGET_FAILURES Then ContinueLoop
		Local $cell = AutoSweepAgentCell($agent, 3)
		If $cell == -1 Or Not PathingIsReached($cell) Then ContinueLoop
		If PathingStepsTo($cell) * $pathing_cell > $AUTO_SWEEP_CHEST_WALK Then ContinueLoop
		; The last steps to a chest are in a straight line
		If PathingSegmentNearExit(PathingCellX($cell), PathingCellY($cell), DllStructGetData($agent, 'X'), DllStructGetData($agent, 'Y')) Then ContinueLoop
		If $best == Null Or $pathing_distance[$cell] < $bestDistance Then
			$best = $agent
			$bestDistance = $pathing_distance[$cell]
		EndIf
	Next
	If $best == Null Then Return Null
	If FindInInventory($ID_LOCKPICK)[0] == 0 Then
		WarnOnce('No lockpicks available to open chests')
		Return Null
	EndIf
	Return $best
EndFunc


;~ Goes to a chest along the walkable grid, opens it and picks up what it drops
Func AutoSweepOpenChest($chest)
	Local $id = DllStructGetData($chest, 'ID')
	Local $target = AutoSweepAgentCell($chest, 3)
	Info('Going to a chest at (' & Round(DllStructGetData($chest, 'X')) & ', ' & Round(DllStructGetData($chest, 'Y')) & ')')
	Local $result = AutoSweepWalkPath(PathingPathTo($target), -1, 0)
	If $result == $AUTO_SWEEP_WALK_STUCK Then
		$auto_sweep_chest_failures[$id] = (MapExists($auto_sweep_chest_failures, $id) ? $auto_sweep_chest_failures[$id] : 0) + 1
		AutoSweepBlockAhead()
		If $auto_sweep_chest_failures[$id] >= $AUTO_SWEEP_TARGET_FAILURES Then Info('Could not reach the chest, leaving it')
		Return
	EndIf
	; Interrupted by a fight or a foe to hunt: the chest comes up again afterwards
	If $result <> $AUTO_SWEEP_WALK_ARRIVED Then Return
	FindAndOpenChests($RANGE_EARSHOT, Null, Null, AutoSweepShouldPickItem)
	If IsPlayerDead() Then Return
	; Opened or not, it is not walked to again
	$auto_sweep_chest_failures[$id] = $AUTO_SWEEP_TARGET_FAILURES
	AutoSweepNoteProgress()
EndFunc


;~ Agent IDs are used again on the next map (title bots): chests opened before are only kept for the statistics
Func AutoSweepForgetOpenedChests()
	Local $opened = CountOpenedChests()
	ClearChestsMap()
	For $i = 1 To $opened
		$chests_map['opened before ' & $i] = 2
	Next
EndFunc


;~ Items of the loot configuration, among those that can be walked to and that fit in the bags
Func AutoSweepShouldPickItem($item)
	If $runtime_status <> 'RUNNING' Then Return False
	If Not DefaultShouldPickItem($item) Then Return False
	Local $agent = GetAgentByID(DllStructGetData($item, 'AgentID'))
	Local $me = GetMyAgent()
	Local $x = DllStructGetData($agent, 'X'), $y = DllStructGetData($agent, 'Y')
	If Not AutoSweepCanReach($agent) Then Return False
	If PathingSegmentNearExit(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'), $x, $y) Then Return False
	; Bags full: only what goes on a stack, instead of waiting in front of every item. Bag 5 only holds equipment put there by hand.
	If CountSlots(1, _Min($bags_count, 4)) > 0 Then Return True
	Local $modelID = DllStructGetData($item, 'ModelID')
	If $modelID == $ID_MONEY Then Return True
	WarnOnce('Inventory full: only picking up gold and items that stack')
	Return IsStackable($item) And FindInInventory($modelID)[0] <> 0
EndFunc


;~ Walks waypoints, stopping for fights.
;~ $seenTarget: cell that ends the walk once seen (exploring), -1 for none. $foeID: hunted foe that ends the walk once dead or gone, 0 for none.
Func AutoSweepWalkPath($path, $seenTarget, $foeID)
	Local $count = UBound($path)
	Local $checkTimer = TimerInit()
	Local $mapID = GetMapID(), $mapType = GetMapType()
	For $i = 0 To $count - 1
		Local $x = $path[$i][0], $y = $path[$i][1]
		Local $plane = UBound($path, 2) > 2 ? $path[$i][2] : DllStructGetData(GetMyAgent(), 'Plane')
		Local $me = GetMyAgent()
		Local $timeout = GetDistanceToPoint($me, $x, $y) * 8 + 5000
		Local $legTimer = TimerInit()
		Local $stuckTimer = TimerInit()
		Local $retries = 0
		Local $lastX = DllStructGetData($me, 'X'), $lastY = DllStructGetData($me, 'Y')
		AutoSweepMove($x, $y, $plane)
		While GetDistanceToPoint($me, $x, $y) > $AUTO_SWEEP_WAYPOINT_PRECISION
			If $runtime_status <> 'RUNNING' Then Return $AUTO_SWEEP_WALK_STOP
			; Out of the map: the waypoints are those of the map left
			If GetMapID() <> $mapID Or GetMapType() <> $mapType Then Return $AUTO_SWEEP_WALK_STOP
			If IsPlayerDead() Then Return $AUTO_SWEEP_WALK_FIGHT
			Sleep(100)
			MaintainOptionalBoosts()
			$me = GetMyAgent()
			AutoSweepMarkSeen()

			; Agent scans are slow: a few times per second
			If TimerDiff($checkTimer) > 300 Then
				$checkTimer = TimerInit()
				If AutoSweepFoesInFightRange() > 0 Then
					If AutoSweepFight() == $FAIL Then Return $AUTO_SWEEP_WALK_STOP
					Return $AUTO_SWEEP_WALK_FIGHT
				EndIf
				If AutoSweepGoalReached() Then Return $AUTO_SWEEP_WALK_GOAL
				If $foeID <> 0 Then
					Local $foe = GetAgentByID($foeID)
					If $foe == Null Or Not AutoSweepFoeFilter($foe) Then Return $AUTO_SWEEP_WALK_FOE
				ElseIf $auto_sweep_hunt_foes And AutoSweepHuntTarget($me) <> Null Then
					Return $AUTO_SWEEP_WALK_FOE
				ElseIf $seenTarget <> -1 And AutoSweepChestTarget($me) <> Null Then
					Return $AUTO_SWEEP_WALK_CHEST
				EndIf
			EndIf
			If $seenTarget <> -1 And $auto_sweep_seen[$seenTarget] == 1 Then Return $AUTO_SWEEP_WALK_SEEN

			Local $myX = DllStructGetData($me, 'X'), $myY = DllStructGetData($me, 'Y')
			If TimerDiff($legTimer) > $timeout Then Return AutoSweepStuckAt($myX, $myY, $x, $y, $plane)
			If ComputeDistance($myX, $myY, $lastX, $lastY) > 50 Then
				$lastX = $myX
				$lastY = $myY
				$stuckTimer = TimerInit()
			ElseIf TimerDiff($stuckTimer) > $AUTO_SWEEP_STUCK_MS Then
				$retries += 1
				If $retries > $AUTO_SWEEP_STUCK_RETRIES Then Return AutoSweepStuckAt($myX, $myY, $x, $y, $plane)
				; Towards open ground nearby first, then the waypoint again
				AutoSweepSidestep($me)
				Sleep(700)
				AutoSweepMove($x, $y, $plane)
				$stuckTimer = TimerInit()
			EndIf
		WEnd
	Next
	Return $AUTO_SWEEP_WALK_ARRIVED
EndFunc


;~ Moves to a waypoint
Func AutoSweepMove($x, $y, $plane)
	PathingMove($x, $y, $AUTO_SWEEP_SEND_PLANE ? $plane : 0)
EndFunc


;~ Steps to open ground 300 to 700 away along the grid, away from walls when there is some; a random step otherwise
Func AutoSweepSidestep($me)
	Local $x = DllStructGetData($me, 'X'), $y = DllStructGetData($me, 'Y')
	Local $start = AutoSweepAgentCell($me, 2)
	Local $cells = $start == -1 ? Null : PathingCellsWithin($start, 6, 700)
	Local $open[0], $any[0]
	If IsArray($cells) Then
		ReDim $open[UBound($cells)], $any[UBound($cells)]
		Local $openCount = 0, $anyCount = 0
		For $i = 0 To UBound($cells) - 1
			Local $cell = $cells[$i]
			If ComputeDistance($x, $y, PathingCellX($cell), PathingCellY($cell)) < 300 Then ContinueLoop
			$any[$anyCount] = $cell
			$anyCount += 1
			If $pathing_cell_edge[$cell] Then ContinueLoop
			$open[$openCount] = $cell
			$openCount += 1
		Next
		Local $chosen = -1
		If $openCount > 0 Then
			$chosen = $open[Random(0, $openCount - 1, 1)]
		ElseIf $anyCount > 0 Then
			$chosen = $any[Random(0, $anyCount - 1, 1)]
		EndIf
		If $chosen <> -1 Then
			AutoSweepMove(PathingCellX($chosen), PathingCellY($chosen), PathingCellPlane($chosen))
			Return
		EndIf
	EndIf
	Local $angle = Random(0, 6.283)
	AutoSweepMove($x + 400 * Cos($angle), $y + 400 * Sin($angle), DllStructGetData($me, 'Plane'))
EndFunc


;~ Remembers where the walk got stuck and where it was going
Func AutoSweepStuckAt($x, $y, $toX, $toY, $plane)
	$auto_sweep_stuck_x = $x
	$auto_sweep_stuck_y = $y
	$auto_sweep_stuck_to_x = $toX
	$auto_sweep_stuck_to_y = $toY
	$auto_sweep_stuck_plane = $plane
	Return $AUTO_SWEEP_WALK_STUCK
EndFunc


;~ Kills the foes in aggro range like the vanquish bots, casting skills 1 to 8, then picks up the loot
Func AutoSweepFight()
	If IsPlayerDead() Then Return $SUCCESS
	Local $options = $default_move_aggro_kill_options
	$options['fightRange'] = $AUTO_SWEEP_FIGHT_RANGE
	$options['fightTimeout'] = $AUTO_SWEEP_FIGHT_TIMEOUT_MS
	$options['abortCondition'] = AutoSweepFightOver
	; The abort condition ends the fight before KillFoesInArea gets to the loot: it is picked up here
	$options['ignoreDroppedLoot'] = True
	Local $fightTimer = TimerInit()
	Local $result = KillFoesInArea($options)
	; Foes still around after the fight timed out cannot be killed: they no longer start fights
	If TimerDiff($fightTimer) >= $AUTO_SWEEP_FIGHT_TIMEOUT_MS Then
		Local $foes = GetFoesInRangeOfAgent(GetMyAgent(), $AUTO_SWEEP_FIGHT_RANGE)
		For $foe In $foes
			AutoSweepIgnoreFoe($foe, 'could not kill it')
		Next
	EndIf
	If $result == $FAIL Then
		AutoSweepNoteProgress()
		Return AutoSweepWaitWhileDead()
	EndIf
	If $runtime_status == 'RUNNING' And IsPlayerAlive() Then
		; The drops appear a moment after the last kill
		RandomSleep(500)
		PickUpItems(Null, AutoSweepShouldPickItem, $AUTO_SWEEP_FIGHT_RANGE)
	EndIf
	AutoSweepNoteProgress()
	Return $SUCCESS
EndFunc


Func AutoSweepStopRequested()
	Return $runtime_status <> 'RUNNING'
EndFunc


;~ Ends a fight once stopped, or once no foe the player can walk to is left in range (foes on another level or
;~ behind a wall would keep it going until the timeout)
Func AutoSweepFightOver()
	If $runtime_status <> 'RUNNING' Then Return True
	If IsFunc($auto_sweep_fight_goal) Then
		If $auto_sweep_fight_goal() Then Return True
	EndIf
	Return AutoSweepFoesInFightRange() == 0
EndFunc


;~ A dead player can be resurrected by heroes; after a wipe, the party comes back at a resurrection shrine
Func AutoSweepWaitWhileDead()
	If Not IsPlayerDead() Then Return $SUCCESS
	Local $wiped = False
	Local $deadTimer = TimerInit()
	Warn('Player is dead, waiting to be resurrected')
	While IsPlayerDead() And TimerDiff($deadTimer) < $AUTO_SWEEP_DEAD_TIMEOUT_MS
		If $runtime_status <> 'RUNNING' Then Return $SUCCESS
		If Not $wiped And IsPlayerAndPartyWiped() Then
			$wiped = True
			$auto_sweep_wipes += 1
			Warn('Party wiped (' & $auto_sweep_wipes & ' time(s))')
			If $auto_sweep_wipes > $AUTO_SWEEP_MAX_WIPES Then
				Error('Party wiped too many times, stopping')
				Return $FAIL
			EndIf
		EndIf
		Sleep(500)
	WEnd
	If IsPlayerDead() Then
		Error('Player stayed dead, stopping')
		Return $FAIL
	EndIf
	RandomSleep(1500)
	Return $SUCCESS
EndFunc
