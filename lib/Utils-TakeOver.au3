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
; Take over: the user plays for a while in the middle of a run, then the bot goes on from where it was.
; Every command sent to the game goes through Enqueue: while the user plays, the bot waits there. Timers go on, so recordings
; and logs do too.
#CE ===========================================================================

#include-once

Opt('MustDeclareVars', True)

; True while the user plays
Global $take_over_active = False
; Number of times the user took over: tells a bot that it happened since it last looked
Global $take_over_count = 0
; True while the bot is held
Global $take_over_waiting = False


Func TakeOverStart()
	If $take_over_active Then Return
	$take_over_count += 1
	$take_over_active = True
EndFunc


Func TakeOverStop()
	$take_over_active = False
EndFunc


;~ Holds the bot while the user plays. Returns False when the command must be left out: the map has changed since it was
;~ decided, or it comes from a timer while the bot is held already
Func TakeOverHold()
	If Not $take_over_active Then Return True
	If $take_over_waiting Then Return False
	$take_over_waiting = True
	Local $mapID = GetMapID()
	While $take_over_active
		Sleep(50)
	WEnd
	$take_over_waiting = False
	Return GetMapID() == $mapID And GetMapType() <> $ID_LOADING
EndFunc
