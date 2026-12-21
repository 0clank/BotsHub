#CS ===========================================================================
; Author: Crux
; Contributor: Gahais
; Copyright 2025 caustic-kronos
;
; Licensed under the Apache License, Version 2.0 (the 'License');
; you may not use this file except in compliance with the License.
; You may obtain a copy of the License at
; http://www.apache.org/licenses/LICENSE-2.0
;
; Unless required by applicable law or agreed to in writing, software
; distributed under the License is distributed on an 'AS IS' BASIS,
;rmon WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
; See the License for the specific language governing permissions and
; limitations under the License.
#CE ===========================================================================

#include-once
#include '../../lib/GWA2_ID_Items.au3'
#include '../../lib/GWA2_ID_Maps.au3'
#include '../../lib/GWA2_ID.au3'
#include '../../lib/GWA2.au3'
#include '../../lib/Utils-Agents.au3'
#include '../../lib/Utils-Console.au3'
#include '../../lib/Utils-Storage.au3'
#include '../../lib/Utils.au3'
#include '../utilities/SupportTeam.au3'
#include '../utilities/SharedLootFilter.au3'


; ==== Constants ====
Global Const $GEMSTONES_PLAYER_SKILLBAR = 'OghiwwiMtLeNVNVO5DyM540WCA'

; Fixed 7-hero team, in the order the heroes are added. Hero index 1..7 = the AddHero order in SetupTeamGemstonesFarm.
Global Const $GEMSTONES_HERO_RAZAH_ID = $ID_RAZAH
Global Const $GEMSTONES_HERO_RAZAH_TEMPLATE = 'OQNEAqwD2yQDwpmupXOIDMEKqA'
Global Const $GEMSTONES_HERO_GWEN_ID = $ID_GWEN
Global Const $GEMSTONES_HERO_GWEN_TEMPLATE = 'OQNEAawD2C9CgAyBlnRCMBQE0TB'
Global Const $GEMSTONES_HERO_XANDRA_ID = $ID_XANDRA
Global Const $GEMSTONES_HERO_XANDRA_TEMPLATE = 'OAOjEqkK4OYTr3jLcCNdmVuLG'
Global Const $GEMSTONES_HERO_MOW_ID = $ID_MASTER_OF_WHISPERS
Global Const $GEMSTONES_HERO_MOW_TEMPLATE = 'OAhkUsG4xGOUeAVwRlQDewWYZgdA'
Global Const $GEMSTONES_HERO_DUNKORO_ID = $ID_DUNKORO
Global Const $GEMSTONES_HERO_DUNKORO_TEMPLATE = 'Owkj0oQrpOMkLSXc6vRub+4aM'
Global Const $GEMSTONES_HERO_OLIAS_ID = $ID_OLIAS
Global Const $GEMSTONES_HERO_OLIAS_TEMPLATE = 'OAhkQoG4hEy0dQCowj00kzwU1z4E'
Global Const $GEMSTONES_HERO_NORGU_ID = $ID_NORGU
Global Const $GEMSTONES_HERO_NORGU_TEMPLATE = 'OQNEAqwD2iUAcQOQ6eQGMEuA'

Global Const $GEMSTONES_FARM_INFORMATIONS = 'Requirements:' & @CRLF _
	& '- Access to mallyx (finished all 4 doa parts)' & @CRLF _
	& '- Recommended to have maxed out Lightbringer title' & @CRLF _
	& '- Strong hero build' &@CRLF _
	& '- Hero order: 1. ST Ritu, 2. SoS Ritu, 3. BiP Necro, 4. MM Lich Necro, Rest - Energy Surge mesmers' &@CRLF _
	& ' ' & @CRLF _
	& 'Equipment:' & @CRLF _
	& '- 5x Artificer Rune' & @CRLF _
	& '- 1x Superior Vigor ' & @CRLF _
	& '- 1x Minor Fast Casting + 1x Major Fast Casting' & @CRLF _
	& '- 2x Vitae ' & @CRLF _
	& '- 40/40 DOM Set' & @CRLF _
	& '- Character Stats: 14 Fast Casting, 13 Domination Magic' & @CRLF _
	& ' ' & @CRLF _
	& 'Ebony Citadel of Mallyx location is unlocked after defeating all 4 Lords of Anguish in Mallyx the Unyielding quest.' & @CRLF _
	& 'Caution: do not defeat Mallyx the Unyielding, because this will finish the quest which would require to do 4 DoA parts all over again to get access to Ebony Citadel of Mallyx' & @CRLF _
	& 'This bot does not defeat Mallyx the Unyielding, only attempts to defeat all 19 waves, which does not finish the quest' & @CRLF _
	& 'This farm bot is based on below article:' & @CRLF _
	& 'https://gwpvx.fandom.com/wiki/Build:Team_-_7_Hero_AFK_Gemstone_Farm' & @CRLF
