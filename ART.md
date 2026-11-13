# Dirección de arte — "Roblox clásico de bloques"

Referencia: `ref/referencia-hub-survive-your-ideas.png` (hub de Survive Your Ideas, captura de Mihai del 2026-11-13).
Sustituye a la dirección "juguete cartoon" de `PLAN-MAESTRO.md`.

## Qué se ve en la referencia y copiamos
- **Bloques con studs**: todo el suelo y los volúmenes son bloques grandes con la textura clásica de studs.
  Se nota que es Roblox y es barato de construir con partes, sin assets externos.
- **Terrazas**: el terreno sube en escalones de 2-4 studs, con frentes grises (piedra) y tapas de color.
- **Isla en el mar**: hub y mapas rodeados de agua; nunca una losa flotando en el vacío.
- **Vegetación de bloques**: palmeras de troncos escalonados, arbustos cúbicos, flores de 2-3 piezas.
- **Mobiliario temático**: sombrillas, toallas, cubos de playa; tablones de madera con techo para rankings.
- **Luz de mediodía**: cielo azul con nubes, sol alto, sombras marcadas, sin niebla ni tono gris.
- **UI grande y gruesa**: cuenta atrás enorme arriba ("Próximo partido 0:13 · 9/20"), botones laterales
  cuadrados con icono ilustrado y etiqueta debajo, botón "Play" oscuro abajo en el centro, dinero abajo a la
  izquierda con icono de monedas, hotbar de objetos. Texto blanco con contorno oscuro.

## Reglas de construcción
- Material `Plastic` con textura de studs en superficies de suelo y volúmenes; `SmoothPlastic` solo en
  detalles pequeños. `Neon` solo en acentos pequeños (portal, marcadores).
- Rejilla de 1 stud; alturas de escalón múltiplos de 2.
- Personaje ≈ 5 studs. Escalón 2-4. Palmera 14-20. Tablón de ranking 10-12 de alto. Meme normal 6-10. Jefe 20+.
- Colores puros y saturados, sin degradados ni texturas realistas.
- Los memes siguen reconocibles y cutres a propósito, con ojos saltones como firma.

## Paletas (RGB)
| Zona | Base | Secundario | Frente/piedra | Acento | Agua/borde |
|---|---|---|---|---|---|
| Hub | césped 75,200,60 | arena 240,205,110 | 130,130,140 | rojo 220,50,50 | 40,170,240 |
| Isla Tropical | 90,210,70 | 245,215,130 | 150,120,90 | 255,120,60 | 30,160,235 |
| Ciudad de Memes | asfalto 70,75,85 | acera 190,190,195 | ladrillo 170,80,60 | amarillo 255,210,40 | 60,140,220 |
| Isla Volcánica | roca 60,55,60 | ceniza 110,100,100 | 40,35,40 | lava 255,100,20 | lava 255,70,0 |

## Luz por defecto (mediodía de la referencia)
`ClockTime 13.5`, `Brightness 3`, `GlobalShadows true`, `Atmosphere` densidad 0.25 / haze 0 / color 200,225,255,
`Bloom` intensidad 0.4 / umbral 1.2, `ColorCorrection` saturación 0.15 / contraste 0.08, nubes (`Terrain.Clouds`)
cobertura 0.55.
