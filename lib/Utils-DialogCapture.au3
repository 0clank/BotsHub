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
; Dialogs offered by the NPCs.
; The options of a dialog window cannot be read from the game state. A small detour is placed on the function the game
; uses to send messages to its interface: it copies the messages about dialogs into a ring buffer, and asks the game for
; the readable text, as GWToolbox does. Nothing is changed or sent.
; Message numbers and structures: GWCA (UIMgr.h, UIMessages.h)
;
; Memory layout, in the game process
;   Code region: +0 magic, +4 data region, +8 number of patched bytes, +0x10 original bytes, +0x40 detour, +0x200 callback
;   Data region: +0 number of messages written, +0x10 slots
;   Slot:        +0 message, +4 +8 +C its first fields, +10 state of the text, +14 encoded text, +20C readable text
#CE ===========================================================================

#include-once
#include 'GWA2.au3'
#include 'Utils.au3'
#include 'Utils-PacketCapture.au3'

Global Const $DIALOG_CAPTURE_MAGIC = 0x31474C44
Global Const $DIALOG_CAPTURE_SLOT_COUNT = 64
Global Const $DIALOG_CAPTURE_SLOT_SIZE = 0x1000
Global Const $DIALOG_CAPTURE_SLOTS_OFFSET = 0x10
Global Const $DIALOG_CAPTURE_ENCODED_OFFSET = 0x14
Global Const $DIALOG_CAPTURE_ENCODED_CHARS = 250
Global Const $DIALOG_CAPTURE_TEXT_OFFSET = 0x20C
Global Const $DIALOG_CAPTURE_TEXT_CHARS = 1700
Global Const $DIALOG_CAPTURE_DATA_SIZE = $DIALOG_CAPTURE_SLOTS_OFFSET + $DIALOG_CAPTURE_SLOT_COUNT * $DIALOG_CAPTURE_SLOT_SIZE
Global Const $DIALOG_CAPTURE_CODE_SIZE = 0x300
Global Const $DIALOG_CAPTURE_CODE_OFFSET = 0x40
Global Const $DIALOG_CAPTURE_CALLBACK_OFFSET = 0x200

Global Const $UI_MESSAGE_DIALOG_BUTTON = 0x100000A3
Global Const $UI_MESSAGE_DIALOG_BODY = 0x100000A6
Global Const $UI_MESSAGE_SEND_DIALOG = 0x30000016

; Text of a message: not asked to the game, asked, received
Global Const $DIALOG_CAPTURE_TEXT_NONE = 0
Global Const $DIALOG_CAPTURE_TEXT_PENDING = 1
Global Const $DIALOG_CAPTURE_TEXT_READY = 2

Global $dialog_capture_active = False
Global $dialog_capture_process = 0
Global $dialog_capture_target = 0
Global $dialog_capture_code = 0
Global $dialog_capture_data = 0
Global $dialog_capture_original = ''
Global $dialog_capture_error = ''
Global $dialog_capture_exit_registered = False

; Options of the dialog window on screen, and number of messages about it since the last reset
Global $dialog_offers[0][2]
Global $dialog_offers_events = 0
Global $dialog_offers_read_count = 0