; Average duration ~ 12m30sec
Global Const $GEMSTONES_FARM_DURATION = (12 * 60 + 30) * 1000
Global Const $MAX_GEMSTONES_FARM_DURATION = 18 * 60 * 1000
; Re-summon cadence for the Legionnaire crystal: slightly longer than the 60s
; Summoning Sickness. Summoned allies are not reliably visible in the agent
; array (skill summons like the Ebon Vanguard Assassin live outside it), so we
; re-trigger on a fixed interval instead of detecting the ally's death.
Global Const $GEMSTONES_SUMMON_RESUMMON_MS = 65000
Global Const $GEMSTONES_RITUAL_START_TIMEOUT_MS = 90000

;=== Configuration / Globals ===
Global Const $GEMSTONES_DEFEND_POSITION_X = -3432
Global Const $GEMSTONES_DEFEND_POSITION_Y = -5564
Global Const $GEMSTONES_FAN_RADIUS = 250

; Skill numbers declared to make the code WAY more readable (UseSkill($SKILL_CONVICTION) is better than UseSkill(1))
Global Const $GEM_SYMBOLIC_CELERITY		= 1
Global Const $GEM_SYMBOLIC_POSTURE		= 2
Global Const $GEM_KEYSTONE_SIGNET		= 3
Global Const $GEM_UNNATURAL_SIGNET		= 4
Global Const $GEM_SIGNET_OF_CLUMSINESS	= 5
Global Const $GEM_SIGNET_OF_DISRUPTION	= 6
Global Const $GEM_WASTRELS_DEMISE		= 7
Global Const $GEM_MISTRUST				= 8

Global Const $GEM_SKILLS_ARRAY			= [$GEM_SYMBOLIC_CELERITY,	$GEM_SYMBOLIC_POSTURE,	$GEM_KEYSTONE_SIGNET,	$GEM_UNNATURAL_SIGNET,	$GEM_SIGNET_OF_CLUMSINESS,	$GEM_SIGNET_OF_DISRUPTION,	$GEM_WASTRELS_DEMISE,	$GEM_MISTRUST]
Global Const $GEM_SKILLS_COSTS_ARRAY	= [15,						10,						0,						0,						0,							0,							5,						10]
Global Const $GEM_SKILLS_COSTS_MAP		= MapFromArrays($GEM_SKILLS_ARRAY, $GEM_SKILLS_COSTS_ARRAY)

Global $gemstones_fight_options

; in ebony citadel of Mallyx location, the agent ID of Zhellix is always assigned to 15, when party has 8 members (can be accessed in GWToolbox)
Global Const $AGENTID_ZHELLIX = 15
Global Const $MODELID_ZHELLIX = 5272

Global $gemstones_farm_setup = False
Global $gemstones_no_builds_mode = False
Global $gemstones_hard_mode = False
; Optional single-consumable override for Hard Mode: '' (all), 'grail', 'armor' or 'essence'.
Global $gemstones_consets_override = ''

