# Documentación Técnica - Sistema de Pagos de Facturas

## 📋 Resumen Ejecutivo

**Nombre:** Pago de Facturas  
**Plataforma:** Flutter (Android, iOS, Web)  
**Versión:** 1.0.0  
**Propósito:** Aplicación para gestionar pagos internacionales con conversión de moneda (USD a CUP) y generación de tablas de pagos para múltiples clientes.

---

## 🏗️ Arquitectura de la Aplicación

### Stack Tecnológico

- **Framework:** Flutter 3.6+
- **Lenguaje:** Dart
- **Navegación:** go_router 16.2.0
- **Estado:** Provider 6.1.2
- **Almacenamiento:** SharedPreferences (almacenamiento local)
- **UI:** Material Design 3 con temas claro/oscuro

### Estructura del Proyecto

```
lib/
├── main.dart                          # Punto de entrada
├── nav.dart                           # Configuración de navegación
├── theme.dart                         # Temas y estilos
├── models/                            # Modelos de datos
│   ├── client.dart                    # Modelo de cliente
│   ├── payment_table.dart             # Modelo de tabla de pago
│   ├── payment_row.dart               # Modelo de fila de pago
│   ├── user_profile.dart              # Perfil de usuario
│   └── app_settings.dart              # Configuración de app
├── services/                          # Lógica de negocio
│   ├── local_storage_service.dart     # Servicio de almacenamiento
│   ├── client_service.dart            # Gestión de clientes
│   ├── payment_table_service.dart     # Gestión de tablas de pago
│   ├── settings_service.dart          # Configuración
│   ├── export_service.dart            # Exportación de datos
│   └── pin_lock_state.dart            # Bloqueo por PIN
├── pages/                             # Pantallas de la app
│   ├── dashboard_page.dart            # Pantalla principal
│   ├── clients_page.dart              # Lista de clientes
│   ├── client_form_page.dart          # Formulario de cliente
│   ├── table_wizard_page.dart         # Creación de tablas
│   ├── history_page.dart              # Historial de pagos
│   ├── settings_page.dart             # Ajustes
│   └── pin_lock_page.dart             # Pantalla de PIN
├── widgets/                           # Componentes reutilizables
│   ├── app_top_bar.dart               # Barra superior
│   └── app_brand.dart                 # Logo/marca
└── utils/                             # Utilidades
    ├── calculation.dart               # Cálculos financieros
    ├── formatting.dart                # Formateo de datos
    └── id.dart                        # Generación de IDs
```

---

## 📊 Modelos de Datos

### 1. ClientModel (`models/client.dart`)

Representa un cliente del sistema.

**Campos:**
- `id` (String): Identificador único
- `fullName` (String): Nombre completo del cliente
- `shortName` (String): Nombre corto/alias
- `notes` (String?): Notas opcionales
- `createdAt` (DateTime): Fecha de creación

**Métodos:**
- `toJson()`: Convierte a Map para almacenamiento
- `fromJson()`: Crea instancia desde Map
- `copyWith()`: Crea copia con campos modificados
- `listFromJsonString()`: Deserializa lista desde JSON string

---

### 2. PaymentTableModel (`models/payment_table.dart`)

Representa una tabla de pagos para un cliente específico.

**Campos:**
- `id` (String): Identificador único
- `clientId` (String): ID del cliente asociado
- `tableName` (String): Nombre de la tabla
- `date` (DateTime): Fecha del pago
- `paymentType` (PaymentType): Tipo de pago (cup o usd)
- `percentApplied` (double): Porcentaje aplicado
- `cupRateApplied` (double?): Tasa CUP aplicada (solo si tipo=cup)
- `totalBaseUsd` (double): Total base en USD
- `totalPlusPercentUsd` (double): Total + porcentaje en USD
- `totalFinalCup` (double?): Total final en CUP (si aplica)
- `totalFinalUsd` (double?): Total final en USD (si aplica)
- `createdAt` (DateTime): Fecha de creación

**Enum PaymentType:**
- `cup`: Pago en pesos cubanos
- `usd`: Pago en dólares

---

### 3. PaymentRowModel (`models/payment_row.dart`)

