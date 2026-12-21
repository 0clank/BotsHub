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
; Outgoing packet capture.
; Every action the player does by hand (moving, casting, talking to an NPC, choosing a dialog, travelling,
; picking up an item...) ends up in the client's PacketSend function. A small detour is placed on that
; function: it copies each outgoing packet into a ring buffer allocated in the game process, and the bot
; reads the ring buffer whenever it wants. The game is never slowed down and nothing is sent or changed.
;
; Memory layout
;   Data region: +0 number of packets written (dword), +0x10 slots
;                slot = [packet size (dword)][packet bytes, up to $PACKET_CAPTURE_MAX_PAYLOAD]
;   Code region: +0 magic, +4 data region, +8 number of patched bytes, +0x10 original bytes,
;                +0x40 detour code (the jump on PacketSend points here)
; The header lets a later session re-attach to a detour left behind by a session that was killed.
#CE ===========================================================================

#include-once
#include <Math.au3>
#include 'GWA2.au3'
#include 'Utils.au3'
#include 'Utils-Console.au3'

Global Const $PACKET_CAPTURE_MAGIC = 0x4B504842
Global Const $PACKET_CAPTURE_SLOT_COUNT = 256
Global Const $PACKET_CAPTURE_SLOT_SIZE = 0x120
Global Const $PACKET_CAPTURE_MAX_PAYLOAD = 0x11C
Global Const $PACKET_CAPTURE_SLOTS_OFFSET = 0x10
Global Const $PACKET_CAPTURE_DATA_SIZE = $PACKET_CAPTURE_SLOTS_OFFSET + $PACKET_CAPTURE_SLOT_COUNT * $PACKET_CAPTURE_SLOT_SIZE
Global Const $PACKET_CAPTURE_CODE_SIZE = 0x100
Global Const $PACKET_CAPTURE_CODE_OFFSET = 0x40

Global $packet_capture_active = False
Global $packet_capture_target = 0
Global $packet_capture_code = 0
Global $packet_capture_data = 0
Global $packet_capture_original = ''
Global $packet_capture_read_count = 0
Global $packet_capture_lost = 0
Global $packet_capture_error = ''
Global $packet_capture_exit_registered = False


;~ Install the detour on PacketSend (or re-attach to one left by a previous session). Returns True when packets are being captured.
Func PacketCaptureStart()
	If $packet_capture_active Then Return True
	$packet_capture_error = ''
	$packet_capture_lost = 0
	Local $processHandle = GetProcessHandle()
	Local $target = Number(GetLabel('PacketSend'))
	If $target == 0 Then Return PacketCaptureFail('PacketSend address not found - is the client initialized?')

	Local $code = PacketCaptureRead32($processHandle, $target, 16)
	Local $patchLength = 0
	Local $chainedJump = Int(BinaryMid($code, 1, 1)) == 0xE9

	If $chainedJump Then
		Local $jumpDestination = PacketCaptureJumpDestination($target, PacketCaptureBinaryDword($code, 1))
		; Our own detour, left behind by a session that ended without removing it
		If MemoryRead($processHandle, $jumpDestination - $PACKET_CAPTURE_CODE_OFFSET) == $PACKET_CAPTURE_MAGIC Then
			Return PacketCaptureAttach($processHandle, $target, $jumpDestination - $PACKET_CAPTURE_CODE_OFFSET)
		EndIf
		; Someone else's detour (GWToolbox for instance): chain behind it
		$patchLength = 5
	Else
		$patchLength = PacketCapturePrologueLength($code)
		If $patchLength == 0 Then Return PacketCaptureFail('unsupported PacketSend prologue: ' & StringTrimLeft(BinaryMid($code, 1, 12), 2))
	EndIf
	$packet_capture_original = StringTrimLeft(BinaryMid($code, 1, $patchLength), 2)

	; Regions in the game process
	Local $allocation = SafeDllCall13($kernel_handle, 'ptr', 'VirtualAllocEx', 'handle', $processHandle, 'ptr', 0, 'ulong_ptr', $PACKET_CAPTURE_DATA_SIZE, 'dword', 0x1000, 'dword', 0x04)
	$packet_capture_data = IsArray($allocation) ? Number($allocation[0]) : 0
	If $packet_capture_data == 0 Then Return PacketCaptureFail('could not allocate the packet buffer')
	$allocation = SafeDllCall13($kernel_handle, 'ptr', 'VirtualAllocEx', 'handle', $processHandle, 'ptr', 0, 'ulong_ptr', $PACKET_CAPTURE_CODE_SIZE, 'dword', 0x1000, 'dword', 0x40)
	$packet_capture_code = IsArray($allocation) ? Number($allocation[0]) : 0
	If $packet_capture_code == 0 Then
		PacketCaptureFree($processHandle, $packet_capture_data)
		$packet_capture_data = 0
		Return PacketCaptureFail('could not allocate the detour code')
	EndIf

	Local $codeStart = $packet_capture_code + $PACKET_CAPTURE_CODE_OFFSET
	Local $detour = PacketCaptureDetourCode($packet_capture_data)
	If $chainedJump Then
		; A relative jump only works from where it was written: point it again at the same destination
		Local $foreignDestination = PacketCaptureJumpDestination($target, PacketCaptureBinaryDword($code, 1))
		$detour &= 'E9' & PacketCaptureLittleEndian($foreignDestination - ($codeStart + StringLen($detour) / 2 + 5))
	Else
		$detour &= $packet_capture_original
	EndIf
	$detour &= 'E9' & PacketCaptureLittleEndian(($target + $patchLength) - ($codeStart + StringLen($detour) / 2 + 5))

	; Header first, then the code, then the jump: the jump must be the last thing written
	Local $header = PacketCaptureLittleEndian($PACKET_CAPTURE_MAGIC) & PacketCaptureLittleEndian($packet_capture_data) _
		& PacketCaptureLittleEndian($patchLength) & '00000000' & $packet_capture_original
	WriteBinary($processHandle, $header, $packet_capture_code)
	WriteBinary($processHandle, $detour, $codeStart)
	Local $patch = 'E9' & PacketCaptureLittleEndian($codeStart - $target - 5)
	For $i = 6 To $patchLength
		$patch &= '90'
	Next
	WriteBinary($processHandle, $patch, $target)

	$packet_capture_target = $target
	$packet_capture_read_count = 0
	$packet_capture_active = True
	PacketCaptureRegisterExit()
	Return True
