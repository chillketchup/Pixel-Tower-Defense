Codebase for the Roblox game Pixel Tower Defense
Link to full game: https://www.roblox.com/games/10076087668/Pixel-Tower-Defense

There is unfortunately no version history as it would require downloading hundreds of place versions from Roblox and rebuilding them by hand here.

## Descriptions

- `.server.luau` = Script
- `.client.luau` = LocalScript
- `.luau` = ModuleScript

```
Game/                                        place where games are played
  ReplicatedStorage/
    Modules/
      Health.luau                            health bars above enemies
  ServerScriptService/
    General.server.luau                      entry point, starts the round system
    General/
      Round.luau                             controls the flow of the game: voting, waves, win/lose
      Tower.luau                             tower placing, attacking, upgrading, selling, targeting, skills
      Unit.luau                              units summoned by towers
      Invader.luau                           enemy spawning, movement and abilities
    DataStore.server.luau                    loads player data, saves rewards on leave
    OnPlayerAdded.server.luau                initialises things like starting gold and collision groups
    TeleportOnExit.server.luau               teleports players back to the Lobby
    SafeTeleport.luau                        handles failed teleports and retries
  StarterGui/
    GameGui/
      GameControl.client.luau                main in-game UI: voting, tower placement, upgrades, end screen
  StarterPlayer/                             animation script

Lobby/                                       place where players buy towers and join games
  ReplicatedStorage/
    TowerShop.luau                           tower names, prices, stats and upgrade descriptions
    SkillTreeInfo.luau                       skill trees (permanent upgrades) for towers: costs and effects
  ServerScriptService/
    PlayServer.server.luau                   server list, parties, teleports players into Game
    ShopServer.server.luau                   player data, buying and equipping towers
    SafeTeleport.luau                        handles failed teleports and retries
  StarterGui/
    MainGui/
      MainClient.client.luau                 player card and level UI
    ServersGui/
      PlayClient.client.luau                 server browser UI
    ShopGui/
      ShopClient.client.luau                 tower shop UI
    SpecialGui/
      SpecialClient.client.luau              skill tree UI
  StarterPlayer/                             animation script
```
