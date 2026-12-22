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
; Auto Vanquish: vanquishes the explorable area the player is in, on any map, with the auto sweep
; (AutoSweep.au3): foes on the compass are hunted, otherwise the nearest unseen part of the map is
; walked to, until the vanquish counter reaches zero.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include '../../lib/GWA2.au3'
#include '../../lib/Utils.au3'
#include '../../lib/Utils-Pathing.au3'
#include 'AutoSweep.au3'

Opt('MustDeclareVars', True)

Global Const $AUTO_VANQUISH_INFORMATIONS = 'Vanquishes the explorable area you are in, on any map.' & @CRLF _
	& '- Walk into the explorable area with your party (hard mode to vanquish), then press Start.' & @CRLF _
	& '- The walkable area of the map is read from the game, then swept: foes on the compass are hunted,' & @CRLF _
	& '  otherwise the bot walks to the nearest part of the map it has not seen yet.' & @CRLF _
	& '- Foes are killed by casting skills 1 to 8: use a build that can be played from skill 1 to 8 (no combos).' & @CRLF _
	& '- Picks up loot after fights (Loot tab), and opens the chests it comes across when you carry lockpicks.' & @CRLF _
	& '- Done when the vanquish counter reaches zero. If foes are left once the whole map was seen, it sweeps again.' & @CRLF _
	& '- In normal mode there is no counter: it stops once it has seen the whole map.' & @CRLF _
	& '- When stuck, it goes around, uses /stuck, goes back the way it came, and tries skipped spots again at the end.' & @CRLF _
	& '- A text picture of the walkable area is written to logs/pathing-<map ID>.txt.'
Global Const $AUTO_VANQUISH_DURATION = 60 * 60 * 1000
; Walkable cells closer than this to the player are seen: foes there would be on the compass
Global Const $AUTO_VANQUISH_COVER_RANGE = 2000


;~ Auto Vanquish bot: vanquishes the current explorable area
Func AutoVanquishFarm()
	If GetMapType() <> $ID_EXPLORABLE Then
		Error('Walk into the explorable area to vanquish, then press Start')
		Return $PAUSE
	EndIf
	If AutoSweepIsVanquished() Then
		Notice(PathingMapName(GetMapID()) & ' is already vanquished')
		Return $PAUSE
	EndIf
	If GetIsHardMode() Then
		Notice('Vanquishing ' & PathingMapName(GetMapID()) & ': ' & GetFoesToKill() & ' foes left')
		UseConset()
	Else
		Warn('Normal mode: there is no vanquish counter, the bot stops once it has seen the whole map')
	EndIf
	UseSummoningStone()
	Return AutoSweepStart(True, True, $AUTO_VANQUISH_COVER_RANGE, 'Auto Vanquish')
EndFunc
