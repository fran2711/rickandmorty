# Rick and Morty Search

App iOS en SwiftUI para buscar personajes de Rick and Morty por nombre y ver su detalle.

<p>
  <img src="docs/screenshots/1-search-idle.png" width="240" alt="Pantalla de búsqueda vacía">
  <img src="docs/screenshots/2-search-results.png" width="240" alt="Resultados de la búsqueda «Smith»">
  <img src="docs/screenshots/3-detail.png" width="240" alt="Detalle de Morty Smith">
</p>

## API pública

[The Rick and Morty API](https://rickandmortyapi.com/documentation) — gratuita y sin clave.

- Endpoint usado: `GET https://rickandmortyapi.com/api/character?name={query}&page={n}`
- Si ningún personaje coincide, la API responde **404** con `{"error": "There is nothing here"}`. La app lo trata como "sin resultados", no como error. Solo ese cuerpo: cualquier otro 404 (una ruta que cambia, la página HTML de un proxy) es un error HTTP y no se cachea, para no esconder una caída tras «sin resultados» durante todo el TTL.
- Los resultados vienen en páginas de 20; `info.next` indica si hay más.

## Cómo ejecutarla

Requisitos: Xcode 26 o superior, iOS 26+.

1. Abrir `RickAndMorty.xcodeproj`.
2. Seleccionar el esquema **RickAndMorty** y un simulador de iPhone.
3. `⌘R` para ejecutar, `⌘U` para lanzar los tests.

Desde terminal:

```bash
# Tests unitarios (Domain, Data y Presentation)
xcodebuild test -project RickAndMorty.xcodeproj -scheme RickAndMorty \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:RickAndMortyTests

# Todo, incluidos los UI tests (no necesitan conexión: usan datos mockeados)
xcodebuild test -project RickAndMorty.xcodeproj -scheme RickAndMorty \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

## Arquitectura

Un único target organizado en tres capas. Las dependencias apuntan hacia Domain:

```
Presentation ──▶ Domain ◀── Data
```

| Capa | Contenido |
|---|---|
| **Domain** | `RickAndMortyCharacter` (entidad), `CharacterRepository` (protocolo), `SearchCharactersUseCase`. Sin dependencias de UIKit, SwiftUI ni red. |
| **Data** | `HTTPClient` / `URLSessionHTTPClient`, DTOs con su mapeo a dominio, `CharacterRemoteDataSource`, `CharacterSearchCache` y `DefaultCharacterRepository`. |
| **Presentation** | `SearchViewModel` (`@Observable`, `@MainActor`), `SearchView` + `SearchContentView` + `NextPageFooter`, `CharacterRow`, `CharacterDetailView` y componentes comunes (`CharacterImage`, `StatusBadge`, protocolo `ImageLoading`). Un tipo por archivo; todo en SwiftUI. |
| **App** | `AppDependencies`: composition root, único sitio que conoce las implementaciones concretas. |

Los DTOs de la API no salen de la capa Data: la UI solo ve entidades de dominio.

## Decisiones principales

### Cancelación

- `SearchViewModel.search(_:)` guarda la `Task` de la búsqueda en curso y la **cancela** antes de lanzar la siguiente.
- La red usa `URLSession.data(from:)` nativo, que aborta la petición HTTP cuando la tarea se cancela.
- Hay un **debounce** de 300 ms (`Task.sleep`): mientras el usuario escribe, las búsquedas se cancelan antes de hacer ninguna petición.
- Aunque una respuesta llegue tarde (por ejemplo, de una fuente que ignore la cancelación), el view model comprueba `Task.isCancelled` antes de tocar el estado, así que **nunca se muestran resultados de una búsqueda anterior**. Lo cubre el test `ignores the results of a search superseded by a newer one`.
- **Sin parpadeo al escribir:** si ya hay resultados (o el estado «sin resultados») en pantalla, una búsqueda nueva no los sustituye por un spinner en cada tecla. Se quedan atenuados, inactivos y con un indicador de carga encima (`isRefreshing`) hasta que responde la búsqueda nueva, que los reemplaza. Una respuesta antigua nunca llega a la pantalla, y mientras tanto no se puede pedir la página siguiente de la lista vieja (cancelaría la búsqueda en curso). Lo cubre el UI test `testTypingOverResultsKeepsTheListOnScreen`, que falla con el comportamiento anterior.

### Cache

- `CharacterSearchCache` es un `actor`: `[query normalizada + página: (página, expiresAt)]`.
- La clave es la query sin espacios y en minúsculas (`"Rick "` y `"rick"` comparten entrada) más el número de página.
- TTL de **3 minutos**. El repositorio es *cache-first*: si hay entrada válida la devuelve sin llamar a red; si no existe o ha expirado, va a red y actualiza la cache.
- Las búsquedas fallidas no se cachean y las entradas caducadas se purgan al guardar, para que no crezca sin límite.
- El reloj se inyecta (`now: () -> Date`), así la expiración se testea sin esperas reales.
- **Persistencia en disco (opcional):** con un `CacheStore` la cache se guarda en `Caches/character-search-cache.json` y las entradas aún válidas sobreviven a un relanzamiento. Es *best effort*: si el archivo falta o está corrupto, se registra con `os.Logger` y la cache arranca vacía. Los UI tests no la usan, para empezar siempre limpios.
- **Sin `URLCache` en la API:** la API responde con `Cache-Control: max-age` de 90 días. Con `URLSession.shared`, al expirar nuestra cache la respuesta saldría del disco de `URLCache` en vez de la red. La sesión `URLSession.api` no tiene `URLCache`, así que el TTL de `CharacterSearchCache` es la única fuente de verdad.

### Imágenes

`AsyncImage` no tiene cache propia, y el `URLCache` por defecto descarta los avatares (~40 KB) en memoria. Cada vez que se recreaba una fila (scroll, nueva búsqueda, volver del detalle) la imagen se descargaba y decodificaba de nuevo, con parpadeo del placeholder. Por eso hay un `CachedImageLoader` propio:

- **Memoria:** imágenes ya decodificadas en un `NSCache`; una fila que se recrea pinta su imagen en el primer frame.
- **Disco:** `URLSession.images` con un `URLCache` de 200 MB en `Caches/images`. Los avatares son `immutable`, así que sobreviven a relanzamientos sin volver a la red.
- **Peticiones duplicadas:** varias filas que piden la misma URL a la vez comparten una sola descarga (`actor` con las tareas en curso).
- **Descargas abandonadas:** si todas las filas que esperan una descarga que aún está en cola se cancelan (scroll rápido, búsqueda nueva), la descarga sale de la cola sin llegar a la red y no retrasa los avatares visibles. Una descarga ya empezada termina y queda en cache para la próxima vez.
- **Máximo 4 descargas simultáneas:** los avatares salen del mismo host que la búsqueda, y la API responde **429 (Too Many Requests)** a las ráfagas. Si aun así llega un 429, el usuario ve «Hay demasiadas peticiones seguidas…» con el botón de reintento, en vez de un error genérico.
- **Decodificación fuera del hilo principal** (`byPreparingForDisplay`), para que el scroll no la pague.
- Presentation solo conoce el protocolo `ImageLoading` (inyectado por el entorno de SwiftUI); la implementación vive en Data y se conecta en `AppDependencies`.

### Paginación y reintento

- Al llegar al final de la lista se pide la página siguiente y se añade a los resultados. Comparte la misma `Task` cancelable que la búsqueda: si el usuario busca otra cosa, la página pendiente se descarta.
- El repositorio rechaza (sin cachearla) una página cuyo `info.next` no avanza respecto a la pedida, así la lista nunca vuelve a pedir la misma página en bucle. Al añadir una página se descartan los personajes que ya están en la lista, porque `List` necesita identificadores únicos.
- Si falla la búsqueda, el estado de error ofrece **Reintentar**; si falla una página siguiente, se mantienen los resultados y aparece un botón de reintento al final.

### Concurrencia

- Swift 6 con comprobación estricta de concurrencia.
- Los tipos que cruzan fronteras de aislamiento son `Sendable`; el estado compartido (cache) es un `actor`; la UI y el view model son `@MainActor`.

## Tests

Hechos con **Swift Testing** (`RickAndMortyTests/`). El UI test usa XCTest, que es lo que requiere `XCUIApplication`.

| Suite | Qué valida |
|---|---|
| `SearchCharactersUseCaseTests` | Domain con repositorio mockeado: delega la query, recorta espacios, ignora queries vacías y propaga errores. |
| `CharacterSearchCacheTests` | Acierto antes de expirar, fallo tras el TTL, normalización de claves, separación por query y página, purga de caducadas, restauración desde disco (válidas, caducadas y datos corruptos). |
| `FileCacheStoreTests` | Lectura sin archivo e ida y vuelta escribiendo en disco. |
| `DefaultCharacterRepositoryTests` | Uso de cache sin red, cache por página, nueva petición tras expirar, URL de búsqueda, siguiente página, 404 «nothing here» → vacío, cualquier otro 404 → error sin cachear, `next` que no avanza → error sin cachear, errores HTTP y de decodificación, no cachear fallos. |
| `SearchViewModelTests` | Estados idle/loading/loaded/empty/failed, resultados previos visibles mientras se refresca, mensaje específico ante un 429, reintento, paginación (añadir, sin duplicar personajes, fallo recuperable, sin más páginas) y descarte de resultados obsoletos al cancelar búsquedas y páginas. |
| `CachedImageLoaderTests` | Descarga y decodifica, sirve desde memoria sin segunda petición, comparte la descarga entre peticiones simultáneas, limita las descargas concurrentes, saca de la cola las descargas que ya nadie espera (y mantiene las que alguien sigue esperando), no cachea fallos HTTP ni datos que no son imagen. |
| `URLSessionConfigurationTests` | La sesión de la API no usa `URLCache`; la de imágenes tiene cache en disco. |
| `UITestingHTTPClientTests` | Que la fixture offline de los UI tests filtra por nombre, pagina y responde como el 404 real. |
| `RickAndMortyUITests` | Caja negra sobre la app: arranque, búsqueda con resultados filtrados, la lista no desaparece al seguir escribiendo, paginación al llegar al final de la lista, navegación al detalle y estado sin resultados. |

### UI tests sin dependencias externas

Los UI tests **nunca llaman a la API real**: una API caída o lenta no puede romperlos.

- Lanzan la app con el argumento `-ui-testing`. `AppDependencies` sustituye entonces el `URLSessionHTTPClient` por `UITestingHTTPClient`, que responde desde `Preview Content/UITesting/ui-testing-characters.json` imitando el endpoint (filtro `?name=`, páginas de 2 con `info.next` para ejercitar la paginación, y 404 si no hay coincidencias).
- El doble está en el punto más bajo (transporte HTTP), así que el resto de la app —decodificación, cache, caso de uso, view model y vistas— se ejecuta igual que en producción.
- Ese código está en `Preview Content` y dentro de `#if DEBUG`: no llega a las builds de Release.
- El test de detalle comprueba que Rick tiene **3** episodios, un valor que solo existe en la fixture (la API real devuelve 51); así se garantiza que no se usó la red.
- Las vistas exponen identificadores de accesibilidad (`detail.species`, `detail.origin`…) para que los tests no dependan de cómo iOS agrupa los textos.