#Region Capture
;~ Install the detour (or take back one left by a session that was killed). True when dialogs are being captured
Func DialogCaptureStart()
	If $dialog_capture_active Then Return True
	$dialog_capture_error = ''
	Local $processHandle = GetProcessHandle()
	Local $target = Number(GetLabel('UIMessage'))
	If $target == 0 Then Return DialogCaptureFail('the interface function of the game was not found')

	Local $code = PacketCaptureRead32($processHandle, $target, 16)
	Local $patchLength = 5
	Local $chainedJump = PacketCaptureByte($code, 0) == 0xE9
	Local $jumpDestination = 0
	If $chainedJump Then
		$jumpDestination = PacketCaptureJumpDestination($target, PacketCaptureBinaryDword($code, 1))
		Local $region = $jumpDestination - $DIALOG_CAPTURE_CODE_OFFSET
		If MemoryRead($processHandle, $region) == $DIALOG_CAPTURE_MAGIC Then Return DialogCaptureAttach($processHandle, $target, $region)
	Else
		$patchLength = PacketCapturePrologueLength($code)
		If $patchLength == 0 Then Return DialogCaptureFail('unknown start of the interface function: ' & StringTrimLeft(BinaryMid($code, 1, 12), 2))
	EndIf
	$dialog_capture_original = StringTrimLeft(BinaryMid($code, 1, $patchLength), 2)

	; The regions are kept from one run to the next, see DialogCaptureStop
	If $dialog_capture_process <> $processHandle Or $dialog_capture_code == 0 Then
		$dialog_capture_data = DialogCaptureAllocate($processHandle, $DIALOG_CAPTURE_DATA_SIZE, 0x04)
		$dialog_capture_code = $dialog_capture_data == 0 ? 0 : DialogCaptureAllocate($processHandle, $DIALOG_CAPTURE_CODE_SIZE, 0x40)
		If $dialog_capture_code == 0 Then
			PacketCaptureFree($processHandle, $dialog_capture_data)
			$dialog_capture_data = 0
			Return DialogCaptureFail('no memory for it in the game')
		EndIf
		$dialog_capture_process = $processHandle
	EndIf

	Local $codeStart = $dialog_capture_code + $DIALOG_CAPTURE_CODE_OFFSET
	Local $callback = $dialog_capture_code + $DIALOG_CAPTURE_CALLBACK_OFFSET
	Local $detour = DialogCaptureDetourCode($dialog_capture_data, $callback, Number(GetLabel('ValidateAsyncDecodeStr')))
	; A relative jump only works from where it was written: point it again at the same destination
	$detour &= $chainedJump ? 'E9' & PacketCaptureLittleEndian($jumpDestination - ($codeStart + StringLen($detour) / 2 + 5)) : $dialog_capture_original
	$detour &= 'E9' & PacketCaptureLittleEndian(($target + $patchLength) - ($codeStart + StringLen($detour) / 2 + 5))

	; The jump must be the last thing written
	WriteBinary($processHandle, PacketCaptureLittleEndian($DIALOG_CAPTURE_MAGIC) & PacketCaptureLittleEndian($dialog_capture_data) _
		& PacketCaptureLittleEndian($patchLength) & '00000000' & $dialog_capture_original, $dialog_capture_code)
	WriteBinary($processHandle, DialogCaptureCallbackCode(), $callback)
	WriteBinary($processHandle, $detour, $codeStart)
	Local $patch = 'E9' & PacketCaptureLittleEndian($codeStart - $target - 5)
	For $i = 6 To $patchLength
		$patch &= '90'
	Next
	WriteBinary($processHandle, $patch, $target)

	$dialog_capture_target = $target
	$dialog_capture_active = True
	DialogCaptureRegisterExit()
	Return True
EndFunc


;~ Take the detour away. Its memory stays: the game may still have a text to deliver there, and the next run uses it again
Func DialogCaptureStop()
	If Not $dialog_capture_active Then Return
	$dialog_capture_active = False
	Local $processHandle = GetProcessHandle()
	Local $current = PacketCaptureRead32($processHandle, $dialog_capture_target, 5)
	If PacketCaptureByte($current, 0) <> 0xE9 Or PacketCaptureJumpDestination($dialog_capture_target, PacketCaptureBinaryDword($current, 1)) _
		<> $dialog_capture_code + $DIALOG_CAPTURE_CODE_OFFSET Then
		; Another tool jumps to this detour now: it has to stay as it is, and the next run cannot write over it
		$dialog_capture_code = 0
		$dialog_capture_data = 0
		Return
	EndIf
	WriteBinary($processHandle, $dialog_capture_original, $dialog_capture_target)
	; Let the game leave the detour before anything is written there again
	Sleep(250)
EndFunc


;~ Number of messages written until now: where a new reader starts
Func DialogCaptureCount()
	Return $dialog_capture_active ? MemoryRead(GetProcessHandle(), $dialog_capture_data) : 0
EndFunc


