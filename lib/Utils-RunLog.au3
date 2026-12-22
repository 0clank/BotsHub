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
; Debug log of a run (Options tab, 'Debug log').
; Writes one file per run in logs/runs with: the console, the maps, every dialog window with ALL the options it offers
; (also those nobody chooses), and the dialogs sent by the bot or by hand.
;
; The dialogs come from Utils-DialogCapture.au3.
#CE ===========================================================================

#include-once
#include 'GWA2.au3'
#include 'Utils.au3'
#include 'Utils-Console.au3'
#include 'Utils-DialogCapture.au3'

Global Const $RUN_LOG_POLL_MS = 200
; Longest wait for the readable text of a dialog
Global Const $RUN_LOG_TEXT_TIMEOUT_MS = 3000

Global $run_log_file = -1
Global $run_log_path = ''
Global $run_log_map = -1
; Entries wait in a queue until their text is known, to be written in order
Global $run_log_queue[]
Global $run_log_first = 0
Global $run_log_next = 0
; The timer of the log can interrupt the bot anywhere: never while the queue is being changed
Global $run_log_busy = False
; Options of the dialog window on screen: ID => text
Global $run_log_options[]
Global $run_log_exit_registered = False

; Messages read by the log
Global $run_log_read_count = 0


#Region Log
;~ Start a log file for a run
Func RunLogStart($name)
	RunLogStop()
	$run_log_path = @ScriptDir & '\logs\runs\' & @YEAR & '-' & @MON & '-' & @MDAY & '_' & @HOUR & '-' & @MIN & '-' & @SEC & '_' _
		& StringRegExpReplace($name, '[\\/:*?"<>|]+', '') & '.log'
	$run_log_file = FileOpen($run_log_path, $FO_OVERWRITE + $FO_CREATEPATH + $FO_UTF8)
	If $run_log_file == -1 Then
		Warn('Debug log: could not write ' & $run_log_path)
		Return False
	EndIf
	Local $queue[], $options[]
	$run_log_queue = $queue
	$run_log_options = $options
	$run_log_first = 0
	$run_log_next = 0
	$run_log_map = -1
	$run_log_busy = False
	If Not $run_log_exit_registered Then
		OnAutoItExitRegister('RunLogStop')
		$run_log_exit_registered = True
	EndIf
	RunLogText('RUN', $name & ', ' & (GetIsHardMode() ? 'hard' : 'normal') & ' mode, profession ' & GetHeroProfession(0))
	$console_listener = RunLogConsole
	$dialog_sent_listener = RunLogDialogSent
	If Not DialogCaptureStart() Then Warn('Debug log: the dialogs offered cannot be logged: ' & $dialog_capture_error)
	$run_log_read_count = DialogCaptureCount()
	Info('Debug log: ' & $run_log_path)
	AdlibRegister('RunLogTick', $RUN_LOG_POLL_MS)
	Return True
EndFunc


;~ Write what is left and close the file
Func RunLogStop()
	If $run_log_file == -1 Then Return
	AdlibUnRegister('RunLogTick')
	$console_listener = Null
	$dialog_sent_listener = Null
	RunLogRead()
	; Give the last texts a moment to arrive
	Local $timer = TimerInit()
	While $run_log_first < $run_log_next And TimerDiff($timer) < 1000
		RunLogWrite()
		Sleep(50)
	WEnd
	RunLogWrite(True)
	DialogCaptureStop()
	FileClose($run_log_file)
	$run_log_file = -1
EndFunc


;~ Called by a timer during the run
Func RunLogTick()
	If $run_log_busy Or $run_log_file == -1 Then Return
	RunLogRead()
	RunLogWrite()
EndFunc


;~ Take the new messages and the changes of map
Func RunLogRead()
	Local $mapID = GetMapID()
	If $mapID <> $run_log_map And GetMapType() <> $ID_LOADING Then
		$run_log_map = $mapID
		RunLogText('MAP', RunLogMapName($mapID))
	EndIf
	For $entry In DialogCaptureRead($run_log_read_count)
		If MapExists($entry, 'agent') Then $entry['npc'] = RunLogNPCText($entry['agent'])
		RunLogAdd($entry)
	Next
EndFunc


;~ Put an entry at the end of the queue
Func RunLogAdd($entry)
	$entry['time'] = @HOUR & ':' & @MIN & ':' & @SEC & '.' & @MSEC
	$entry['timer'] = TimerInit()
	$run_log_queue[$run_log_next] = $entry
	$run_log_next += 1
EndFunc


Func RunLogText($kind, $text)
	Local $entry[]
	$entry['kind'] = $kind
	$entry['text'] = $text
	RunLogAdd($entry)
EndFunc


;~ Everything printed in the console goes to the log
Func RunLogConsole($text, $level)
	Local $wasBusy = $run_log_busy
	$run_log_busy = True
	Local $kinds[] = ['DEBUG', 'INFO', 'NOTICE', 'WARNING', 'ERROR']
	RunLogText($kinds[$level], $text)
	$run_log_busy = $wasBusy
EndFunc