EndFunc


;~ Remove the detour and free its memory. Leaves everything in place when another tool has hooked PacketSend on top of us.
Func PacketCaptureStop()
	If Not $packet_capture_active Then Return
	$packet_capture_active = False
	Local $processHandle = GetProcessHandle()
	Local $codeStart = $packet_capture_code + $PACKET_CAPTURE_CODE_OFFSET
	Local $current = PacketCaptureRead32($processHandle, $packet_capture_target, 5)
	Local $ours = Int(BinaryMid($current, 1, 1)) == 0xE9 _
		And PacketCaptureJumpDestination($packet_capture_target, PacketCaptureBinaryDword($current, 1)) == $codeStart
	If Not $ours Then
		Warn('Packet capture: PacketSend was hooked again by another tool, the capture detour is left in place')
		Return
	EndIf
	WriteBinary($processHandle, $packet_capture_original, $packet_capture_target)
	; Let a game thread that is inside the detour leave it before freeing the code
	Sleep(250)
	PacketCaptureFree($processHandle, $packet_capture_code)
	PacketCaptureFree($processHandle, $packet_capture_data)
	$packet_capture_code = 0
	$packet_capture_data = 0
EndFunc


;~ Packets sent since the last call: array of maps with 'header', 'size' and 'data' (binary, header included)
Func PacketCaptureRead()
	Local $empty[0]
	If Not $packet_capture_active Then Return $empty
	Local $processHandle = GetProcessHandle()
	Local $written = MemoryRead($processHandle, $packet_capture_data)
	Local $pending = $written - $packet_capture_read_count
	If $pending <= 0 Then
		; Counter went backwards: the client restarted and the region is not ours any more
		If $pending < 0 Then $packet_capture_read_count = $written
		Return $empty
	EndIf
	If $pending > $PACKET_CAPTURE_SLOT_COUNT Then
		$packet_capture_lost += $pending - $PACKET_CAPTURE_SLOT_COUNT
		$packet_capture_read_count = $written - $PACKET_CAPTURE_SLOT_COUNT
		$pending = $PACKET_CAPTURE_SLOT_COUNT
	EndIf

	Local $packets[$pending]
	Local $slot = DllStructCreate('dword size;byte payload[' & $PACKET_CAPTURE_MAX_PAYLOAD & ']')
	For $i = 0 To $pending - 1
		Local $index = Mod($packet_capture_read_count + $i, $PACKET_CAPTURE_SLOT_COUNT)
		Local $address = $packet_capture_data + $PACKET_CAPTURE_SLOTS_OFFSET + $index * $PACKET_CAPTURE_SLOT_SIZE
		SafeDllCall13($kernel_handle, 'int', 'ReadProcessMemory', 'int', $processHandle, 'int', $address, 'ptr', DllStructGetPtr($slot), 'int', DllStructGetSize($slot), 'int', 0)
		Local $size = DllStructGetData($slot, 'size')
		Local $length = _Min($size, $PACKET_CAPTURE_MAX_PAYLOAD)
		Local $packet[]
		$packet['size'] = $size
		$packet['data'] = $length > 0 ? BinaryMid(DllStructGetData($slot, 'payload'), 1, $length) : Binary('')
		$packet['header'] = $length >= 4 ? PacketCaptureBinaryDword($packet['data'], 0) : -1
		$packets[$i] = $packet
	Next
	$packet_capture_read_count += $pending
	Return $packets
