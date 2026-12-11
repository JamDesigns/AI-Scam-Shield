# Prueba aislada del original de UN mensaje en Gmail

**Prueba histórica, no solución principal del producto.** Se conserva como evidencia técnica, pero el alcance acordado exige conectar Google, Microsoft y Yahoo desde Android con independencia de la aplicación lectora. El trabajo activo y sus requisitos externos están en [mailbox-android-readiness.md](../docs/mailbox-android-readiness.md). No se ha demostrado una lectura RAW real mediante este complemento.

Este proyecto comprueba si un complemento de Gmail puede obtener el original del mensaje abierto usando únicamente el permiso contextual `gmail.addons.current.message.action`. No conecta con AI Scam Shield, no analiza el correo y no publica ni despliega nada por sí mismo.

El manifest declara dos permisos no sensibles: `gmail.addons.execute` para ejecutar el complemento y `gmail.addons.current.message.action` para leer el mensaje abierto tras una acción explícita. No declara permisos `readonly`, `metadata`, de lectura del buzón, de identidad, de almacenamiento ni de red.

El trigger contextual usa `addOns.gmail.contextualTriggers[].onTriggerFunction`, como exige el [esquema oficial de Gmail ContextualTrigger](https://developers.google.com/apps-script/manifest/gmail-addons#contextualtrigger). El campo `runFunction` corresponde a otros tipos de trigger y acciones; Google lo rechaza en este objeto.

## Qué hace

Al abrir el complemento, `onGmailMessageOpen` construye una tarjeta estática sin consultar Gmail. Solo al pulsar **Probar RAW del mensaje abierto**, el callback:

1. Activa el token temporal `event.gmail.accessToken` con `GmailApp.setCurrentMessageAccessToken`.
2. Usa exclusivamente `event.gmail.messageId`; no acepta identificadores de parámetros, formularios o enlaces.
3. Llama a `getRawContent()` sobre ese mensaje.
4. Muestra únicamente `byteCount`, `hasMime` y `hasHTML`.

No devuelve asunto, remitente, cuerpo, cabeceras, identificadores ni tokens. No escribe registros ni datos en Properties, Cache, Drive o servicios externos. La imagen estática del manifest es un recurso público de Google; no incluye datos del mensaje.

El tamaño representa los bytes UTF-8 de la cadena devuelta por `getRawContent()`, con límite de 5 MiB. `hasMime` y `hasHTML` son indicadores de cabeceras, no una validación MIME ni un análisis de seguridad. La prueba no acredita fidelidad binaria de cuerpos con codificaciones heredadas de 8 bits. No emite un veredicto de riesgo.

## Pruebas locales

Desde la raíz del repositorio:

```powershell
node --test gmail-addon/poc.test.mjs
```

No requiere instalar paquetes. Las fixtures de `fixtures/` son completamente sintéticas y usan dominios reservados `.invalid`. El entorno Node simula Gmail y CardService: comprueba la ausencia de lecturas al abrir la tarjeta, el orden de activación del token, el identificador de contexto, los límites y los errores sin filtraciones. Las capacidades de búsqueda, listado, persistencia, red y obtención de tokens generales se bloquean en los mocks.

Estos tests no demuestran que los servidores de Google permitan RAW con el permiso contextual. Esa es precisamente la comprobación manual pendiente.

## Preparar la ejecución manual en Apps Script

1. Usar un proyecto Apps Script nuevo o vacío. No reutilizar un proyecto que ya tenga permisos amplios de Gmail concedidos: podría producir un falso positivo.
2. Copiar `Code.gs` en el editor de Apps Script.
3. En **Configuración del proyecto**, activar la visualización del archivo `appsscript.json`. Sustituir su contenido por el archivo de este directorio.
4. Revisar **Descripción general → Permisos de OAuth del proyecto**. Deben aparecer exactamente los dos permisos del manifest. Si aparecen permisos de lectura general del buzón o `mail.google.com`, detener la prueba.
5. Crear una implementación de prueba de tipo **Complemento de Google Workspace** mediante **Implementar → Implementaciones de prueba → Instalar**. No publicarlo en Marketplace y no habilitar servicios Gmail avanzados.
6. Usar la cuenta propietaria para esta primera comprobación. Si Google pide configurar el consentimiento, añadir solo esa cuenta de prueba y mantener los permisos exactos. No añadir scopes para resolver errores.
7. Autorizar únicamente los permisos esperados. Si la pantalla solicita leer o modificar todo el buzón, detenerse y revisar el proyecto.

La documentación de Apps Script exige acceso de editor y mismo dominio para otros testers de complementos no publicados. Los testers externos de Google Play no obtienen acceso automáticamente a este complemento. Su distribución pública requiere la revisión de Marketplace.

## Comprobar el flujo en Gmail Android

Con el complemento de prueba instalado en la misma cuenta:

1. Preparar manualmente un correo HTML sintético en esa cuenta, sin datos reales. Las fixtures locales sirven de referencia, no se envían automáticamente.
2. Abrir ese correo en la aplicación Gmail para Android. Los iconos de complementos instalados aparecen al pie del mensaje; abrir **AI Scam Shield RAW PoC**.
3. Confirmar que aparece la tarjeta inicial sin resultados. Abrir otro mensaje no debe ejecutar la prueba.
4. Pulsar **Probar RAW del mensaje abierto**. Para un correo MIME HTML se espera `byteCount > 0`, `hasMime: true` y `hasHTML: true`.
5. Repetir con un correo sintético de texto sin formato. Se espera `hasHTML: false`.
6. Compartir únicamente los tres resultados y el hecho de que los permisos eran los exactos. No copiar registros, contenido, identificadores ni tokens.

La instalación de prueba se prepara en Apps Script; el uso cotidiano que se comprueba ocurre dentro de Gmail Android y no exporta el mensaje a un ordenador. La disponibilidad del complemento en la versión concreta de Gmail/Android también forma parte de la comprobación manual.

## Errores fijos y criterio de parada

| Código | Significado y siguiente paso |
| --- | --- |
| `NO_GMAIL_CONTEXT` | No hay contexto válido del mensaje abierto. Abrir el complemento desde un correo y pulsar el botón. Ejecutar el callback directamente desde el editor no proporciona ese contexto. |
| `RAW_READ_FAILED` | Google rechazó la lectura o falló el servicio. No muestra el detalle porque podría contener datos del mensaje. Detenerse y revisar la viabilidad del permiso mínimo. |
| `RAW_UNAVAILABLE` | El servicio no devolvió una cadena RAW no vacía. No sustituirla silenciosamente por texto visible ni por otro formato. |
| `RAW_TOO_LARGE` | El original supera el límite local de 5 MiB. Probar con un correo sintético pequeño. |

No existe fallback a `gmail.readonly`, a `mail.google.com`, al hilo completo ni a tokens generales. Un resultado negativo bloquea cualquier promesa de obtener el original con este permiso; no autoriza ampliar permisos.

## Qué está documentado y qué sigue sin demostrarse

Google documenta acceso temporal al contenido del mensaje abierto tras interacción con `current.message.action`. El permiso `current.message.readonly` es más amplio: también puede alcanzar otros mensajes del hilo. Ambos corresponden a complementos de Gmail, no a un selector de correo para una aplicación Android independiente. [Permisos del complemento](https://developers.google.com/workspace/add-ons/concepts/workspace-scopes), [clasificación de scopes](https://developers.google.com/workspace/gmail/api/auth/scopes).

El token de evento y el identificador del mensaje actual están definidos por Google, y los complementos contextuales funcionan dentro de Gmail móvil. [Objeto de evento](https://developers.google.com/workspace/add-ons/concepts/event-objects#gmail_event_object), [uso de complementos en móvil](https://developers.google.com/workspace/add-ons/guides/using-addons#on_mobile_gmail_only).

`getRawContent()` está documentado como equivalente a mostrar el original. Su referencia enumera permisos generales; no demuestra de forma explícita que esta llamada concreta funcione con `current.message.action`. Por eso necesitamos la prueba real antes de construir el puente. [GmailMessage.getRawContent](https://developers.google.com/apps-script/reference/gmail/gmail-message#getRawContent()).

Una integración Android independiente que use `gmail.readonly` concedería lectura general, aunque nuestra interfaz solo descargase un mensaje. El scope es restringido; enviar los datos a nuestro servidor o al proveedor de IA puede exigir evaluación de seguridad. Esa alternativa no cumple la condición de permiso limitado a un solo mensaje. [Verificación de scopes restringidos](https://developers.google.com/identity/protocols/oauth2/production-readiness/restricted-scope-verification).

## Siguiente decisión si la prueba funciona

Para conservar la vista previa y el análisis en Android, el siguiente trabajo sería un puente explícitamente autorizado: emparejar el complemento con una sesión de dispositivo, subir un original acotado a almacenamiento temporal con caducidad, abrir Android mediante un enlace HTTPS verificado y exigir confirmación antes de analizar. Un código de enlace por sí solo nunca debe permitir recuperar un correo; hay que validar sesión, dispositivo y emparejamiento, con consumo atómico y protección frente a repeticiones. No debe viajar ningún token Gmail al backend.

La alternativa de mostrar el resultado directamente en una tarjeta Gmail evita transferir el original a Android, pero los complementos Apps Script tienen un límite de ejecución de 30 segundos. El análisis actual puede tardar hasta 90 segundos: requeriría trabajo asíncrono y consulta posterior, además del emparejamiento para atribuir cuotas. No se debe llamar al análisis actual de forma síncrona y asumir que cabe en ese plazo. [Límites de Apps Script](https://developers.google.com/apps-script/guides/services/quotas#current_limitations).

Antes de ofrecerlo a testers externos hay que completar publicación/revisión de Marketplace y validar instalación y uso reales en Android. Esto es independiente de la prueba cerrada y del acceso a producción en Google Play. [Pruebas de complementos](https://developers.google.com/workspace/add-ons/how-tos/testing-workspace-addons), [revisión de Marketplace](https://developers.google.com/workspace/marketplace/about-app-review).