;~ Dialog sent by the bot, called before it is
Func RunLogDialogSent($dialogID)
	Local $wasBusy = $run_log_busy
	$run_log_busy = True
	; The window it answers to comes first
	RunLogRead()
	Local $entry[]
	$entry['kind'] = 'SENT'
	$entry['id'] = Number($dialogID)
	$entry['by'] = 'bot'
	RunLogAdd($entry)
	$run_log_busy = $wasBusy
EndFunc


;~ Write the entries of the queue whose text is known, in order. $all: do not wait for the others
Func RunLogWrite($all = False)
	While $run_log_first < $run_log_next
		Local $entry = $run_log_queue[$run_log_first]
		If MapExists($entry, 'slot') Then
			Local $state = DialogCaptureText($entry)
			If $state == $DIALOG_CAPTURE_TEXT_PENDING And Not $all And TimerDiff($entry['timer']) < $RUN_LOG_TEXT_TIMEOUT_MS Then Return
			; The game may be right between writing the message and asking for its text
			If $state == $DIALOG_CAPTURE_TEXT_NONE And Not $all And TimerDiff($entry['timer']) < 100 Then Return
		EndIf
		FileWrite($run_log_file, RunLogEntryText($entry))
		MapRemove($run_log_queue, $run_log_first)
		$run_log_first += 1
	WEnd
	FileFlush($run_log_file)
EndFunc


;~ Lines written for an entry. Follows which options are on screen
Func RunLogEntryText($entry)
	Local $start = $entry['time'] & '  ' & StringFormat('%-8s', $entry['kind']) & ' '
	Local $indent = @CRLF & StringFormat('%23s', '')
	Local $none[]
	Switch $entry['kind']
		Case 'DIALOG'
			$run_log_options = $none
			If $entry['closed'] Then Return $start & 'window closed' & @CRLF
			Local $lines = $start & RunLogCleanText($entry['text']) & $indent & $entry['npc']
			; Some options are links inside the text
			Local $links = StringRegExp($entry['text'], '<a=(\d+)>([^<]*)', $STR_REGEXPARRAYGLOBALMATCH)
			If Not @error Then
				For $i = 0 To UBound($links) - 2 Step 2
					$run_log_options[RunLogHex($links[$i])] = $links[$i + 1]
					$lines &= $indent & 'option ' & RunLogHex($links[$i]) & '  ' & $links[$i + 1]
				Next
			EndIf
			Return $lines & @CRLF
		Case 'OPTION'
			$run_log_options[RunLogHex($entry['id'])] = RunLogCleanText($entry['text'])
			Return StringFormat('%23s', '') & 'option ' & RunLogHex($entry['id']) & '  ' & RunLogCleanText($entry['text']) & @CRLF
		Case 'SENT'
			Local $id = RunLogHex($entry['id'])
			Local $offered = MapExists($run_log_options, $id)
			Local $text = $start & $id & ' by ' & $entry['by']
			If $offered Then
				$text &= '  ' & $run_log_options[$id]
			ElseIf $dialog_capture_active Then
				$text &= '  *** NOT OFFERED' & (UBound($run_log_options) == 0 ? ', no options on screen' : '')
			EndIf
			Return $text & @CRLF
	EndSwitch
	Return $start & $entry['text'] & @CRLF
EndFunc


;~ Dialog IDs are written as in the campaign steps
Func RunLogHex($id)
	$id = Number($id)
	Return '0x' & ($id > 0xFFFFFF Or $id < 0 ? Hex(Int($id), 8) : ($id > 0xFFF ? Hex(Int($id), 6) : ($id > 0xFF ? Hex(Int($id), 3) : Hex(Int($id), 2))))
EndFunc


;~ Text without the tags of the game (colours, line breaks, links)
Func RunLogCleanText($text)
	$text = StringRegExpReplace($text, '(?i)<br[^>]*>|<p[^>]*>|[\r\n]+', ' ')
	$text = StringRegExpReplace($text, '<[^>]*>', '')
	Return StringStripWS($text, $STR_STRIPLEADING + $STR_STRIPTRAILING + $STR_STRIPSPACES)
EndFunc


Func RunLogMapName($mapID)
	Return $mapID & ' ' & (MapExists($MAP_NAMES_FROM_IDS, $mapID) ? $MAP_NAMES_FROM_IDS[$mapID] : '')
EndFunc


;~ Who opened a dialog window, and where the character is
Func RunLogNPCText($agentID)
	Local $me = GetMyAgent()
	Local $text = 'agent ' & $agentID
	If $agentID <> 0 And GetAgentExists($agentID) Then
		Local $agent = GetAgentByID($agentID)
		$text = 'model ' & DllStructGetData($agent, 'ModelID') & ' at [' & Round(DllStructGetData($agent, 'X')) & ', ' & Round(DllStructGetData($agent, 'Y')) & ']'
	EndIf
	Return $text & ', character at [' & Round(DllStructGetData($me, 'X')) & ', ' & Round(DllStructGetData($me, 'Y')) & '], map ' & RunLogMapName(GetMapID())
EndFunc
#EndRegion Log
