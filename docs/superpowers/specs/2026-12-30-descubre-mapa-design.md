# Descubre Mapa — Diseño (Fase 0, aprobado el 2026-12-30)

## Objetivo
Explorar rutas nuevas en cada salida: el usuario pide km o minutos, la app propone destinos no visitados y pinta para siempre lo ya recorrido.

## Enfoques para pintar
- **Elegido: `MKMapView` envuelto en SwiftUI + un único overlay** que rellena las celdas desde las máscaras en segundo plano.
- Descartado: `Map` de SwiftUI. Solo admite polígonos/líneas/círculos/marcadores; con 1.000 km serían hasta ~190 polígonos y ~19.000 vértices en pantalla.

## Cuadrícula y modelos
Subcelda ≈ 29 m (desplazamiento de bits sobre `MKMapPoint`); bloque = 64×64 subceldas (≈ 1,9 km) = máscara de 512 bytes. Cada punto GPS marca su subcelda y las 8 vecinas (banda de ≈ 87 m). Sin bits nuevos no se redibuja ni se guarda. Al alejar el zoom se dibuja a 29 m → 233 m → 1,9 km.

- `ExploredCell`: `@Attribute(.unique) key: Int` ((bloqueX << 14) | bloqueY), `mask: Data`. Guardado cada 30 s buscando por clave y actualizando (no confiar en upsert).
- `RouteRecord`: `startedAt`, `endedAt?` (nil = en curso o cortada; se cierra al reabrir), `distance`, `movingTime`, `@Attribute(.externalStorage) track: Data` (12 bytes/punto: lat, lon, segundo), `destination?`.
- `PointOfInterest` (solo elegidos): `@Attribute(.unique) key` (nombre + subcelda), `name`, `category?`, `latitude`, `longitude`, relación inversa `routes`.

Sin `#Unique` ni `#Index` (exigen iOS 18).

## Algoritmo de 3 destinos
1. Minutos → km con el ritmo elegido: media del usuario (si hay historial), Paseo 15, Normal 20 (por defecto) o Rápido 25 km/h. Los km son ida y vuelta por el mismo camino. Radio = km / 2 / 1,35.
2. Sin red: 12 rumbos, quedarse con los 6 menos explorados.
3. Búsqueda de POIs de MapKit alrededor del final de cada rumbo.
4. Descartar POIs con una subcelda explorada a < ~100 m. Rumbo sin POI → «Zona sin explorar».
5. Ruta ciclista con alternativas; elegir la de más celdas nuevas; válida si ida y vuelta ≈ pedido ±15 %. Apple etiqueta las rutas ciclistas como `.automobile`, así que el coche se detecta por autopistas o > 28 km/h (distancia / `expectedTravelTime`); entonces, usar a pie. El tiempo mostrado sale siempre del ritmo elegido.
6. El rodeo se ajusta con lo medido en cada ruta. Si faltan destinos, se prueban los otros 6 rumbos, una sola vez.
7. 3 tarjetas ordenadas por % de ruta nueva. Si salen menos, mostrarlas y sugerir más km.

~11–13 peticiones de media, 24 máximo (límite observado ~50/min).

## Fases
1. **Mapa + GPS + pintado.** `LocationManager`, cuadrícula, overlay, Iniciar/Terminar, panel de telemetría (`@Observable` aparte). `pausesLocationUpdatesAutomatically = false`; solo se graba con salida iniciada. Hecho: pinta en vivo, persiste al reabrir, 60 fps con 5.000 km simulados.
2. **POIs interactivos.** Búsqueda en zona visible, filtros, ficha con Look Around (castillos/monumentos por texto en iOS 17). Un sitio sale «Explorado» si hay zona pintada a ≈ 100 m (se calcula de la cuadrícula, no se guarda; cambio aprobado el 2026-12-31). `PointOfInterest` pasa a la Fase 3.
3. **Planificador km/min.** Algoritmo, selector, 3 tarjetas, ruta en mapa. Hecho: pedir 30 km da rutas de 25,5–34,5 km.
4. **Dynamic Island.** ActivityKit: compacta, expandida y bloqueo; actualiza cada 100 m y al parar o arrancar. `Shared/` va en los dos targets. Hecho: avanza toda la salida con el iPhone bloqueado (máx. 8 h).

Fuera de alcance: Overpass, navegación por voz, iCloud, exportar GPX.

## Entorno
Sin Mac (Windows). Compila GitHub Actions (`macos-15-intel`, Xcode 26.3) → `.ipa` sin firmar → Sideloadly. No hay simulador ni depurador: las pruebas son en el iPhone, y la lógica pura (cuadrícula, filtro de destinos) se comprueba en el runner con `swiftc`.
