\# CLAUDE.md — Descubre Mapa (iOS)



\## Descripción del proyecto

\*\*Descubre Mapa\*\* es una app nativa de iOS para ciclistas cuyo objetivo es explorar rutas nuevas en cada salida. El usuario indica distancia (km) o tiempo estimado (min), la app sugiere destinos no visitados con puntos de interés (POIs), traza la ruta, muestra el progreso en la Dynamic Island y pinta de forma permanente en el mapa las zonas ya exploradas (efecto "mapa descubierto" / Fog of War inverso).



\## Stack técnico obligatorio

\- \*\*Plataforma:\*\* iOS 17.0+ (Swift 5.9+, SwiftUI).

\- \*\*Mapas y POIs:\*\* `MapKit` nativo (`MKLocalSearch`, `MKDirections`). Si se requieren caminos de tierra o senderos ciclistas que MapKit no cubra, usar la API pública de OpenStreetMap (Overpass API) sin claves de pago. \*\*Prohibido usar Google Maps SDK.\*\*

\- \*\*Localización:\*\* `CoreLocation` (`CLLocationManager`).

\- \*\*Persistencia:\*\* `SwiftData` para rutas, tracks GPS y celdas/zonas descubiertas.

\- \*\*Dynamic Island / Pantalla bloqueada:\*\* `ActivityKit` + `WidgetKit` (Live Activities).

\- \*\*Dependencias:\*\* Cero dependencias externas salvo aprobación explícita del usuario.



\## Arquitectura y estructura de carpetas

Seguir una arquitectura modular limpia (MVVM ligero con `@Observable` de iOS 17):

\- `DescubreMapa/App/` — Punto de entrada, configuración de `ModelContainer` y navegación principal.

\- `DescubreMapa/Core/Location/` — `LocationManager` optimizado para ciclismo en segundo plano.

\- `DescubreMapa/Core/Map/` — Lógica de búsqueda de POIs, cálculo de rutas y motor de zonas descubiertas.

\- `DescubreMapa/Core/Persistence/` — Modelos de `SwiftData` (`RouteRecord`, `ExploredCell`, `PointOfInterest`).

\- `DescubreMapa/Features/MapExplore/` — Vista principal del mapa, overlays de zonas pintadas y fichas de POIs.

\- `DescubreMapa/Features/RoutePlanner/` — Sheet inferior para elegir km/tiempo y ver las 3 sugerencias de sitios nuevos.

\- `DescubreMapa/Features/ActiveRide/` — Controles de ruta activa y sincronización con Live Activities.

\- `DescubreMapaWidget/` — Target de Widget Extension para Dynamic Island y Lock Screen.



\## Reglas de rendimiento y batería (Crítico)

1\. \*\*GPS ligero en segundo plano:\*\* Configurar `CLLocationManager` con `activityType = .fitness`, `allowsBackgroundLocationUpdates = true`, `distanceFilter = 15` metros y `desiredAccuracy = kCLLocationAccuracyNearestTenMeters` (o `kCLLocationAccuracyBest` solo durante navegación activa).

2\. \*\*Sin re-renders masivos en SwiftUI:\*\* No disparar actualizaciones de toda la vista del mapa en cada tick del GPS. Aislar el estado de telemetría (km, tiempo, velocidad) en un `@Observable` independiente del overlay del mapa.

3\. \*\*Pintado eficiente de zonas descubiertas:\*\* No guardar miles de coordenadas crudas para renderizar polígonos pesados. Usar una \*\*cuadrícula espacial ligera\*\* (celdas por lat/lon redondeado o polígonos simplificados) persistida en SwiftData para mantener 60 fps estables incluso tras cientos de kilómetros.



\## Reglas de trabajo para Claude Code

\- \*\*Planificar antes de escribir:\*\* Antes de crear o modificar archivos de una fase nueva, presentar el plan breve y esperar confirmación.

\- \*\*Desarrollo incremental por fases:\*\* No generar toda la app de golpe. Trabajar módulo a módulo.

\- \*\*Código completo y compilable:\*\* No dejar `// TODO` críticos en la lógica principal ni usar APIs deprecadas de iOS 15/16 (usar el nuevo `Map` de SwiftUI en iOS 17 y `@Observable` en lugar de `ObservableObject`).

\- \*\*Idioma:\*\* Interfaz de usuario y comentarios clave en español; nombres de clases, variables y archivos en inglés.



## Decisiones aprobadas (2026-12-30)
- **Excepción:** el mapa principal usa `MKMapView` envuelto en SwiftUI (no el `Map` de SwiftUI), para pintar las zonas con un solo overlay.
- **Sin Mac:** se compila en GitHub Actions (`.github/workflows/build-ipa.yml`) y se instala el `.ipa` sin firmar por sideloading.
- **Diseño completo:** `docs/superpowers/specs/2026-12-30-descubre-mapa-design.md`.
