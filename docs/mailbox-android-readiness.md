# Conexión de buzones en Android

Estado: desarrollo experimental. Esta integración no está publicada ni habilitada en la compilación normal. No sustituir este estado por «terminado» basándose en pruebas con mocks.

## Alcance acordado

- Android: Google (Gmail y Workspace), Microsoft (Outlook.com, Hotmail, Live y Microsoft 365), y Yahoo Mail.
- iCloud se reserva para la futura versión iOS.
- Se conecta el proveedor que aloja el buzón. La aplicación que el usuario emplee normalmente para leerlo no determina el acceso de AI Scam Shield.
- Los complementos de Gmail quedan como prueba de viabilidad histórica, no como solución principal.

## Implementación de esta rama

Google y Microsoft tienen autorización nativa de lectura independiente de Firebase, RevenueCat y la recuperación de Premium. Google usa AuthorizationClient y `gmail.readonly`. Microsoft usa AppAuth, código de autorización con PKCE S256 y estado aleatorio, y permiso delegado `https://graph.microsoft.com/Mail.Read`. No se piden escritura, envío, borrado, refresh tokens ni acceso sin conexión.

La conexión es de sesión: los tokens se mantienen en memoria y se pierden al cerrar el selector. No se envían a la API de AI Scam Shield. Volver a conectar puede reutilizar la sesión del proveedor, pero no se promete renovación silenciosa.

### Retirada de acceso y ausencia de registro de autorizaciones

El usuario dispone de «Retirar acceso al correo» en la pantalla principal, incluso con la conexión experimental deshabilitada y sin una sesión iniciada. También está disponible en el selector: abrirla desde allí primero elimina el token, la cuenta y los metadatos de la sesión local y cierra el cliente del buzón.

La pantalla dirige a la gestión oficial de Google, Microsoft personal o Microsoft 365. El usuario elige su cuenta y AI Scam Shield y confirma la retirada con el proveedor. Abrir la página o regresar a la app **no** se presenta como revocación confirmada. La app no realiza una consulta posterior ni registra quién concedió o retiró permisos. Las organizaciones pueden requerir intervención de su administrador.

No se incorpora un registro de autorizaciones, cuentas conectadas, fechas de consentimiento o revocación en nuestra API, base de datos, analítica o almacenamiento local. Los tokens de correo solo se usan temporalmente en la memoria del selector; no se piden refresh tokens. La subida de un original utiliza únicamente la sesión propia de nuestra API, sin tokens de Google/Microsoft ni información del consentimiento OAuth. Esto no elimina los registros que Google o Microsoft conservan para gestionar sus propios permisos, ni afecta a los datos existentes de la cuenta Premium.

No se llama automáticamente a `revokeAccess()` de Google: revoca todos los scopes de la aplicación y podría afectar al inicio de sesión existente. El usuario conserva el control en la página del proveedor y la interfaz advierte del efecto de eliminar todas las conexiones. El borrado local de sesión y la retirada del permiso son operaciones diferentes.

El selector lista páginas de metadatos de diez mensajes y obtiene el original únicamente al seleccionarlo. Google devuelve RAW codificado; Microsoft devuelve MIME mediante `/$value`. Se limita el tamaño a 5 MiB, se rechazan redirecciones y la paginación no puede enviar un token a otro dominio. El HTML se trata como datos, nunca como una vista web.

Leer el original en el dispositivo y analizarlo son acciones diferentes. Después de seleccionarlo, ScanPage presenta el aviso existente de envío a nuestra API/IA. Solo al confirmar se envían los bytes, con nombre genérico y la autenticación de la API. No se crea un archivo .eml temporal. La identidad de reintento coincide con la de una importación del mismo original para evitar duplicar consumo tras una respuesta incierta.

Yahoo tiene cliente experimental Android: OAuth de cliente público con PKCE S256 y `openid email mail-r`, perfil oficial HTTPS para identificar el buzón y transporte IMAP TLS a `imap.mail.yahoo.com:993` con XOAUTH2. No solicita contraseñas ni secretos de cliente. `openid/email` se utilizan para identificar la cuenta autorizada; no habilitan por sí mismos lectura del correo.

