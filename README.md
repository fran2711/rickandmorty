# Rick and Morty Search

App iOS en SwiftUI para buscar personajes de Rick and Morty por nombre y ver su detalle.

## API pública

[The Rick and Morty API](https://rickandmortyapi.com/documentation) — gratuita y sin clave.

- Endpoint usado: `GET https://rickandmortyapi.com/api/character?name={query}`
- Si ningún personaje coincide, la API responde **404** con `{"error": "There is nothing here"}`. La app lo trata como "sin resultados", no como error.
- Solo se pide la primera página (20 resultados); la paginación queda fuera del alcance.

## Cómo ejecutarla

Requisitos: Xcode 16 o superior (el proyecto usa carpetas sincronizadas), iOS 17.4+.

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
| **Presentation** | `SearchViewModel` (`@Observable`, `@MainActor`), `SearchView`, `CharacterRow`, `CharacterDetailView`. Todo en SwiftUI. |
| **App** | `AppDependencies`: composition root, único sitio que conoce las implementaciones concretas. |

Los DTOs de la API no salen de la capa Data: la UI solo ve entidades de dominio.

## Decisiones principales

### Cancelación

- `SearchViewModel.search(_:)` guarda la `Task` de la búsqueda en curso y la **cancela** antes de lanzar la siguiente.
- La red usa `URLSession.data(from:)` nativo, que aborta la petición HTTP cuando la tarea se cancela. (El código anterior envolvía `dataTask` en una continuation y la cancelación no llegaba a la red.)
- Hay un **debounce** de 300 ms (`Task.sleep`): mientras el usuario escribe, las búsquedas se cancelan antes de hacer ninguna petición.
- Aunque una respuesta llegue tarde (por ejemplo, de una fuente que ignore la cancelación), el view model comprueba `Task.isCancelled` antes de tocar el estado, así que **nunca se muestran resultados de una búsqueda anterior**. Lo cubre el test `ignores the results of a search superseded by a newer one`.

### Cache

- `CharacterSearchCache` es un `actor` en memoria: `[query normalizada: (resultados, expiresAt)]`.
- La clave es la query sin espacios y en minúsculas (`"Rick "` y `"rick"` comparten entrada).
- TTL de **3 minutos**. El repositorio es *cache-first*: si hay entrada válida la devuelve sin llamar a red; si no existe o ha expirado, va a red y actualiza la cache.
- Las búsquedas fallidas no se cachean.
- El reloj se inyecta (`now: () -> Date`), así la expiración se testea sin esperas reales.

### Concurrencia

- Swift 6 con comprobación estricta de concurrencia.
- Los tipos que cruzan fronteras de aislamiento son `Sendable`; el estado compartido (cache) es un `actor`; la UI y el view model son `@MainActor`.

## Tests

Hechos con **Swift Testing** (`RickAndMortyTests/`). El UI test usa XCTest, que es lo que requiere `XCUIApplication`.

| Suite | Qué valida |
|---|---|
| `SearchCharactersUseCaseTests` | Domain con repositorio mockeado: delega la query, recorta espacios, ignora queries vacías y propaga errores. |
| `CharacterSearchCacheTests` | Acierto antes de expirar, fallo tras el TTL, normalización de claves y separación entre queries. |
| `DefaultCharacterRepositoryTests` | Uso de cache sin red, nueva petición tras expirar, URL de búsqueda, 404 → vacío, errores HTTP y de decodificación, no cachear fallos. |
| `SearchViewModelTests` | Estados idle/loading/loaded/empty/failed y descarte de resultados obsoletos al cancelar. |
| `UITestingHTTPClientTests` | Que la fixture offline de los UI tests filtra por nombre y responde como el 404 real. |
| `RickAndMortyUITests` | Caja negra sobre la app: arranque, búsqueda con resultados filtrados, navegación al detalle y estado sin resultados. |

### UI tests sin dependencias externas

Los UI tests **nunca llaman a la API real**: una API caída o lenta no puede romperlos.

- Lanzan la app con el argumento `-ui-testing`. `AppDependencies` sustituye entonces el `URLSessionHTTPClient` por `UITestingHTTPClient`, que responde desde `Preview Content/UITesting/ui-testing-characters.json` imitando el endpoint (filtro `?name=` y 404 si no hay coincidencias).
- El doble está en el punto más bajo (transporte HTTP), así que el resto de la app —decodificación, cache, caso de uso, view model y vistas— se ejecuta igual que en producción.
- Ese código está en `Preview Content` y dentro de `#if DEBUG`: no llega a las builds de Release.
- El test de detalle comprueba que Rick tiene **3** episodios, un valor que solo existe en la fixture (la API real devuelve 51); así se garantiza que no se usó la red.
- Las vistas exponen identificadores de accesibilidad (`detail.species`, `detail.origin`…) para que los tests no dependan de cómo iOS agrupa los textos.