;~ Main Gemstones farm entry function
Func GemstonesFarm()
	If Not $gemstones_farm_setup Then SetupGemstonesFarm()

	Local $result = GemstonesFarmLoop()
	If $result == $SUCCESS Then Info('Successfully cleared all 19 waves')
	If $result == $FAIL Then Info('Could not clear all 19 waves')
	If CountSlots(1, $bags_count) < 10 Then
		SharedLootIdentifyAndSellLoot()
	EndIf
	TravelToOutpost($ID_GATE_OF_ANGUISH, $district_name)
	Return $result
EndFunc


;~ Main method to farm Gemstones (no builds variant — preserves custom party and skill bars)
Func GemstonesNoBuildsFarm()
	$gemstones_no_builds_mode = True
	Local $result = GemstonesFarm()
	$gemstones_no_builds_mode = False
	Return $result
EndFunc


;~ Main method to farm Gemstones in Hard Mode (overrides the default Normal Mode).
Func GemstonesHardModeFarm()
	Return GemstonesRunHardMode('')
EndFunc


;~ Hard Mode using only Grail of Might (when the "consets" checkbox is enabled).
Func GemstonesHardModeGrailFarm()
	Return GemstonesRunHardMode('grail')
EndFunc


;~ Hard Mode using only Armor of Salvation (when the "consets" checkbox is enabled).
Func GemstonesHardModeArmorFarm()
	Return GemstonesRunHardMode('armor')
EndFunc


;~ Hard Mode using only Essence of Celerity (when the "consets" checkbox is enabled).
Func GemstonesHardModeEssenceFarm()
	Return GemstonesRunHardMode('essence')
EndFunc


;~ Hard Mode using only Grail of Might, no builds (preserves custom party/bars).
Func GemstonesHardModeGrailNoBuildsFarm()
	Return GemstonesRunHardMode('grail', True)
EndFunc


;~ Hard Mode using only Armor of Salvation, no builds (preserves custom party/bars).
Func GemstonesHardModeArmorNoBuildsFarm()
	Return GemstonesRunHardMode('armor', True)
EndFunc


;~ Hard Mode using only Essence of Celerity, no builds (preserves custom party/bars).
Func GemstonesHardModeEssenceNoBuildsFarm()
	Return GemstonesRunHardMode('essence', True)
EndFunc


;~ Shared Hard Mode runner: sets the mode, (optional) single-consumable override
;~ and (optional) no-builds flag, runs the farm, then restores defaults for the
;~ next run.
Func GemstonesRunHardMode($consetsOverride, $noBuilds = False)
	$gemstones_hard_mode = True
	$gemstones_consets_override = $consetsOverride
	$gemstones_no_builds_mode = $noBuilds
	Local $result = GemstonesFarm()
	$gemstones_hard_mode = False
	$gemstones_consets_override = ''
	$gemstones_no_builds_mode = False
	Return $result
EndFunc


;~ Gemstones farm setup
Func SetupGemstonesFarm()
	Info('Setting up farm')
	; the 4 DoA farm areas have the same map ID as Gate of Anguish outpost (474)
	If GetMapID() <> $ID_GATE_OF_ANGUISH Then
		TravelToOutpost($ID_GATE_OF_ANGUISH, $district_name)
	Else
		ResignAndReturnToOutpost($ID_GATE_OF_ANGUISH, true)
	EndIf
	If Not SupportTeamStabilizeAfterTravel($ID_GATE_OF_ANGUISH, 10000, 250) Then
		Warn('Gemstones setup: outpost stabilization timed out before team setup')
	EndIf
	If $gemstones_hard_mode Then
		SwitchMode($ID_HARD_MODE)
	Else
		SwitchMode($ID_NORMAL_MODE)
	EndIf
	SetDisplayedTitle($ID_LIGHTBRINGER_TITLE)
	If Not $gemstones_no_builds_mode Then
		SetupPlayerGemstonesFarm()
		SetupTeamGemstonesFarm()
	Else
		Info('Gemstones no-builds: skipping player and hero template loading')
		Info('Gemstones no-builds: preserving custom party (' & GetPartySize() & ' members, ' & GetHeroCount() & ' heroes)')
	EndIf
	; Zhellix agent ID will be lower if team size is lower than 8, therefore checking for fail
	If GetPartySize() <> $ID_TEAM_SIZE_LARGE Then
		Error('Party not set up correctly. Team size different than ' & $ID_TEAM_SIZE_LARGE)
		Return $FAIL
	EndIf
	SetupGemstonesFightOptions()
	$gemstones_farm_setup = True
	Info('Preparations complete')
	Return $SUCCESS
