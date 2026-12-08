# Preparación de registros de proveedores

Borrador técnico; no se ha enviado ninguna solicitud, aceptado acuerdos nuevos, contratado servicios ni concedido acceso real a buzones.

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
- Gmail API habilitada en el proyecto autorizado. El proyecto Firebase existente es `scam-shield-mvp-e7cd5`; no se ha cambiado su configuración. Confirmar si el registro de correo debe usar ese proyecto o uno separado antes de tramitar consentimiento.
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
- Pendientes: aprobación de acceso, acuerdo de uso/tratamiento y elección de arquitectura. No hay registro aprobado, cliente IMAP ni ruta Yahoo→IA habilitada.

## Cierre antes de publicar

Documentar las respuestas y aprobaciones reales, completar políticas y declaración de seguridad de datos, probar cuentas sintéticas en Android real y generar un AAB nuevo con la firma actual. Mantener todos los flags de disponibilidad desactivados hasta entonces.