Representa una fila individual dentro de una tabla de pagos.

**Campos:**
- `id` (String): Identificador único
- `tableId` (String): ID de la tabla padre
- `sender` (String): Remitente del pago
- `receiver` (String): Receptor del pago
- `country` (String): País
- `baseAmountUsd` (double): Monto base en USD
- `amountPlusPercentUsd` (double): Monto + porcentaje en USD
- `resultCup` (double?): Resultado en CUP (si aplica)

---

### 4. UserProfile (`models/user_profile.dart`)

Perfil del usuario de la aplicación.

**Campos:**
- `id` (String): Identificador único
- `fullName` (String): Nombre completo
- `alias` (String?): Alias opcional
- `pinHash` (String?): Hash del PIN de seguridad
- `createdAt` (DateTime): Fecha de creación

---

## 🔧 Servicios

### 1. LocalStorageService (`services/local_storage_service.dart`)

Maneja todo el almacenamiento local usando SharedPreferences.

**Claves de almacenamiento:**
- `keyClients`: Lista de clientes
- `keyTables`: Lista de tablas de pago
- `keyRows`: Lista de filas de pago
- `keyProfile`: Perfil de usuario
- `keySettings`: Configuración de app

**Métodos principales:**
- `init()`: Inicializa SharedPreferences
- `getJsonList(key)`: Obtiene lista de objetos JSON
- `setJsonList(key, data)`: Guarda lista de objetos JSON
- `getJson(key)`: Obtiene objeto JSON único
- `setJson(key, data)`: Guarda objeto JSON único

---

### 2. ClientService (`services/client_service.dart`)

Gestiona todas las operaciones CRUD de clientes.

**Métodos:**
- `getAll()`: Obtiene todos los clientes
- `saveAll(clients)`: Guarda lista de clientes
- `create(fullName, shortName, notes)`: Crea nuevo cliente
- `update(client)`: Actualiza cliente existente
- `delete(id)`: Elimina cliente
- `seedIfEmpty()`: Crea clientes demo si no existen

**Clientes Demo:**
1. DT EXPORTS LLC (DT EXPORTS)
2. TORRENS BUSINESS SL (TORRENS)

---

### 3. PaymentTableService (`services/payment_table_service.dart`)

Gestiona tablas de pago y sus filas asociadas.

**Métodos de Tablas:**
- `getAllTables()`: Obtiene todas las tablas
- `createTable(...)`: Crea nueva tabla de pago
- `updateTable(table)`: Actualiza tabla existente
- `deleteTable(id)`: Elimina tabla y sus filas
- `getTableById(id)`: Busca tabla por ID

**Métodos de Filas:**
- `getAllRows()`: Obtiene todas las filas
- `getRowsByTable(tableId)`: Filas de una tabla específica
- `addRow(...)`: Añade nueva fila a tabla
- `updateRow(row)`: Actualiza fila existente
- `deleteRow(id)`: Elimina fila
- `replaceRowsForTable(tableId, rows)`: Reemplaza todas las filas de una tabla

---

### 4. PinLockState (`services/pin_lock_state.dart`)

Gestiona el sistema de bloqueo por PIN.

**Funcionalidad:**
- Bloqueo automático después de inactividad
- Verificación de PIN
- Almacenamiento seguro con hash

---

### 5. ExportService (`services/export_service.dart`)

Maneja la exportación de tablas de pago a PDF.

**Funcionalidad:**
- Generación de PDF con datos de tabla
- Exportación para compartir o guardar

---

## 🧮 Utilidades

### Calculator (`utils/calculation.dart`)

**Funciones:**
- `plusPercent(base, percent)`: Calcula monto + porcentaje
- `toCupIfNeeded(amountUsd, type, cupRate)`: Convierte USD a CUP si es necesario

### IdGen (`utils/id.dart`)

Genera IDs únicos usando UUID v4.

### Formatting (`utils/formatting.dart`)

Formatea números, fechas y monedas para visualización.

---

## 📱 Pantallas (Pages)

### 1. DashboardPage (`pages/dashboard_page.dart`)

**Ruta:** `/`  
**Descripción:** Pantalla principal con accesos rápidos