EndFunc


;~ Done here to pick latest version of $default_move_aggro_kill_options
Func SetupGemstonesFightOptions()
	; heroes will be flagged before fight to defend the start location
	$gemstones_fight_options						= CloneMap($default_move_aggro_kill_options)
	; 2000u (statt default 1500u) damit Fernkämpfer wie der Tortureweb Dryder
	; auch auf Distanz erkannt, priorisiert und angegriffen werden.
	$gemstones_fight_options['fightRange']			= 2000
	$gemstones_fight_options['fightTimeout']		= $GEMSTONES_FARM_DURATION
	;~ $gemstones_fight_options['priorityTargeting']	= True
	;~ Sehr grosse Prioritaets-Reichweite: die Tortureweb Dryder ist ein Fernkaempfer,
	;~ der weit weg bleibt/kitet (teils >5000u). Nur so wird sie zuverlaessig gefunden
	;~ und der Bot faellt nicht auf den Dream Rider zurueck.
	;~ $gemstones_fight_options['priorityRange']		= 20000
	$gemstones_fight_options['skillsCostMap']		= $GEM_SKILLS_COSTS_MAP
	; there are no chests in Ebony Citadel of Mallyx location
	$gemstones_fight_options['openChests']			= False
	$gemstones_fight_options['movementRoutine']	= GemstonesStayInFormation
	$gemstones_fight_options['killMethod']		= GemstonesKillMethod
EndFunc


Func GemstonesStayInFormation()
	Local Static $lastCheck = 0
	If TimerDiff($lastCheck) < 2000 Then Return
	$lastCheck = TimerInit()
	If GetDistanceToPoint(GetMyAgent(), $GEMSTONES_DEFEND_POSITION_X, $GEMSTONES_DEFEND_POSITION_Y) > $GEMSTONES_FAN_RADIUS Then
		MoveTo($GEMSTONES_DEFEND_POSITION_X, $GEMSTONES_DEFEND_POSITION_Y)
	EndIf
EndFunc


Func GemstonesKillMethod($target, $options = Null)
	If $options == Null Then $options = $gemstones_fight_options
	Local $skillsCostMap = $options['skillsCostMap']
	Local $i = 0
	While $target <> Null And Not GetIsDead($target) And DllStructGetData($target, 'HealthPercent') > 0 And DllStructGetData($target, 'ID') <> 0 And DllStructGetData($target, 'Allegiance') == $ID_ALLEGIANCE_FOE
		$i = Mod($i, 8) + 1
		Attack($target)
		PingSleep(100)
		Local $sufficientEnergy = $skillsCostMap == Null ? True : (GetEnergy() >= $skillsCostMap[$i])
		If $sufficientEnergy And IsRecharged($i) Then
			UseSkillEx($i, $target)
			PingSleep(100)
		EndIf
		$target = GetCurrentTarget()
		If IsPlayerDead() Then ExitLoop
	WEnd
EndFunc


Func SetupPlayerGemstonesFarm()
	If IsTeamAutoSetup() Then Return $SUCCESS

	If DllStructGetData(GetMyAgent(), 'Primary') <> $ID_ELEMENTALIST Then
		Warn('Gemstones player: fixed build is elementalist, skipping player build')
		Return $SUCCESS
	EndIf
	LoadSkillTemplateIfNeeded($GEMSTONES_PLAYER_SKILLBAR)
	Return $SUCCESS
EndFunc


