#CS ===========================================================================
; Author: GitHub Copilot
; Copyright 2026
;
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
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include '../../lib/GWA2.au3'
#include '../../lib/GWA2_ID.au3'
#include '../../lib/Utils.au3'

Opt('MustDeclareVars', True)

; ==== Constants ====
Global Const $GRANITE_BUYER_DURATION = 20 * 60 * 1000
Global Const $GRANITE_BUYER_GOLD_WITHDRAW = 80000
Global Const $GRANITE_BUYER_BATCH_SIZE = 10
Global Const $GRANITE_BUYER_BATCHES = 200


;~ Main method: buy 2000 granite slabs and keep them in the inventory
Func GraniteBuyerFarm()
	Info('Granite Buyer starting')
	TravelToOutpost($ID_EYE_OF_THE_NORTH, $district_name)
	RandomSleep(500)

	Info('Withdrawing ' & $GRANITE_BUYER_GOLD_WITHDRAW & ' gold from Xunlai Storage')
	WithdrawGold($GRANITE_BUYER_GOLD_WITHDRAW)
	RandomSleep(300)

	Info('Moving to Crafting Material Trader')
	UseCitySpeedBoost()
	Local $npcCoords = NPCCoordinatesInTown($ID_EYE_OF_THE_NORTH, 'Basic material trader')
	MoveTo($npcCoords[0], $npcCoords[1])
	Local $trader = GetNearestNPCToCoords($npcCoords[0], $npcCoords[1])
	GoToNPC($trader)
	RandomSleep(500)

	Info('Buying ' & ($GRANITE_BUYER_BATCH_SIZE * $GRANITE_BUYER_BATCHES) & ' granite slabs (' & $GRANITE_BUYER_BATCHES & ' batches of ' & $GRANITE_BUYER_BATCH_SIZE & ')')
	For $i = 1 To $GRANITE_BUYER_BATCHES
		TraderRequest($ID_GRANITE_SLAB)
		RandomSleep(200)
		Local $price = GetTraderCostValue()
		If $price <= 0 Then
			Warn('Could not get trader price for granite slab on batch ' & $i)
			Return $FAIL
		EndIf
		TraderBuy()
		If Mod($i, 10) == 0 Then Info('Bought ' & ($i * $GRANITE_BUYER_BATCH_SIZE) & ' granite slabs so far')
		RandomSleep(200)
	Next

	Info('All granite slabs purchased. Depositing gold, keeping the granite slabs in the inventory.')
	DepositGold()
	RandomSleep(300)

	Info('Granite Buyer complete. Granite slabs stay in the inventory.')
	Return $PAUSE
EndFunc
