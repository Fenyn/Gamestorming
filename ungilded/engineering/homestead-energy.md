# Homestead energy

- Choice: tools and the rod cost energy and stop at zero. Walking, foraging, trading and trips do not. Anthony picked this on 2026-12-30.
- Numbers: `energy` in `assets/homestead/farm.json`, and `energy` of each meal in `buildings.json`. The rules are in `HomesteadState.Energy.cs`.
- Rejected: fainting, lost coins and slow walking at zero. No outside sources were looked up for this note.
- Guard: `Food_IsAllNamedInTheStash` in `ComponentStaticGuardTests.cs`.