**Acciones rápidas:**
- Nuevo Pago → `/tables/new`
- Clientes → `/clients`
- Historial → `/history`
- Ajustes → `/settings`

---

### 2. ClientsPage (`pages/clients_page.dart`)

**Ruta:** `/clients`  
**Descripción:** Lista de todos los clientes

**Funciones:**
- Ver lista de clientes
- Buscar clientes
- Editar cliente → `/clients/form?id={clientId}`
- Crear nuevo cliente → `/clients/form`
- Eliminar cliente

---

### 3. ClientFormPage (`pages/client_form_page.dart`)

**Ruta:** `/clients/form?id={clientId}`  
**Descripción:** Formulario para crear/editar cliente

**Campos:**
- Nombre completo
- Nombre corto
- Notas (opcional)

---

### 4. TableWizardPage (`pages/table_wizard_page.dart`)

**Ruta:** `/tables/new?clientId={clientId}`  
**Descripción:** Asistente para crear tabla de pagos

**Pasos:**
1. Seleccionar cliente
2. Configurar tabla (nombre, fecha, tipo de pago, porcentaje, tasa CUP)
3. Añadir filas de pago (remitente, receptor, país, monto)
4. Revisar y guardar

**Cálculos automáticos:**
- Aplicación de porcentaje a cada monto
- Conversión a CUP si es necesario
- Totales por fila y tabla completa

---

### 5. HistoryPage (`pages/history_page.dart`)

**Ruta:** `/history`  
**Descripción:** Historial de todas las tablas de pago

**Funciones:**
- Ver lista de tablas
- Filtrar por cliente o fecha
- Ver detalles de tabla
- Exportar tabla a PDF
- Eliminar tabla

---

### 6. SettingsPage (`pages/settings_page.dart`)

**Ruta:** `/settings`  
**Descripción:** Configuración de la aplicación

**Opciones:**
- Perfil de usuario
- Configuración de PIN
- Temas (claro/oscuro)
- Información de la app

---

### 7. PinLockPage (`pages/pin_lock_page.dart`)

**Descripción:** Overlay de bloqueo por PIN

**Funcionalidad:**
- Se activa después de inactividad
- Requiere PIN para desbloquear
- Protege datos sensibles

---

## 🎨 Sistema de Temas (`theme.dart`)

### Temas Disponibles

- **Light Theme:** Tema claro con Material Design 3
- **Dark Theme:** Tema oscuro con Material Design 3
- **System Theme:** Sigue configuración del sistema

### Constantes de Diseño

**AppSpacing:**
- Espaciados predefinidos (sm, md, lg, xl)
- Paddings consistentes

**AppRadius:**
- Border radius predefinidos (sm, md, lg)

**TextStyle Extensions:**
- `.bold`, `.semiBold`, `.medium`
- Helpers para modificar estilos de texto

---

## 🧭 Sistema de Navegación (`nav.dart`)

### Router (go_router)

**Rutas definidas:**

| Ruta | Constante | Descripción |
|------|-----------|-------------|
| `/` | `AppRoutes.dashboard` | Dashboard principal |
| `/clients` | `AppRoutes.clients` | Lista de clientes |
| `/clients/form` | `AppRoutes.clientForm` | Formulario cliente |
| `/tables/new` | `AppRoutes.tableNew` | Nuevo pago |
| `/history` | `AppRoutes.history` | Historial |
| `/settings` | `AppRoutes.settings` | Ajustes |

**Navegación:**
- `context.go(route)`: Navegar a ruta
- `context.push(route)`: Navegar apilando
- `context.pop()`: Volver atrás

---

## 📦 Dependencias Principales

```yaml
dependencies:
  flutter: sdk
  go_router: ^16.2.0          # Navegación
  provider: ^6.1.2             # Gestión de estado
  shared_preferences: ^2.0.0   # Almacenamiento local
  intl: 0.20.2                 # Internacionalización
  uuid: ^4.0.0                 # Generación de IDs
  pdf: ^3.0.0                  # Generación de PDFs
  printing: ^5.0.0             # Impresión de PDFs
  file_saver: 0.3.1            # Guardar archivos
  share_plus: ^12.0.0          # Compartir archivos
  crypto: ^3.0.0               # Hash para PIN
  google_fonts: ^6.1.0         # Fuentes de Google
  package_info_plus: ^9.0.0    # Info de la app
```