EndFunc


#Region Packet decoding
;~ Unsigned 32 bits value at a byte offset of a packet
Func PacketU32($data, $offset)
	If $offset + 4 > BinaryLen($data) Then Return 0
	Return PacketCaptureBinaryDword($data, $offset)
EndFunc


;~ Float at a byte offset of a packet
Func PacketF32($data, $offset)
	If $offset + 4 > BinaryLen($data) Then Return 0
	Local $struct = DllStructCreate('byte[4]')
	DllStructSetData($struct, 1, BinaryMid($data, $offset + 1, 4))
	Local $float = DllStructCreate('float', DllStructGetPtr($struct))
	Return DllStructGetData($float, 1)
EndFunc


;~ Null terminated wide string starting at a byte offset of a packet
Func PacketWString($data, $offset)
	Local $length = Floor((BinaryLen($data) - $offset) / 2)
	If $length <= 0 Then Return ''
	Local $struct = DllStructCreate('byte[' & $length * 2 & ']')
	DllStructSetData($struct, 1, BinaryMid($data, $offset + 1, $length * 2))
	Local $text = DllStructCreate('wchar[' & $length & ']', DllStructGetPtr($struct))
	Return DllStructGetData($text, 1)
EndFunc


;~ Hexadecimal dump of a packet, at most $maxBytes bytes
Func PacketHex($data, $maxBytes = 96)
	Return StringTrimLeft(BinaryMid($data, 1, _Min(BinaryLen($data), $maxBytes)), 2)
EndFunc
#EndRegion Packet decoding


#Region Internals
Func PacketCaptureFail($reason)
	$packet_capture_error = $reason
	Return False
EndFunc


;~ Re-use a detour written by a previous session
Func PacketCaptureAttach($processHandle, $target, $code)
	$packet_capture_code = $code
	$packet_capture_data = MemoryRead($processHandle, $code + 4)
	Local $patchLength = MemoryRead($processHandle, $code + 8)
	If $packet_capture_data == 0 Or $patchLength < 5 Or $patchLength > 16 Then Return PacketCaptureFail('found a damaged capture detour')
	$packet_capture_original = StringTrimLeft(BinaryMid(PacketCaptureRead32($processHandle, $code + 0x10, 16), 1, $patchLength), 2)
	$packet_capture_target = $target
	$packet_capture_read_count = MemoryRead($processHandle, $packet_capture_data)
	$packet_capture_active = True
	PacketCaptureRegisterExit()
	Return True
EndFunc


;~ The detour itself: copies [size, packet] into the next ring buffer slot, then falls through to the original bytes
Func PacketCaptureDetourCode($data)
	; Stack after pushfd + pushad: [esp+24] return address, [esp+28] packet location, [esp+2C] size, [esp+30] packet
	Local $copy = ''
	$copy &= '8B4C242C'											; mov ecx,[esp+2C]			size
	$copy &= '81F9' & PacketCaptureLittleEndian($PACKET_CAPTURE_MAX_PAYLOAD)	; cmp ecx,max
	$copy &= '7605'												; jbe +5
	$copy &= 'B9' & PacketCaptureLittleEndian($PACKET_CAPTURE_MAX_PAYLOAD)	; mov ecx,max
	$copy &= 'A1' & PacketCaptureLittleEndian($data)			; mov eax,[counter]
	$copy &= '25' & PacketCaptureLittleEndian($PACKET_CAPTURE_SLOT_COUNT - 1)	; and eax,slots-1
	$copy &= '69C0' & PacketCaptureLittleEndian($PACKET_CAPTURE_SLOT_SIZE)	; imul eax,eax,slot size
	$copy &= '8DB8' & PacketCaptureLittleEndian($data + $PACKET_CAPTURE_SLOTS_OFFSET)	; lea edi,[eax+slots]
	$copy &= '8B54242C'											; mov edx,[esp+2C]			full size
	$copy &= '8917'												; mov [edi],edx
	$copy &= '83C704'											; add edi,4
	$copy &= 'F3A4'												; rep movsb
	$copy &= 'FF05' & PacketCaptureLittleEndian($data)			; inc dword[counter]

	Local $code = '9C60'										; pushfd; pushad
	$code &= 'FC'												; cld
	$code &= '8B742430'											; mov esi,[esp+30]			packet
	$code &= '85F6'												; test esi,esi
	$code &= '74' & Hex(Int(StringLen($copy) / 2), 2)				; jz done
	$code &= $copy
	$code &= '619D'												; done: popad; popfd
	Return $code