;~ Messages since the last call, as maps: 'kind' (DIALOG for a window, OPTION, SENT by hand), 'id', 'closed', 'agent' and 'slot',
;~ see DialogCaptureText for their text. $readCount belongs to the caller, so that several can read the same messages
Func DialogCaptureRead(ByRef $readCount)
	Local $entries[0]
	If Not $dialog_capture_active Then Return $entries
	Local $processHandle = GetProcessHandle()
	Local $written = MemoryRead($processHandle, $dialog_capture_data)
	Local $pending = $written - $readCount
	If $pending <= 0 Then
		$readCount = $written
		Return $entries
	EndIf
	If $pending > $DIALOG_CAPTURE_SLOT_COUNT Then
		$readCount = $written - $DIALOG_CAPTURE_SLOT_COUNT
		$pending = $DIALOG_CAPTURE_SLOT_COUNT
	EndIf
	ReDim $entries[$pending]
	For $i = 0 To $pending - 1
		Local $slot = $dialog_capture_data + $DIALOG_CAPTURE_SLOTS_OFFSET + Mod($readCount + $i, $DIALOG_CAPTURE_SLOT_COUNT) * $DIALOG_CAPTURE_SLOT_SIZE
		Local $fields = PacketCaptureRead32($processHandle, $slot, 0x10)
		Local $entry[]
		Switch PacketCaptureBinaryDword($fields, 0)
			Case $UI_MESSAGE_SEND_DIALOG
				$entry['kind'] = 'SENT'
				$entry['id'] = PacketCaptureBinaryDword($fields, 4)
				$entry['by'] = 'hand'
			Case $UI_MESSAGE_DIALOG_BUTTON
				$entry['kind'] = 'OPTION'
				$entry['id'] = PacketCaptureBinaryDword($fields, 12)
				$entry['slot'] = $slot
				$entry['text'] = ''
			Case Else
				$entry['kind'] = 'DIALOG'
				$entry['closed'] = PacketCaptureBinaryDword($fields, 12) == 0
				$entry['npc'] = ''
				If Not $entry['closed'] Then $entry['agent'] = PacketCaptureBinaryDword($fields, 8)
				$entry['slot'] = $slot
				$entry['text'] = ''
		EndSwitch
		$entries[$i] = $entry
	Next
	$readCount += $pending
	Return $entries
EndFunc


;~ Put the readable text in an entry when the game has given it. Returns the state of the text
Func DialogCaptureText(ByRef $entry)
	Local $processHandle = GetProcessHandle()
	Local $state = MemoryRead($processHandle, $entry['slot'] + 0x10)
	If $state == $DIALOG_CAPTURE_TEXT_READY Then
		$entry['text'] = MemoryRead($processHandle, $entry['slot'] + $DIALOG_CAPTURE_TEXT_OFFSET, 'wchar[' & $DIALOG_CAPTURE_TEXT_CHARS + 1 & ']')
	ElseIf $entry['kind'] <> 'DIALOG' Or Not $entry['closed'] Then
		$entry['text'] = '(text unknown)'
	EndIf
	Return $state
EndFunc


Func DialogCaptureFail($reason)
	$dialog_capture_error = $reason
	Return False
EndFunc


;~ Use again a detour written by a session that was killed
Func DialogCaptureAttach($processHandle, $target, $code)
	Local $patchLength = MemoryRead($processHandle, $code + 8)
	Local $data = MemoryRead($processHandle, $code + 4)
	If $data == 0 Or $patchLength < 5 Or $patchLength > 16 Then Return DialogCaptureFail('found a damaged detour, restart the game')
	$dialog_capture_code = $code
	$dialog_capture_data = $data
	$dialog_capture_process = $processHandle
	$dialog_capture_original = StringTrimLeft(BinaryMid(PacketCaptureRead32($processHandle, $code + 0x10, 16), 1, $patchLength), 2)
	$dialog_capture_target = $target
	$dialog_capture_active = True
	DialogCaptureRegisterExit()
	Return True
EndFunc


;~ Never leave the detour behind when the hub closes
Func DialogCaptureRegisterExit()
	If $dialog_capture_exit_registered Then Return
	OnAutoItExitRegister('DialogCaptureStop')
	$dialog_capture_exit_registered = True
EndFunc


Func DialogCaptureAllocate($processHandle, $size, $protection)
	Local $allocation = SafeDllCall13($kernel_handle, 'ptr', 'VirtualAllocEx', 'handle', $processHandle, 'ptr', 0, 'ulong_ptr', $size, 'dword', 0x1000, 'dword', $protection)
	Return IsArray($allocation) ? Number($allocation[0]) : 0
EndFunc