;~ Set up the fixed 7-hero team (order matters: hero index 1..7 = add order).
Func SetupTeamGemstonesFarm()
	If IsTeamAutoSetup() Then Return $SUCCESS

	LeaveParty()
	Local Const $team[] = [$GEMSTONES_HERO_RAZAH_ID, $GEMSTONES_HERO_GWEN_ID, $GEMSTONES_HERO_XANDRA_ID, $GEMSTONES_HERO_MOW_ID, _
			$GEMSTONES_HERO_DUNKORO_ID, $GEMSTONES_HERO_OLIAS_ID, $GEMSTONES_HERO_NORGU_ID]
	For $heroID In $team
		If AddRequiredHero($heroID) == $FAIL Then Return $FAIL
	Next
	RandomSleep(500)
	If GetPartySize() <> $ID_TEAM_SIZE_LARGE Then
		Warn('Party not set up correctly. Team size different than ' & $ID_TEAM_SIZE_LARGE)
		Return $FAIL
	EndIf
	If GemstonesLoadHeroTemplate($GEMSTONES_HERO_RAZAH_ID, 'Razah', $GEMSTONES_HERO_RAZAH_TEMPLATE) == $FAIL Then Return $FAIL
	If GemstonesLoadHeroTemplate($GEMSTONES_HERO_GWEN_ID, 'Gwen', $GEMSTONES_HERO_GWEN_TEMPLATE) == $FAIL Then Return $FAIL
	If GemstonesLoadHeroTemplate($GEMSTONES_HERO_XANDRA_ID, 'Xandra', $GEMSTONES_HERO_XANDRA_TEMPLATE) == $FAIL Then Return $FAIL
	If GemstonesLoadHeroTemplate($GEMSTONES_HERO_MOW_ID, 'MoW', $GEMSTONES_HERO_MOW_TEMPLATE) == $FAIL Then Return $FAIL
	If GemstonesLoadHeroTemplate($GEMSTONES_HERO_DUNKORO_ID, 'Dunkoro', $GEMSTONES_HERO_DUNKORO_TEMPLATE) == $FAIL Then Return $FAIL
	If GemstonesLoadHeroTemplate($GEMSTONES_HERO_OLIAS_ID, 'Olias', $GEMSTONES_HERO_OLIAS_TEMPLATE) == $FAIL Then Return $FAIL
	If GemstonesLoadHeroTemplate($GEMSTONES_HERO_NORGU_ID, 'Norgu', $GEMSTONES_HERO_NORGU_TEMPLATE) == $FAIL Then Return $FAIL
	RandomSleep(250)
	Return $SUCCESS
EndFunc


;~ Load a hero template, skipping if the hero already has it (saves setup time).
Func GemstonesLoadHeroTemplate($heroID, $heroName, $templateCode)
	Local $heroIndex = GetHeroNumberByHeroID($heroID)
	If $heroIndex == Null Then
		Warn('Gemstones team: hero index not found for ' & $heroName)
		Return $FAIL
	EndIf
	If HeroHasTemplate($heroIndex, $templateCode) Then
		Info('Gemstones ' & $heroName & ': template already loaded, skipping')
		Return $SUCCESS
	EndIf
	LoadSkillTemplate($templateCode, $heroIndex)
	RandomSleep(220)
	Return $SUCCESS
EndFunc


;~ Gemstones farm loop
Func GemstonesFarmLoop()
	If TalkToZhellix() == $FAIL Then Return $FAIL
	WalkToSpotGemstonesFarm()
	; Spawn the Legionnaire ally before the waves start (gated by the
	; "Use Legionnaire summon" GUI option inside UseSummoningStone).
	UseSummoningStone()
	Sleep(2000)
	If GemstonesDefendPosition() == $FAIL Then Return $FAIL
	Return $SUCCESS
EndFunc


;~ Talking to Zhellix
Func TalkToZhellix()
	If GetMapID() <> $ID_GATE_OF_ANGUISH Then Return $FAIL
	Local $zhellix = GetNearestNpcToCoords(6081, -13314)
	ChangeTarget($zhellix)
	GoToNPC($zhellix)
	Dialog(0x84)
	WaitMapLoading($ID_THE_EBONY_CITADEL_OF_MALLYX)
	Return GetMapID() == $ID_THE_EBONY_CITADEL_OF_MALLYX? $SUCCESS : $FAIL