EndFunc


;~ Number of bytes (>= 5) made of whole instructions that can be copied elsewhere, 0 if the prologue is not understood
Func PacketCapturePrologueLength($code)
	Local $length = 0
	While $length < 5
		Local $instruction = PacketCaptureInstructionLength($code, $length)
		If $instruction <= 0 Then Return 0
		$length += $instruction
	WEnd
	Return $length
EndFunc


;~ Length of the instruction at a byte offset, 0 for anything unknown or position dependent (jumps, calls)
Func PacketCaptureInstructionLength($code, $offset)
	Local $opcode = PacketCaptureByte($code, $offset)
	Switch $opcode
		Case 0x50 To 0x5F, 0x90
			Return 1
		Case 0x6A
			Return 2
		Case 0x68, 0xB8 To 0xBF, 0xA1, 0xA3
			Return 5
		Case 0x01, 0x03, 0x09, 0x0B, 0x21, 0x23, 0x29, 0x2B, 0x31, 0x33, 0x39, 0x3B, 0x85, 0x89, 0x8B, 0x8D
			Return 1 + PacketCaptureModRMLength($code, $offset + 1)
		Case 0x83, 0xC1
			Return 2 + PacketCaptureModRMLength($code, $offset + 1)
		Case 0x81, 0xC7
			Return 5 + PacketCaptureModRMLength($code, $offset + 1)
		Case 0xFF
			; Only push r/m32: inc/dec are fine too, call and jmp are not
			Local $reg = BitAND(BitShift(PacketCaptureByte($code, $offset + 1), 3), 7)
			If $reg <> 0 And $reg <> 1 And $reg <> 6 Then Return 0
			Return 1 + PacketCaptureModRMLength($code, $offset + 1)
		Case 0x64
			; fs: prefix
			Local $next = PacketCaptureInstructionLength($code, $offset + 1)
			Return $next == 0 ? 0 : 1 + $next
	EndSwitch
	Return 0
EndFunc


;~ Length of a ModRM byte with its SIB byte and displacement
Func PacketCaptureModRMLength($code, $offset)
	Local $modrm = PacketCaptureByte($code, $offset)
	Local $mod = BitShift($modrm, 6)
	Local $rm = BitAND($modrm, 7)
	Local $length = 1
	If $mod <> 3 And $rm == 4 Then
		$length += 1
		If $mod == 0 And BitAND(PacketCaptureByte($code, $offset + 1), 7) == 5 Then $length += 4
	EndIf
	Switch $mod
		Case 0
			If $rm == 5 Then $length += 4
		Case 1
			$length += 1
		Case 2
			$length += 4
	EndSwitch
	Return $length
EndFunc


;~ Byte at a 0-based offset of a binary
Func PacketCaptureByte($binary, $offset)
	Return Int(BinaryMid($binary, $offset + 1, 1))
EndFunc


;~ Unsigned dword at a 0-based offset of a binary
Func PacketCaptureBinaryDword($binary, $offset)
	Local $struct = DllStructCreate('byte[4]')
	DllStructSetData($struct, 1, BinaryMid($binary, $offset + 1, 4))
	Local $dword = DllStructCreate('dword', DllStructGetPtr($struct))
	Return DllStructGetData($dword, 1)
EndFunc


;~ Destination of a relative jump written at $address
Func PacketCaptureJumpDestination($address, $relative)
	If $relative >= 0x80000000 Then $relative -= 0x100000000
	Return Mod($address + 5 + $relative + 0x100000000, 0x100000000)
EndFunc


;~ 32 bits value as little endian hexadecimal
Func PacketCaptureLittleEndian($value)
	$value = Mod(Mod($value, 0x100000000) + 0x100000000, 0x100000000)
	Return SwapEndian(StringRight(Hex(Int($value), 16), 8))
EndFunc


;~ Raw bytes of the game process
Func PacketCaptureRead32($processHandle, $address, $count)
	Local $struct = DllStructCreate('byte[' & $count & ']')
	SafeDllCall13($kernel_handle, 'int', 'ReadProcessMemory', 'int', $processHandle, 'int', $address, 'ptr', DllStructGetPtr($struct), 'int', $count, 'int', 0)
	Return DllStructGetData($struct, 1)
EndFunc


Func PacketCaptureFree($processHandle, $address)
	If $address == 0 Then Return
	SafeDllCall11($kernel_handle, 'int', 'VirtualFreeEx', 'int', $processHandle, 'ptr', $address, 'int', 0, 'int', 0x8000)
EndFunc


;~ Never leave the detour behind when the hub closes
Func PacketCaptureRegisterExit()
	If $packet_capture_exit_registered Then Return
	OnAutoItExitRegister('PacketCaptureStop')
	$packet_capture_exit_registered = True
EndFunc
#EndRegion Internals