El transporte usa JavaMail para Android 1.6.8, sin bibliotecas nativas nuevas. Abre INBOX en modo READ_ONLY, lista diez mensajes por página y descarga exclusivamente el MIME del UID seleccionado con PEEK y lectura parcial. UIDVALIDITY evita descargar un mensaje distinto si el buzón se recrea. Conserva los octetos originales, limita a 5 MiB, cierra conexiones al terminar cada operación y no usa SMTP, IDLE ni acceso automático en segundo plano. Los mensajes cuyo tamaño anunciado supera el límite aparecen sin detalles de cabecera y no se descargan. Esta primera implementación de Yahoo cubre la bandeja de entrada; aún no incluye selector de carpetas Spam, Papelera, Enviados u otras.

Yahoo permanece deshabilitado. Requiere aprobación comercial de `mail-r`, aceptar su cliente público/URI, resolver las condiciones de tratamiento en API/IA y completar pruebas reales. No se sustituye el original por un reenvío o texto visible para eludir esas condiciones. La ruta de análisis no se ofrece sin ambos indicadores de aprobación; no se ha enviado ninguna solicitud externa ni accedido a un buzón real.

## Activación y configuración

Todos estos valores son parámetros nuevos de compilación y están desactivados o vacíos por defecto:

- `MAILBOX_CONNECTIONS_ENABLED`: muestra la entrada experimental.
- `MAILBOX_GOOGLE_READY`: habilita Google solamente después de validar configuración, autorización y tratamiento de datos.
- `MAILBOX_MICROSOFT_READY`: habilita Microsoft después de validar registro y retorno OAuth.
- `MAILBOX_MICROSOFT_CLIENT_ID`: identificador público UUID del registro de aplicación. Nunca un secreto.
- `MAILBOX_YAHOO_CLIENT_ID`: identificador público del registro autorizado por Yahoo; no un secreto.
- `MAILBOX_YAHOO_READY`: acceso comercial, registro y retorno OAuth validados.
- `MAILBOX_YAHOO_PROCESSING_APPROVED`: tratamiento previsto con API/IA autorizado. Es independiente del permiso de acceso; ambos son necesarios.

La URI nativa de retorno de Microsoft es `com.jamdesigns.scamshield.mailbox:/oauth2redirect`. El registro debe admitir las cuentas personales y organizativas acordadas. Algunas organizaciones pueden exigir consentimiento de su administrador.

La URI propuesta para Yahoo es `com.jamdesigns.scamshield.mailbox:/yahoo/oauth2redirect`. Debe constar exactamente en el registro aprobado; no se ha comprobado todavía con credenciales reales. La pantalla de retirada de permisos incluye el enlace a seguridad de la cuenta Yahoo y no registra el resultado.

No se han modificado los archivos de firma, las credenciales de despliegue, Firebase o la identidad Premium. Se mantiene la versión de Google Play Services Auth ya utilizada por el plugin existente (21.5.1); AppAuth Android 0.11.1 es una nueva dependencia Java/Kotlin. No se añade una biblioteca nativa .so de OAuth.

## Requisitos externos pendientes

1. Google: habilitación de Gmail API y configuración de consentimiento; `gmail.readonly` es un scope restringido. Nuestra transmisión de contenido o derivados a API/IA requiere tramitar las verificaciones y evaluación de seguridad aplicables. La selección de un solo mensaje en la interfaz no reduce el alcance real del permiso sobre el buzón.
2. Microsoft: registrar el cliente público, su URI exacta y los tipos de cuenta; validar `Mail.Read` delegado. No sustituirlo por `Mail.ReadBasic`, que no permite el cuerpo y adjuntos necesarios.
3. Yahoo: solicitar acceso comercial de correo, validar el cliente público PKCE con `mail-r` y obtener autorización para el tratamiento de datos previsto. No incluir un secreto de cliente en el APK.
4. Proveedor de IA: verificar proyecto, modalidad, uso de datos y retención reales. No se ha comprobado el estado de facturación de producción ni se ha contratado un nuevo plan. El consentimiento del usuario no anula las políticas de los proveedores.
5. Localización y privacidad: las claves del nuevo flujo están incluidas en los 25 idiomas; revisar el nuevo flujo en pantalla y actualizar las políticas y la declaración de seguridad de datos para el acceso al buzón antes de distribuirlo.

## Aceptación imprescindible