EndFunc


;~ Getting into positions
Func WalkToSpotGemstonesFarm()
	Info('Moving to defend position')
	; go close to Zhellix to let him start erforming the ritual, Null for no interaction
	GoToAgent(GemstonesZhellixAgent(), Null)
	MoveTo($GEMSTONES_DEFEND_POSITION_X, $GEMSTONES_DEFEND_POSITION_Y)
	FanFlagHeroes()
EndFunc


Func GemstonesZhellixAgent()
	Local $me = GetMyAgent()
	Local $nearest = Null
	Local $nearestDistance = 0
	For $agent In GetAgentArray()
		If DllStructGetData($agent, 'ModelID') <> $MODELID_ZHELLIX Then ContinueLoop
		Local $distance = GetDistance($me, $agent)
		If $nearest <> Null And $distance >= $nearestDistance Then ContinueLoop
		$nearest = $agent
		$nearestDistance = $distance
	Next
	If $nearest <> Null Then Return $nearest
	Return GetAgentByID($AGENTID_ZHELLIX)
EndFunc


;~ Defending function
Func GemstonesDefendPosition()
	Info('Defending...')
	; The 19 waves are not defined in code — they are handled implicitly by
	; IsZhellixPerformingRitual(). Track a heuristic wave number for logging.
	; Detection counts foes around the FIXED defend point (not the player, who
	; moves while looting/chasing) so the signal is stable. Because ranged
	; stragglers (Tortureweb Dryders etc.) often linger, a wave is only
	; considered "over" once foes drop to a straggler-only count (<= 2) and
	; stay there for a few seconds; a new wave starts when foes rise back above
	; that threshold.
	Local $waveNumber = 0
	Local $waveActive = False
	Local $lullSince = 0
	Local $ritualStarted = False
	Local $startTimer = TimerInit()

	While True
		If IsDoARunFailed() Then Return $FAIL
		Local $foesNow = CountFoesInRangeOfCoords($GEMSTONES_DEFEND_POSITION_X, $GEMSTONES_DEFEND_POSITION_Y, $gemstones_fight_options['fightRange'])
		If $foesNow > 0 Then $ritualStarted = True
		If $ritualStarted Then
			If Not IsZhellixPerformingRitual() Then ExitLoop
		ElseIf TimerDiff($startTimer) > $GEMSTONES_RITUAL_START_TIMEOUT_MS Then
			ExitLoop
		EndIf
		If CheckStuck('Gemstones fight', $MAX_GEMSTONES_FARM_DURATION) == $FAIL Then Return $FAIL
		; Hard Mode: maintain consets throughout the waves (gated by the GUI
		; "use consets" checkbox). If a single-consumable override is set,
		; only that consumable is used.
		If $gemstones_hard_mode Then GemstonesMaintainConsets()
		GemstonesMaintainSummon()
		Sleep(1000)

		If $foesNow >= 3 And Not $waveActive Then
			$waveNumber += 1
			Info('Wave ' & $waveNumber & '/19 started (' & $foesNow & ' foes in range)')
			$waveActive = True
			$lullSince = 0
		ElseIf $foesNow <= 2 Then
			; Only stragglers left. Require a sustained lull so a brief dip
			; while a wave is still dying doesn't miscount as the wave ending.
			If $lullSince == 0 Then $lullSince = TimerInit()
			If $waveActive And TimerDiff($lullSince) >= 6000 Then
				Info('Wave ' & $waveNumber & ' cleared (' & $foesNow & ' stragglers left)')
				$waveActive = False
			EndIf
		Else
			$lullSince = 0
		EndIf

		KillFoesInArea($gemstones_fight_options)
		If IsPlayerAlive() Then PickUpItems(Null, DefaultShouldPickItem, $RANGE_SPIRIT)
		MoveTo($GEMSTONES_DEFEND_POSITION_X, $GEMSTONES_DEFEND_POSITION_Y)
	WEnd
	Info('Defend loop ended after wave ' & $waveNumber & ' (' & GemstonesZhellixState() & ', ' & CountFoesInRangeOfAgent(GetMyAgent(), $gemstones_fight_options['fightRange']) & ' foes)')
	If Not $ritualStarted Then Return $FAIL
	; if ritual completed then successful run
	Return IsDoARunFailed()? $FAIL : $SUCCESS
