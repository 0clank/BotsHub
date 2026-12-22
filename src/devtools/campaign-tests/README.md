# Campaign tests

A small fake campaign for the **Dev tools > Campaign Tests** bot: it checks in the game how written campaign steps find their
way, in places that are hard on purpose. The files are played in name order. They take no quest and send no dialog, and the
progress of the real campaigns is not touched.

The format is the one of `src/campaign/README.md`, each action being one test, with these keys added:

| Key | Meaning |
| --- | --- |
| `result` | `"fail"` when the action has to fail; it has to work otherwise |
| `end`, `within` | Where the character has to be afterwards, and how close (400 when left out) |

An action also fails its test when the character ends up in another map than expected. Each time a map is entered, the
walkable area has to be complete and the one of that map.

Needed: Eye of the North and Gunnar's Hold unlocked. `02 Loading.json` goes a short way into Ice Cliff Chasms and Norrhart
Domains, so take a party.
