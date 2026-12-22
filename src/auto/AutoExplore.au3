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
; Auto Explore: walks the whole map the player is in, explorable area, town or outpost, with the auto sweep
; (AutoSweep.au3): the nearest unseen part of the map is walked to until every reachable walkable
; cell has been within $AUTO_EXPLORE_COVER_RANGE of the player. Foes are not hunted, only the ones
; that come in aggro range are fought.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include '../../lib/GWA2.au3'
#include '../../lib/Utils.au3'
#include 'AutoSweep.au3'

Opt('MustDeclareVars', True)

Global Const $AUTO_EXPLORE_INFORMATIONS = 'Explores the whole map you are in: explorable area, town or outpost.' & @CRLF _
	& '- Go to the map to explore, then press Start.' & @CRLF _
	& '- The walkable area of the map is read from the game, then walked until every reachable part has been' & @CRLF _
	& '  passed close by, going each time to the nearest part not seen yet.' & @CRLF _
	& '- Foes are not hunted: only those that come in aggro range are fought, by casting skills 1 to 8.' & @CRLF _
	& '- Side passages are walked into: ground across a wall does not count as explored.' & @CRLF _
	& '- When stuck, it goes around, uses /stuck, goes back the way it came, and tries skipped spots again at the end.' & @CRLF _
	& '- Parts of the map on another level or behind a closed gate may stay out of reach.' & @CRLF _
	& '- A text picture of the walkable area is written to logs/pathing-<map ID>.txt.'
Global Const $AUTO_EXPLORE_DURATION = 60 * 60 * 1000
; Walkable cells closer than this to the player, in walking distance, count as explored. Smaller walks
; deeper into side passages and dead ends, and takes longer.
Global Const $AUTO_EXPLORE_COVER_RANGE = 1000

; Map the player was on when the run started (set by RunFarmLoop), before any trip to town for the inventory or the team setup
Global $run_start_map_id = 0


;~ Auto Explore bot: walks the whole current map, explorable area, town or outpost
Func AutoExploreFarm()
	; Clearing the inventory or setting up the team before the run can travel to a town: that town is not the map to explore
	If GetMapID() <> $run_start_map_id Then
		Error('Travelled from ' & PathingMapName($run_start_map_id) & ' to ' & PathingMapName(GetMapID()) & ' before exploring (inventory or team setup): go back to the map to explore, then press Start')
		Return $PAUSE
	EndIf
	Notice('Exploring ' & PathingMapName(GetMapID()))
	Return AutoSweepStart(False, False, $AUTO_EXPLORE_COVER_RANGE, 'Auto Explore')
EndFunc
