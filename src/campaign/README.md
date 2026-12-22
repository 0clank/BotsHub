# Campaign steps

Recordings of Action Recorder placed here (subfolders allowed) are chained into one **Campaign** bot per campaign.

File names: `<index>_<campaign>_<class or faction>_<name>.json`

| Part | Meaning |
| --- | --- |
| index | Position of the step, steps are played in index order (`0001`, `0002`...) |
| campaign | `Prophecies`, `Factions`, `Nightfall`, `EotN`, or any other word: one Campaign bot each |
| class or faction | `All` (or left out) for every class, a profession (`Warrior`...`Dervish`), a faction (`Kurzick`, `Luxon`), or both (`Warrior-Kurzick`) |
| name | Free text, shown in the list of steps |

Several files can share an index: each character plays the one made for its class and faction, else the one for every class,
and skips the step when there is none.

Each step is played exactly as it was recorded: the Action Playback settings are not used.

Progress is kept for each character in `conf/campaign_progress.ini`: the steps it completed (shown with a checkmark, by file name)
and the step to resume from. Renaming a step file loses its checkmark. **Clear checkmarks** forgets the character's progress in the campaign.