;~ Replace labels by relative addresses: '<name>' is a jump of 4 bytes to '{name}'
Func DialogCaptureLink($code)
	Local $labels[]
	Local $parts = StringRegExp($code, '<\w+>|\{\w+\}|[0-9A-F]+', $STR_REGEXPARRAYGLOBALMATCH)
	For $pass = 1 To 2
		Local $linked = ''
		For $part In $parts
			Local $name = StringTrimRight(StringTrimLeft($part, 1), 1)
			Switch StringLeft($part, 1)
				Case '{'
					$labels[$name] = StringLen($linked) / 2
				Case '<'
					$linked &= $pass == 1 ? '00000000' : PacketCaptureLittleEndian($labels[$name] - StringLen($linked) / 2 - 4)
				Case Else
					$linked &= $part
			EndSwitch
		Next
	Next
	Return $linked
EndFunc


;~ The detour: copies a message about dialogs into the next slot, asks for its text, then goes on with the original bytes
Func DialogCaptureDetourCode($data, $callback, $decode)
	; Stack after pushfd and pushad: [esp+24] return address, [esp+28] message, [esp+2C] its structure or value
	Local $code = '9C60FC'														; pushfd; pushad; cld
	$code &= '8B442428' & '8B74242C' & '31D2'									; mov eax,[esp+28]; mov esi,[esp+2C]; xor edx,edx
	; edx: where the structure has its text, 0 when it is not a structure
	$code &= '3D' & PacketCaptureLittleEndian($UI_MESSAGE_SEND_DIALOG) & '0F84<store>'
	$code &= 'B204' & '3D' & PacketCaptureLittleEndian($UI_MESSAGE_DIALOG_BUTTON) & '0F84<check>'
	$code &= 'B208' & '3D' & PacketCaptureLittleEndian($UI_MESSAGE_DIALOG_BODY) & '0F85<done>'
	$code &= '{check}' & '85F6' & '0F84<done>'									; test esi,esi; jz done
	$code &= '{store}' & '8B0D' & PacketCaptureLittleEndian($data)				; mov ecx,[count]
	$code &= '81E1' & PacketCaptureLittleEndian($DIALOG_CAPTURE_SLOT_COUNT - 1)		; and ecx,slots-1
	$code &= '69C9' & PacketCaptureLittleEndian($DIALOG_CAPTURE_SLOT_SIZE)				; imul ecx,ecx,slot size
	$code &= '8DB9' & PacketCaptureLittleEndian($data + $DIALOG_CAPTURE_SLOTS_OFFSET)	; lea edi,[ecx+slots]
	$code &= '8BEF' & '8907'													; mov ebp,edi; mov [edi],eax
	$code &= 'C7471000000000' & 'C7471400000000'								; no text yet
	$code &= '84D2' & '0F85<struct>'											; test dl,dl; jnz struct
	$code &= '897704' & 'E9<count>'												; mov [edi+4],esi; jmp count
	$code &= '{struct}' & '8B1C16'												; mov ebx,[esi+edx]
	$code &= '8B0E894F04' & '8B4E04894F08' & '8B4E08894F0C'						; first 3 fields
	$code &= '85DB' & '0F84<count>'												; no text: window closed
	$code &= '83C7' & Hex($DIALOG_CAPTURE_ENCODED_OFFSET, 2) & 'B9' & PacketCaptureLittleEndian($DIALOG_CAPTURE_ENCODED_CHARS)
	$code &= '{copy}' & '668B03' & '668907' & '6685C0' & '0F84<count>'			; copy up to the final zero
	$code &= '83C302' & '83C702' & '49' & '0F85<copy>'
	; Too long: a cut text must not be given to the game
	$code &= 'C7451400000000'													; mov dword[ebp+14],0
	$code &= '{count}' & 'FF05' & PacketCaptureLittleEndian($data)				; inc dword[count]
	If $decode <> 0 Then
		$code &= '66837D' & Hex($DIALOG_CAPTURE_ENCODED_OFFSET, 2) & '00' & '0F84<done>'	; cmp word[ebp+14],0; jz done
		$code &= 'C7451001000000'												; mov dword[ebp+10],1
		$code &= '55' & '68' & PacketCaptureLittleEndian($callback)				; push ebp; push callback
		$code &= '8D45' & Hex($DIALOG_CAPTURE_ENCODED_OFFSET, 2) & '50'				; lea eax,[ebp+14]; push eax
		$code &= 'B8' & PacketCaptureLittleEndian($decode) & 'FFD0' & '83C40C'	; mov eax,decode; call eax; add esp,C
	EndIf
	$code &= '{done}' & '619D'													; popad; popfd
	Return DialogCaptureLink($code)
