# Preparación de registros de proveedores

Borrador y registro de preparación. Con autorización expresa del titular se habilitó Gmail API y se declaró `gmail.readonly`; siguen pendientes la aprobación del permiso y la prueba real de buzón. No se ha contratado un servicio de pago ni concedido al agente acceso a correos reales.

## Datos comunes

- Aplicación: AI Scam Shield, Android, `com.jamdesigns.scamshield`.
- Desarrollador indicado en la ficha: Jam Designs / JamDesigns. Confirmar la razón social que debe figurar en cada solicitud.
- Finalidad: detección de posibles estafas mediante análisis de un correo original elegido explícitamente. Sin lectura automática en segundo plano, envío, modificación ni eliminación de mensajes.
- Flujo: explicar permiso de lectura del buzón → autorización oficial → listar metadatos → descargar un original a RAM → pedir confirmación separada antes de enviarlo al análisis.
- Tokens de correo: solo RAM durante la sesión del selector; no enviados al backend ni incluidos en registros, URLs, historial o analíticas.
- Datos enviados al análisis: original del mensaje seleccionado, hasta 5 MiB. El tratamiento actual en servidor extrae evidencia acotada para inferencia externa; no afirmar «solo local», «cero retención» ni elegibilidad automática.
- Política pública actual: https://jamdesigns.github.io/AI-Scam-Shield/legal/privacy-policy.es.html . Debe actualizarse para este nuevo acceso antes de solicitar aprobación o activarlo.
- Borrado de cuenta: https://jamdesigns.github.io/AI-Scam-Shield/delete-account.html . Comprobar la declaración de tratamiento de datos del buzón en el proceso final.

## Google

- Cliente Android vinculado al paquete y certificado de firma de Google Play. No sustituir el certificado existente ni confundirlo con la clave de subida.
- Gmail API debe habilitarse en el proyecto autorizado. El proyecto Firebase existente es `scam-shield-mvp-e7cd5`; no se ha cambiado su configuración. La revisión de consola del 8 de diciembre mostró el botón **Habilitar**, no una API ya habilitada.
- Scope solicitado: `https://www.googleapis.com/auth/gmail.readonly`. No solicitar `mail.google.com`, `gmail.modify`, envío o borrado.
- Justificación propuesta: detección antiphishing iniciada por el usuario sobre el original del mensaje; se necesitan cabeceras, cuerpo MIME/HTML y destinos reales de enlaces. Metadatos o texto compartido no bastan.
- Declarar el acceso real al buzón, aunque la interfaz solo descargue el original seleccionado.
- Preparar demostración de consentimiento, selector, cancelación, análisis, alcance parcial y eliminación de datos. Registrar las verificaciones y evaluación de seguridad requeridas para transmitir datos restringidos al servidor o a IA.
- Pendientes: verificación del uso permitido y del proveedor/proyecto de IA, modalidad y retención; formularios finales y autorización del titular para enviarlos.

## Microsoft

- Crear o identificar registro de aplicación admitiendo cuentas personales Microsoft y cuentas organizativas Microsoft 365.
- Cliente público nativo; no generar ni incrustar un secreto.
- Identificador público UUID → `MAILBOX_MICROSOFT_CLIENT_ID`.
- URI exacta: `com.jamdesigns.scamshield.mailbox:/oauth2redirect`, como redirección de aplicación móvil/escritorio adecuada al registro.
- Autorización mediante navegador del sistema y código con PKCE S256, endpoints `common` de Microsoft Identity v2.
- Scope delegado: `https://graph.microsoft.com/Mail.Read`. Sin permisos de aplicación sobre todos los buzones, `Mail.Send`, `Mail.ReadWrite`, `User.Read` ni acceso offline en esta implementación.
- Algunas organizaciones requieren aprobación del administrador; no prometer acceso a todos los tenants.
- Pendientes: cuenta/tenant con derechos para registrar, registro y configuración real, pruebas de retorno OAuth y consentimiento.

## Yahoo

