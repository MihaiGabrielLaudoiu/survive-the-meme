[English](README.md) | Español

# Survive the Meme

Juego multijugador de Roblox por rondas: los jugadores inventan memes, los invocan a una arena y sobreviven a los peligros hasta que queda uno. Este repositorio contiene **solo los scripts en Luau**: el código del juego exportado desde Roblox Studio, más el documento de dirección de arte.

> **Repo de documentación.** El contenido publicado es mi código de juego y mis notas de diseño. No se incluyen los ficheros de lugar (`.rbxm`), los assets de malla y textura, los sonidos ni los modelos de memes de terceros. Pertenecen a sus creadores o a la biblioteca de assets de Roblox.

![Plaza del hub con el HUD](docs/screenshots/plaza.jpg)

## Qué es

- **Género:** party por rondas de último en pie, con contenido generado por los jugadores (escriben nombres de memes y el juego los convierte en personajes).
- **Bucle:** intermedio → fase de escritura (todos escriben un nombre de meme) → invocación (un jugador elige uno) → aparición en la arena → los peligros aumentan → resultados → siguiente ronda.
- **Por qué existe este repo:** mostrar cómo estructuro un juego de Roblox con autoridad en el servidor: configuración en un módulo, servicios en el servidor, clientes ligeros y una dirección de arte escrita para que el aspecto sea coherente.

## Arquitectura

```mermaid
flowchart LR
  subgraph RS[ReplicatedStorage / SYM]
    CFG[Config]
    LIB[MemeLibrary + catálogos]
    UI[Kit de UI: tema + componentes + animador]
    EV[(Events: RemoteEvents)]
  end
  subgraph SSS[ServerScriptService / SYM]
    GM[GameManager: máquina de estados de ronda]
    MF[MemeFactory / ShelterFactory]
    DS[DamageService]
    PS[PlayerService]
    MM[MatchmakingService]
    BM[BossManager]
    PU[PowerUpManager]
    LB[LeaderboardService]
    MO[MonetizationService]
  end
  subgraph SP[StarterPlayerScripts]
    GC[GameClient]
    LT[LiveTypingClient]
    JC[JuiceClient]
    SC[SpectateClient]
  end
  CFG --> GM
  LIB --> GM
  GM --> MF
  GM --> DS
  GM --> PS
  GM --> MM
  GM --> BM
  GM --> PU
  GM --> LB
  EV <--> GM
  EV <--> GC
  EV <--> LT
  UI --> GC
  MO --> PS
```

### Capas

| Capa | Responsabilidad | Por qué |
|---|---|---|
| `Config` | Cada temporizador, tope y número de balance (intermedio, tiempo de escritura, rampa de peligros, vida). | Un solo sitio para ajustar un juego en vivo sin buscar por los servicios. |
| `GameManager` | Dueño de la máquina de estados de ronda; es el único módulo que avanza rondas. | Una sola autoridad evita carreras entre temporizadores y acciones del jugador. |
| Servicios (`DamageService`, `PlayerService`, …) | Lógica en servidor. Los clientes nunca deciden daño, puntuación ni resultados. | Autoridad del servidor: quien intenta hacer trampa solo puede pedir, no conceder. |
| `Events` | `RemoteEvent` para estado de ronda, envíos y feedback. | Superficie pequeña y explícita entre cliente y servidor. |
| Clientes | Entrada, HUD, vista previa al escribir, animaciones de "juice", cámara de espectador. | Solo presentación. |

## Decisiones de diseño

- **Autoridad en el servidor para todo lo que importa.** Envíos, invocaciones y daño se validan en el servidor; el cliente solo envía intención.
- **Configuración como datos.** Los números de ajuste viven en `Config.luau` con comentario en los que no son obvios (por ejemplo, `WritingTime` está pensado para el teclado del móvil).
- **Rampa de peligros en vez de oleadas fijas.** `StartHazards` y `HazardRampSeconds` suben el número gradualmente hasta `MaxHazards`, sin una línea de tiempo guionizada.
- **Invulnerabilidad al aparecer** (`InvulnerabilityTime`) y cooldown de daño, para que entrar en la arena sea justo.
- **Dirección de arte escrita primero** (`ART.md`): look de bloques de Roblox, paleta limitada por zona, rejilla de 1 stud y escalas fijas de personaje y props. Así el contenido colocado proceduralmente sigue siendo coherente.

## Estructura del repositorio

```
src/
  ReplicatedStorage/SYM/   configuración compartida, catálogos, kit de UI
  ServerScriptService/SYM/ servicios de servidor y lógica de ronda
  StarterPlayer/StarterPlayerScripts/  controladores de cliente
ART.md                     dirección de arte y reglas de construcción
```

Los scripts son una exportación de Studio (no incluyo un fichero de proyecto de Rojo), así que para ejecutarlos hay que crear la misma jerarquía de carpetas en Studio y colocar cada script bajo su padre.

## Ejecutarlo

1. Crea una experiencia nueva en Roblox Studio y activa los ajustes de Team Create / API que necesites para publicarla.
2. Recrea la estructura de carpetas de arriba bajo `ReplicatedStorage`, `ServerScriptService` y `StarterPlayerScripts`.
3. Añade tus propios modelos de memes y sonidos (no incluidos) y ajusta `MemeLibrary` / `AudioCatalog`.
4. Pulsa **Play** con varios clientes de prueba o usa la prueba multicliente de Studio.

## Contenido de terceros

- Los nombres y personajes de memes que aparecen en `MemeLibrary` son referencias culturales de terceros. Sus modelos 3D e imágenes **no** están en este repo.
- Los IDs de assets de Roblox de los catálogos apuntan a assets subidos a Roblox por sus creadores; no se redistribuyen aquí.

## Licencia

AGPL-3.0. Ver [LICENSE](LICENSE).