---

## 🔄 Flujo de Trabajo Principal

### Crear un Nuevo Pago

1. Usuario accede al Dashboard
2. Selecciona "Nuevo Pago"
3. **Paso 1:** Selecciona cliente (existente o crea nuevo)
4. **Paso 2:** Configura parámetros de tabla:
   - Nombre de tabla
   - Fecha
   - Tipo de pago (CUP o USD)
   - Porcentaje a aplicar
   - Tasa CUP (si tipo=CUP)
5. **Paso 3:** Añade filas de pago:
   - Por cada pago: remitente, receptor, país, monto USD
   - Sistema calcula automáticamente:
     - Monto + porcentaje
     - Conversión a CUP (si aplica)
6. **Paso 4:** Revisa totales y guarda
7. Tabla se guarda en historial
8. Usuario puede exportar a PDF

### Gestionar Clientes

1. Usuario accede a "Clientes"
2. Ve lista de clientes existentes
3. Puede:
   - Crear nuevo cliente (botón +)
   - Editar cliente existente (tap en cliente)
   - Eliminar cliente (swipe o botón eliminar)
4. Al crear pago, puede seleccionar de esta lista

---

## 💾 Estructura de Datos en Almacenamiento

### SharedPreferences Keys

```dart
'clients'   → JSON Array de ClientModel
'tables'    → JSON Array de PaymentTableModel
'rows'      → JSON Array de PaymentRowModel
'profile'   → JSON Object de UserProfile
'settings'  → JSON Object de AppSettings
```

### Ejemplo de Datos Almacenados

**Cliente:**
```json
{
  "id": "uuid-123",
  "full_name": "DT EXPORTS LLC",
  "short_name": "DT EXPORTS",
  "notes": "Cliente principal",
  "created_at": "2025-01-15T10:00:00.000Z"
}
```

**Tabla de Pago:**
```json
{
  "id": "uuid-456",
  "client_id": "uuid-123",
  "table_name": "Pagos Enero 2025",
  "date": "2025-01-15T00:00:00.000Z",
  "payment_type": "cup",
  "percent_applied": 5.0,
  "cup_rate_applied": 345.0,
  "total_base_usd": 1000.0,
  "total_plus_percent_usd": 1050.0,
  "total_final_cup": 362250.0,
  "total_final_usd": null,
  "created_at": "2025-01-15T10:30:00.000Z"
}
```

**Fila de Pago:**
```json
{
  "id": "uuid-789",
  "table_id": "uuid-456",
  "sender": "Juan Pérez",
  "receiver": "María García",
  "country": "Cuba",
  "base_amount_usd": 100.0,
  "amount_plus_percent_usd": 105.0,
  "result_cup": 36225.0
}
```

---

## 🔐 Seguridad

### Sistema de PIN

- PIN se almacena como hash (usando crypto)
- Bloqueo automático por inactividad
- Overlay modal que bloquea acceso
- Solo se puede desbloquear con PIN correcto

### Datos Locales

- Todos los datos se almacenan localmente
- No hay sincronización con servidor
- No requiere conexión a internet
- Datos persistentes entre sesiones

---

## 🎯 Casos de Uso Principales

### 1. Gestor de Remesas
Usuario gestiona pagos internacionales con conversión de USD a CUP, aplicando comisión y generando reportes.

### 2. Agencia de Transferencias
Empresa que procesa múltiples pagos para diferentes clientes, necesita historial y exportación.

### 3. Contador/Administrador
Profesional que lleva registro de pagos de clientes con cálculos automáticos y documentación en PDF.

---

## 🚀 Características Clave