EndFunc


;~ Called by the game with a readable text: void __cdecl callback(void* slot, wchar_t* text)
Func DialogCaptureCallbackCode()
	Local $code = '5657FC' & '8B54240C' & '8B742410'							; push esi; push edi; cld; mov edx,[esp+C]; mov esi,[esp+10]
	$code &= '8DBA' & PacketCaptureLittleEndian($DIALOG_CAPTURE_TEXT_OFFSET)			; lea edi,[edx+text]
	$code &= '66C7070000' & '85F6' & '0F84<end>'								; mov word[edi],0; test esi,esi; jz end
	$code &= 'B9' & PacketCaptureLittleEndian($DIALOG_CAPTURE_TEXT_CHARS)				; mov ecx,characters
	$code &= '{copy}' & '66AD' & '66AB' & '6685C0' & '0F84<end>'				; lodsw; stosw; test ax,ax; jz end
	$code &= '49' & '0F85<copy>' & '66C7070000'									; dec ecx; jnz copy; mov word[edi],0
	$code &= '{end}' & 'C7421002000000' & '5F5EC3'								; mov dword[edx+10],2; pop edi; pop esi; ret
	Return DialogCaptureLink($code)
EndFunc
#EndRegion Capture


#Region Offers
;~ Forget the window on screen: call it before talking to an NPC
Func DialogOffersReset()
	Local $none[0][2]
	$dialog_offers = $none
	$dialog_offers_events = 0
	$dialog_offers_read_count = DialogCaptureCount()
EndFunc


;~ Follow what the game shows. $dialog_offers has the options on screen: [ID, text]
Func DialogOffersUpdate()
	For $entry In DialogCaptureRead($dialog_offers_read_count)
		If $entry['kind'] == 'SENT' Then ContinueLoop
		$dialog_offers_events += 1
		If $entry['kind'] == 'OPTION' Then
			DialogOffersText($entry)
			DialogOffersAdd($entry['id'], $entry['text'])
			ContinueLoop
		EndIf
		Local $none[0][2]
		$dialog_offers = $none
		If $entry['closed'] Then ContinueLoop
		DialogOffersText($entry)
		; Options that are links inside the text
		Local $links = StringRegExp($entry['text'], '<a=(\d+)>([^<]*)', $STR_REGEXPARRAYGLOBALMATCH)
		If @error Then ContinueLoop
		For $i = 0 To UBound($links) - 2 Step 2
			DialogOffersAdd(Number($links[$i]), $links[$i + 1])
		Next
	Next
EndFunc


;~ Wait for a window to be complete. True when it has options
Func DialogOffersWait($duration)
	If Not $dialog_capture_active Then Return False
	Local $timer = TimerInit(), $quiet = TimerInit(), $events = 0
	While TimerDiff($timer) < $duration
		DialogOffersUpdate()
		If $dialog_offers_events <> $events Then
			$events = $dialog_offers_events
			$quiet = TimerInit()
		EndIf
		If $events > 0 And TimerDiff($quiet) > 300 Then ExitLoop
		Sleep(50)
	WEnd
	Return UBound($dialog_offers) > 0
EndFunc


;~ True when an option is on screen
Func DialogOffered($dialogID)
	For $i = 0 To UBound($dialog_offers) - 1
		If $dialog_offers[$i][0] == $dialogID Then Return True
	Next
	Return False
EndFunc


Func DialogOffersAdd($dialogID, $text)
	Local $count = UBound($dialog_offers)
	ReDim $dialog_offers[$count + 1][2]
	$dialog_offers[$count][0] = Number($dialogID)
	$dialog_offers[$count][1] = StringRegExpReplace($text, '<[^>]*>', '')
EndFunc


;~ The game gives the texts a moment after the window
Func DialogOffersText(ByRef $entry)
	Local $timer = TimerInit()
	While DialogCaptureText($entry) <> $DIALOG_CAPTURE_TEXT_READY And TimerDiff($timer) < 500
		Sleep(20)
	WEnd
EndFunc
#EndRegion Offers