Validación local de la incorporación de Yahoo (8 de diciembre de 2026): 34 pruebas Flutter de correo correctas; tres pruebas JVM correctas para conservación de octetos hasta 5 MiB, rechazo de flujo excesivo/vacío y cancelación antes de leer; compilación Kotlin debug correcta; analizador Dart sin incidencias. Son pruebas locales/simuladas y no acreditan el funcionamiento con una cuenta Yahoo ni el retorno OAuth en un teléfono. No se ha generado un AAB ni publicado esta integración.

- Compilar Kotlin, analizar Dart y ejecutar las pruebas de cliente, OAuth simulado, paginación, límites y subida con confirmación.
- En Android real, elegir una cuenta distinta de Premium sin cambiar compras, sesión, historial o datos existentes.
- Verificar cancelar, rechazar permisos, permiso parcial, revocación, expiración y retorno navegador→app. `MainActivity` conserva su `taskAffinity` existente; el retorno debe probarse expresamente.
- Probar Gmail y Microsoft con cuentas de prueba y originales sintéticos, incluyendo HTML oculto y enlaces con destinos distintos. No enviar correos privados como fixtures.
- Comprobar que solo se descargan cuerpos tras seleccionar y que cancelar el aviso de análisis no llama a nuestra API ni consume cuota.
- Validar que desconectar la sesión de correo no ejecuta `GoogleSignIn.signOut`, `revokeAccess`, Firebase sign-out ni cierre de otras sesiones. La revocación global de Google podría afectar también permisos del acceso existente.
- Probar en dispositivos reales la retirada desde los tres portales del proveedor y comprobar que el siguiente acceso requiere autorización o recibe denegación; no asumir revocación inmediata de tokens ya emitidos. Verificar acceso a la pantalla de retirada con la conexión experimental deshabilitada.
- Preparar y verificar un AAB nuevo, firma y compatibilidad de 16 KiB únicamente después de resolver los puntos anteriores. No se ha generado ni subido una nueva versión con esta integración.

## Fuentes

- [Autorización de datos Google en Android](https://developer.android.com/identity/authorization).
- [Scopes de Gmail y clasificación restringida](https://developers.google.com/workspace/gmail/api/auth/scopes).
- [Verificación de scopes restringidos](https://developers.google.com/identity/protocols/oauth2/production-readiness/restricted-scope-verification).
- [Original RAW de Gmail](https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.messages/get).
- [MIME original de Microsoft Graph](https://learn.microsoft.com/en-us/graph/api/message-get?view=graph-rest-1.0).
- [Permisos de Microsoft Graph](https://learn.microsoft.com/en-us/graph/permissions-reference).
- [Acceso de desarrolladores a Yahoo Mail](https://senders.yahooinc.com/developer/developer-access/).
- [OAuth de Yahoo y clientes públicos PKCE](https://developer.yahoo.com/sign-in-with-yahoo/).

Las fuentes acreditan las capacidades documentadas y los requisitos; no acreditan por sí solas la aprobación de AI Scam Shield ni una prueba real de extremo a extremo.

## Validación local — 8 de diciembre de 2026

- Suite completa Flutter: **447 pruebas aprobadas**; las 25 auditorías visuales opcionales siguen omitidas por su configuración habitual.
- `flutter analyze --no-pub`: sin incidencias.
- `:app:compileDebugKotlin`: compilación correcta, incluidos los dos componentes nuevos. El manifiesto fusionado mantiene el receptor AppAuth privado y expone únicamente el receptor que comprueba la URI de retorno.
- Las pruebas nuevas comprueban autorización simulada, cancelación previa, selección sin subida, datos RAW/MIME, paginación, límites y cancelación de descarga, errores sin datos privados y subida de bytes con identidad de reintento equivalente al archivo importado.
- Comparados con los hashes conservados de la versión 12: firma y keystore, Firebase, gradle.properties, AppConfig y los tres archivos privados de entorno permanecen idénticos. El build.gradle de la app incorpora las dependencias de autorización descritas arriba.
- No se ha autorizado un buzón real con los nuevos permisos, configurado el registro Microsoft, obtenido aprobación de Yahoo, generado un AAB ni publicado esta función. La aceptación real y los requisitos externos continúan pendientes.
