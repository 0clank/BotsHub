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
Global Const $FEATHER_BUYER_DURATION = 20 * 60 * 1000
Global Const $FEATHER_BUYER_GOLD_WITHDRAW = 160000
Global Const $FEATHER_BUYER_BATCH_SIZE = 10
Global Const $FEATHER_BUYER_BATCHES = 200


;~ Main method: buy 2000 feathers and keep them in the inventory
Func FeatherBuyerFarm()
	Info('Feather Buyer starting')
	TravelToOutpost($ID_EYE_OF_THE_NORTH, $district_name)
	RandomSleep(500)

	Info('Withdrawing ' & $FEATHER_BUYER_GOLD_WITHDRAW & ' gold from Xunlai Storage')
	WithdrawGold($FEATHER_BUYER_GOLD_WITHDRAW)
	RandomSleep(300)

	Info('Moving to Crafting Material Trader')
	UseCitySpeedBoost()
	Local $npcCoords = NPCCoordinatesInTown($ID_EYE_OF_THE_NORTH, 'Basic material trader')
	MoveTo($npcCoords[0], $npcCoords[1])
	Local $trader = GetNearestNPCToCoords($npcCoords[0], $npcCoords[1])
	GoToNPC($trader)
	RandomSleep(500)

	Info('Buying ' & ($FEATHER_BUYER_BATCH_SIZE * $FEATHER_BUYER_BATCHES) & ' feathers (' & $FEATHER_BUYER_BATCHES & ' batches of ' & $FEATHER_BUYER_BATCH_SIZE & ')')
	For $i = 1 To $FEATHER_BUYER_BATCHES
		TraderRequest($ID_FEATHER)
		RandomSleep(200)
		Local $price = GetTraderCostValue()
		If $price <= 0 Then
			Warn('Could not get trader price for feathers on batch ' & $i)
			Return $FAIL
		EndIf
		TraderBuy()
		If Mod($i, 10) == 0 Then Info('Bought ' & ($i * $FEATHER_BUYER_BATCH_SIZE) & ' feathers so far')
		RandomSleep(200)
	Next

	Info('All feathers purchased. Depositing gold, keeping the feathers in the inventory.')
	DepositGold()
	RandomSleep(300)

	Info('Feather Buyer complete. Feathers stay in the inventory.')
	Return $PAUSE
EndFunc