- Solicitar acceso comercial de correo. Iniciar sesión con Yahoo (`openid/email`) no habilita lectura del buzón.
- Solicitar solamente `mail-r`, acceso IMAP OAuth2 y configuración de cliente público con PKCE si se acepta para la aplicación.
- Pregunta contractual imprescindible antes de habilitar: ¿permite Yahoo que los originales elegidos o evidencia derivada se procesen en nuestra infraestructura y se transmitan al proveedor de inferencia externo descrito?
- La política publicada restringe compartir datos con terceros incluso para funciones visibles al usuario. No presentar el consentimiento del usuario como sustituto de la autorización de Yahoo.
- Si no se autoriza el tratamiento externo, definir análisis propio local y comprobar su calidad antes de ofrecer compatibilidad. No hay tal implementación en esta rama.
- Cliente experimental preparado: OAuth público PKCE, `openid email mail-r`, consulta del perfil oficial y lectura IMAP XOAUTH2 de INBOX en Android. Sin cliente secreto, contraseñas, SMTP, IDLE, refresh solicitado ni registro persistente de permisos. Límites y estado real en `mailbox-android-readiness.md`.
- Pendientes: registro aprobado, condiciones de tratamiento y prueba real. La ruta Yahoo→IA sigue deshabilitada; la implementación no equivale a aprobación comercial.

### Solicitud de acceso Yahoo — enviada, pendiente de revisión

Avance del registro (8 de diciembre de 2026): el titular inició sesión con su cuenta Yahoo y autorizó expresamente crear la aplicación aceptando las condiciones de Yahoo Developer API. Yahoo mostró el registro **AI Scam Shield**, App ID `0cso8w0e`, cliente **Public Client**, OpenID Connect + **Email**, sin Profile, y retorno `com.jamdesigns.scamshield.mailbox:/yahoo/oauth2redirect`. No se solicitó ni almacenó un secreto de cliente. Esto registra la aplicación; **no** aprueba `mail-r` ni el tratamiento de correo con API/IA.

El formulario comercial está vinculado a ese App ID. Contacto de revisión: `aiscamshield@gmail.com`; cuenta administradora: la cuenta Yahoo indicada por el titular. El titular confirmó que no dispone de acuerdo comercial ni auditoría externa. En cumplimiento normativo se indicó **Other**, explicando que la integración sigue deshabilitada y que no se acredita una evaluación jurídica/de seguridad específica ya completada. Se declara expresamente el tratamiento propuesto mediante backend en Render y Google Gemini y se pide aclaración de elegibilidad.

El 8 de diciembre de 2026 el titular completó manualmente el CAPTCHA y devolvió el control. Se envió una única solicitud mediante **Submit**. Yahoo mostró **Your request has been submitted!** en la confirmación del formulario oficial. La solicitud está recibida para revisión; **esto no es aprobación de `mail-r`, de condiciones comerciales ni del procesamiento API/IA**. La pantalla no mostró número de expediente ni plazo de respuesta. No se envió un correo adicional ni se habilitó la integración.

Contacto de soporte y notificaciones: **aiscamshield@gmail.com**, según instrucción del titular. No usar su buzón personal como cuenta compartida de los usuarios.

Application: AI Scam Shield, Android package `com.jamdesigns.scamshield`, developer Jam Designs. Public website and legal documents: `https://jamdesigns.github.io/AI-Scam-Shield/`. Contact: `aiscamshield@gmail.com`.

We request commercial read-only Yahoo Mail access (`mail-r`) for an Android public OAuth client using authorization code with PKCE S256, no embedded client secret, and callback `com.jamdesigns.scamshield.mailbox:/yahoo/oauth2redirect`. `openid email` identifies the individual consenting account through the official userinfo endpoint. Each user authorizes their own account; there is no shared developer mailbox grant.

The user explicitly connects, views a bounded inbox metadata page and selects one message. The app obtains the selected MIME original through IMAP TLS/XOAUTH2 in READ_ONLY mode, without marking it read, sending, modifying or deleting mail. The original is limited to 5 MiB. Mailbox tokens and identifiers remain in the selector session; our server receives no OAuth token or permission registry. Users can open Yahoo Account Security from the app to withdraw consent directly. We do not record who granted or withdrew access.