EndFunc


Func GemstonesZhellixState()
	Local $zhellix = GemstonesZhellixAgent()
	If $zhellix == Null Then Return 'Zhellix not in agent array'
	Return 'Zhellix ' & Round(GetDistance(GetMyAgent(), $zhellix)) & ' away'
EndFunc


;~ Keep the Legionnaire alive across all 19 waves. Summoned allies are not
;~ reliably visible in the agent array (skill summons like the Ebon Vanguard
;~ Assassin live outside it), so instead of detecting the ally's death we
;~ re-trigger the crystal on a fixed interval once Summoning Sickness (60s) has
;~ expired. For an infinite summon this is a harmless no-op while the ally is
;~ still alive, and brings it straight back once it has died.
Func GemstonesMaintainSummon()
	Local Static $lastSummon = 0
	If GetEffectTimeRemaining(GetEffect($ID_SUMMONING_SICKNESS)) > 0 Then Return
	If $lastSummon <> 0 And TimerDiff($lastSummon) < $GEMSTONES_SUMMON_RESUMMON_MS Then Return
	If UseSummoningStone() Then $lastSummon = TimerInit()
EndFunc


;~ Maintain consets during Hard Mode. When $gemstones_consets_override is set to
;~ 'grail', 'armor' or 'essence', only that single consumable is used (still
;~ gated by the GUI "use consets" checkbox). Otherwise all three are used.
Func GemstonesMaintainConsets()
	MaintainOptionalBoosts(True)
	If Not $run_options_cache['run.use_consets'] Then Return
	Switch $gemstones_consets_override
		Case 'grail'
			If GetEffectTimeRemaining(GetEffect($ID_GRAIL_OF_MIGHT_EFFECT)) <= 0 Then UseConsumable($ID_GRAIL_OF_MIGHT, True)
		Case 'armor'
			If GetEffectTimeRemaining(GetEffect($ID_ARMOR_OF_SALVATION_EFFECT)) <= 0 Then UseConsumable($ID_ARMOR_OF_SALVATION, True)
		Case 'essence'
			If GetEffectTimeRemaining(GetEffect($ID_ESSENCE_OF_CELERITY_EFFECT)) <= 0 Then UseConsumable($ID_ESSENCE_OF_CELERITY, True)
		Case Else
			UseConset()
	EndSwitch
EndFunc


;~ Check if run failed
Func IsDoARunFailed()
	Local $zhellix = GemstonesZhellixAgent()
	If GetIsDead($zhellix) Then
		Warn('Zhellix dead')
		Return True
	EndIf
	If IsPlayerDead() And Not GemstonesAnyHeroAlive() Then
		Warn('Player and heroes dead')
		Return True
	EndIf
	Return False
EndFunc


Func GemstonesAnyHeroAlive()
	For $heroIndex = 1 To GetHeroCount()
		If Not GetIsDead(GetAgentByID(GetHeroID($heroIndex))) Then Return True
	Next
	Return False
EndFunc


;~ While Zhellix stays within entrance of citadel area and performs opening ritual then farm run is still on
Func IsZhellixPerformingRitual()
	If IsDoARunFailed() Then Return False

	Local $me = GetMyAgent()
	Local $zhellix = GemstonesZhellixAgent()
	Local $foesCount = CountFoesInRangeOfAgent($me, $gemstones_fight_options['fightRange'])
	; After all waves are finished, Zhellix leaves entrance of citadel area where player is, which makes below check False
	Return (Not GetIsDead($zhellix) And GetDistance($me, $zhellix) < 1500) Or $foesCount > 0
EndFunc