✅ **Gestión Completa de Clientes:** CRUD completo con datos persistentes  
✅ **Tablas de Pago Flexibles:** Soporte para CUP y USD con conversión  
✅ **Cálculos Automáticos:** Aplicación de porcentajes y conversión de moneda  
✅ **Historial Completo:** Todas las tablas guardadas con búsqueda  
✅ **Exportación PDF:** Generación de documentos profesionales  
✅ **Modo Offline:** Funciona completamente sin internet  
✅ **Seguridad PIN:** Protección con bloqueo automático  
✅ **Responsive:** Funciona en móvil, tablet y web  
✅ **Temas:** Light/Dark mode automático  
✅ **Cross-platform:** Android, iOS y Web

---

## 🔧 Configuración de Desarrollo

### Requisitos
- Flutter SDK 3.6+
- Dart 3.6+
- Android Studio / VS Code
- Dispositivo o emulador

### Comandos
```bash
# Obtener dependencias
flutter pub get

# Ejecutar app
flutter run

# Compilar para web
flutter build web

# Compilar para Android
flutter build apk

# Compilar para iOS
flutter build ios
```

---

## 📝 Notas Importantes

1. **Almacenamiento Local:** Toda la data está en SharedPreferences, no hay backend
2. **Cálculos Financieros:** Todos los cálculos se hacen en cliente
3. **IDs Únicos:** Se usa UUID v4 para todos los identificadores
4. **Relaciones:** Las relaciones entre entidades se mantienen por IDs
5. **Eliminación en Cascada:** Al eliminar una tabla, se eliminan sus filas
6. **Sin Auth:** No hay sistema de login, la app es de usuario único
7. **Exportación:** Los PDFs se generan con librería `pdf` de Dart

---

## 🎨 Widgets Personalizados

### AppTopBar (`widgets/app_top_bar.dart`)
Barra superior consistente con logo y botones de acción.

### AppBrand (`widgets/app_brand.dart`)
Componente de logo/marca de la aplicación.

---

## 📊 Fórmulas de Cálculo

### Aplicar Porcentaje
```dart
MontoFinal = MontoBase + (MontoBase × Porcentaje / 100)
```

### Conversión a CUP
```dart
MontoCUP = MontoUSD × TasaCUP
```

### Ejemplo Completo
```
Monto Base: $100 USD
Porcentaje: 5%
Tasa CUP: 345

1. Aplicar porcentaje:
   $100 + ($100 × 5/100) = $100 + $5 = $105 USD

2. Convertir a CUP:
   $105 × 345 = 36,225 CUP
```

---

## 🔄 Ciclo de Vida de Datos

```
1. Usuario crea cliente → ClientService.create()
2. Datos se guardan en SharedPreferences
3. Usuario crea tabla → PaymentTableService.createTable()
4. Usuario añade filas → PaymentTableService.addRow()
5. Cálculos automáticos → Calculator
6. Guardar totales → updateTable()
7. Ver historial → getAllTables()
8. Exportar → ExportService.generatePDF()
```

---

## 🐛 Manejo de Errores

- Uso de `debugPrint()` para logs
- Try-catch en operaciones de almacenamiento
- Validación de datos en formularios
- Mensajes de error amigables al usuario
- Recuperación graceful de errores de parsing

---

## 🌐 Soporte Multi-plataforma

### Android
- Permisos de almacenamiento configurados
- Soporte para Android 5.0+

### iOS
- Permisos de almacenamiento configurados
- Soporte para iOS 12.0+

### Web
- Funciona en navegadores modernos
- localStorage para persistencia
- Responsive design

---

## 📈 Escalabilidad Futura

### Posibles Mejoras
- [ ] Backend con Firebase/Supabase
- [ ] Sincronización multi-dispositivo
- [ ] Multi-usuario con autenticación
- [ ] Reportes avanzados y gráficos
- [ ] Importación de datos desde Excel/CSV
- [ ] Notificaciones push
- [ ] Modo offline avanzado con sync
- [ ] Más tipos de moneda
- [ ] Calculadora de tasas en tiempo real
- [ ] Backup automático en la nube

---

## 📞 Información de Contacto

**Proyecto:** Pago de Facturas  
**Versión:** 1.0.0+1  
**Framework:** Flutter 3.6+  
**Estado:** Producción

---

## 📜 Licencia

Este proyecto es propietario. Todos los derechos reservados.

---

**Última actualización:** Enero 2025