Before enabling analysis, please confirm whether the following proposed processing is permitted and specify the required contractual and security conditions: after a separate user confirmation, the selected original would be sent to our analysis service, which extracts bounded evidence for external model inference. The model cannot access Yahoo, invoke mailbox tools or train on the message through our application. This route remains disabled pending Yahoo approval and verification of the inference provider's applicable terms and retention. We do not claim that user consent overrides Yahoo's data-transfer restrictions.

Please confirm public-client PKCE eligibility, accepted redirect URI format, read-only IMAP scope requirements, userinfo scopes, expected client ID for the IMAP ID command, withdrawal guidance, review evidence and any commercial terms. We have not enabled Yahoo mailbox access for production users.

## Cierre antes de publicar

Documentar las respuestas y aprobaciones reales, completar políticas y declaración de seguridad de datos, probar cuentas sintéticas en Android real y generar un AAB nuevo con la firma actual. Mantener todos los flags de disponibilidad desactivados hasta entonces.

## Revisión de consola y requisitos nuevos — 8 de diciembre de 2026

Se revisó el proyecto con `joseangel.mosquera@gmail.com`, conservando las sesiones existentes:

- Google Auth Platform mantiene **En producción**, usuarios externos. No se cambió al modo de pruebas.
- Las tablas de scopes no sensibles, sensibles y restringidos están vacías. No se añadió `gmail.readonly` ni se concedió acceso real a correo.
- La marca tiene el nombre AI Scam Shield y el contacto de asistencia existente, pero los campos de homepage, privacidad, términos y contacto del desarrollador están sin completar. Solo figura el dominio automático de Firebase como autorizado.
- Habilitar la API requiere confirmar sus condiciones en el momento de la acción. No se ha pulsado **Habilitar**, aceptado condiciones nuevas ni cambiado facturación, Scaled Tier o cuotas.
- El usuario confirmó que **no dispone de dominio propio**. La guía específica de verificación OAuth exige una propiedad de dominio mediante DNS; no se considera suficiente verificar únicamente el prefijo del proyecto de GitHub Pages mediante un archivo HTML. No se ha encontrado una excepción oficial que equipare el dominio automático Firebase a la verificación de la homepage.
- El portal Microsoft Entra está preparado en el navegador integrado, pero requiere iniciar sesión. No se ha creado un registro, un tenant, un secreto ni una suscripción.

Google publicó nuevas condiciones de Workspace: Standard es el nivel gratuito predeterminado; Scaled exige adhesión y facturación. Los cargos de Scaled empiezan el 1 de abril de 2027. El Workspace AI Tools Addendum entra en vigor el 1 de febrero de 2027. Nuestro flujo es determinista y el modelo no maneja las API, pero no se ha encontrado una excepción oficial que resuelva la clasificación contractual de esta arquitectura. No afirmar que toda inferencia requiere MCP ni que REST esté aprobado indefinidamente para este caso.

Fuentes oficiales:

- [Verificación de dominio OAuth](https://support.google.com/cloud/answer/13804266?hl=en).
- [Requisitos de homepage](https://support.google.com/cloud/answer/13807376?hl=en).
- [Niveles y cuotas de Workspace](https://developers.google.com/workspace/guides/quota-usage-tiers).
- [Workspace AI Tools Addendum](https://workspace.google.com/terms/ai-tools/).
- [Notas de versión de Gmail](https://developers.google.com/workspace/gmail/release-notes).

## Consulta técnica preparada para Google — no enviada

AI Scam Shield is an Android security-analysis app. A user explicitly authorizes read-only Gmail access, views a bounded metadata list, selects one message, and confirms a separate analysis. Deterministic application code downloads that selected original through Gmail REST. The model receives only bounded extracted evidence through our service; it cannot choose, invoke or access Gmail API operations. Mailbox tokens remain in the Android selector session and are not sent to our backend. Our existing OAuth/Firebase login also supports Premium account recovery.

Please clarify:

1. After 1 February 2027, may this user-driven architecture continue to use Gmail REST, or does the AI Tools Addendum classify it as an AI-powered agent or similar access tool requiring MCP/gwscli?
2. If a separate OAuth client is required, how should an Android app preserve its existing package, signing identity and Firebase/Premium sign-in while isolating this permission?
3. If MCP is required, what supported route preserves the full selected MIME original, given the documented RAW limitations for messages with attachments or non-body parts?
4. Can this Android app satisfy OAuth homepage/domain verification using its project-owned Firebase Hosting domain or GitHub Pages project site? If so, which ownership evidence or exception process is accepted when the developer has no separately DNS-controlled domain?

Esta consulta es un borrador para revisión y autorización del titular. No se ha enviado por correo ni mediante un formulario de soporte.

## Avance con las URLs existentes de GitHub

El usuario indicó conservar GitHub como origen de los documentos y autorizó guardar la ficha y añadir `jamdesigns.github.io` a los dominios autorizados. Google validó el formulario, confirmó **Se guardaron los cambios de marca** y habilitó **Verificar la marca**. Se inició esa comprobación automática; el resultado todavía no se ha observado.

URLs guardadas:

- Homepage: https://jamdesigns.github.io/AI-Scam-Shield/
- Privacidad: https://jamdesigns.github.io/AI-Scam-Shield/legal/privacy-policy.en.html
- Términos: https://jamdesigns.github.io/AI-Scam-Shield/legal/terms-of-service.en.html

Se mantuvieron el dominio de Firebase y el modo de producción existentes. No se considera que guardar la ficha equivalga a verificar su dominio o a aprobar el scope de Gmail. No se ha comprado un dominio ni migrado el alojamiento. El selector `gmail.readonly` y la activación de Gmail API están preparados, pendientes de la confirmación específica del titular.

La portada con una descripción de producto y el estado experimental de la conexión está preparada en el generador y la rama de trabajo. Los enlaces legales y de borrado existentes se conservan; aún no se ha publicado esa actualización de portada en main.

## Último estado comprobado: API y propiedad de GitHub

- El usuario autorizó habilitar Gmail API, aceptar las condiciones de activación y guardar únicamente `gmail.readonly`, manteniendo el nivel predeterminado y sin contratar Scaled ni modificar la facturación.
- Gmail API muestra **Inhabilitar API**, confirmando que está habilitada.
- Google confirmó **Se guardaron los cambios de acceso a los datos**. La única fila restringida añadida es `gmail.readonly`, todavía **no verificada**. Se declaró el caso **Informes y supervisión de correo electrónico** y una justificación que explica selección humana, MIME, evidencia acotada, inferencia sin herramientas Gmail y tokens solo en la sesión Android.
- La URL del vídeo de demostración continúa vacía. No se ha enviado una solicitud completa de verificación del permiso ni se ha habilitado la función en producción.
- La comprobación de marca detectó un único problema visible: la homepage de GitHub no constaba registrada a nombre de la cuenta del proyecto. Indicó acreditar propiedad y esperar **24 horas** antes de reintentar.
- El usuario autorizó publicar la prueba HTML y acreditar la propiedad de **https://jamdesigns.github.io/AI-Scam-Shield/** con `joseangel.mosquera@gmail.com`.
- Se publicó solamente `docs/google557072864f7c5553.html` en main, commit `0bccfe64b2946ad821c67b72dfaf713dc20a551d`. GitHub Pages terminó su despliegue correctamente y la URL pública respondió HTTP 200 con el contenido exacto solicitado por Google.
- Search Console confirmó **Propiedad verificada**, método **Archivo HTML**. El archivo debe conservarse para mantener esa acreditación.
- Esta es una propiedad de **prefijo de URL** del proyecto de GitHub, no una propiedad DNS de todo el dominio. No se declara resuelta la revisión de marca OAuth: falta que sus sistemas reconozcan la acreditación, o una revisión adicional si este método resulta insuficiente. No se ha reintentado antes del intervalo indicado ni se ha comprado un dominio.
- La copia local de la rama de trabajo incorporó el archivo de main mediante merge; la firma, clientes existentes y código de producción no se modificaron con esa publicación.
