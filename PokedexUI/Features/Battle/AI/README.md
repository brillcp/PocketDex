# Battle AI

The AI opponent, built entirely on [PokeBattleKit](https://github.com/brillcp/PokeBattleKit)'s
rule-based AI. There's no language model.

| Decision | Where | How |
|---|---|---|
| Loadout | `BattleSetupViewModel` | The last four moves the wild Pokémon's species learns by its level; `LoadoutStrategy.heuristicPick` for a species with no level-up moves |
| Move each turn | `BattleAIService.chooseMove` | `MoveStrategy.heuristicPick` (weighted random among the near-best moves) + `MoveStrategy.adjust` |

## Files

```
AI/
  BattleAIService.swift           protocol + actor, the move each turn
  BattleAIDriver.swift            per-battle history and scouted player moves
```

Everything that decides how well the AI plays lives in PokeBattleKit, where
its tests check it across the whole Pokédex. Change the AI there, not here.
