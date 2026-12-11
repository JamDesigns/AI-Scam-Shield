# Estado comprobado — 7 de diciembre de 2026

Esta carpeta contiene una prueba de viabilidad. No es la integración Gmail terminada ni una nueva versión de Android.

## Comprobaciones locales

- `node --test gmail-addon/poc.test.mjs`: 15/15 pruebas correctas.
- Revisión independiente del código: sin lectura al abrir tarjeta, red, persistencia, registros de contenido ni permisos generales sobre el buzón.
- Las pruebas usan dobles de Google; no acreditan que Google autorice `getRawContent()` con el permiso contextual.

## Comprobaciones en Google

- Proyecto nuevo: **AI Scam Shield Gmail - Prueba de acceso**.
- URL: https://script.google.com/home/projects/12YMizn_ZWoRtQF4uHCEvKR3nJpQQURgzoENeKxJXMrIODGK6oU4JAtgY/edit
- Código de prueba cargado y guardado en Drive. El editor reconoce `onGmailMessageOpen`.
- Manifiesto guardado y aceptado después de corregir `runFunction` a `onTriggerFunction`, según el esquema oficial.
- La pantalla **Implementaciones de prueba** reconoce un complemento de Google Workspace para Gmail y ofrece **Instalar**.
- Solo se declaran `gmail.addons.execute` y `gmail.addons.current.message.action`.
- El usuario autorizó expresamente la instalación de esta prueba limitada en `aiscamshield@gmail.com`.
- **Instalar** terminó con el aviso **Complementos instalados** y el botón pasó a **Desinstalar**.
- Todavía no se ha visto ni aceptado la pantalla OAuth dentro de Gmail, ni leído mensajes.
- La revisión automática rechazó abrir la bandeja general de Gmail: podría exponer otros mensajes privados fuera de la prueba autorizada. No se reintentó ni se usaron rutas alternativas.

La copia del código en el editor omite comentarios y compacta dos funciones; conserva el comportamiento del archivo local. La aceptación del editor comprueba sintaxis y manifiesto, no el acceso a Gmail.

## Pendiente antes de implementar el puente

1. Instalación de prueba completada; falta su primera ejecución contextual.
2. Desde Gmail Android, comprobar la pantalla real de permisos, sin ampliarlos.
3. Probar con un correo sintético en Gmail Android y obtener los tres indicadores esperados.
4. Si falla RAW, resolver esa limitación antes de prometer la función o ampliar arquitectura.
5. Si funciona, implementar el emparejamiento, transporte temporal autorizado, apertura Android y análisis con confirmación; validar privacidad/proveedor y distribución del complemento.

No se han cambiado la firma, la configuración, los datos de usuarios ni la versión Android publicada.

## Preparación en la cuenta de desarrollador

El usuario indicó que usa `joseangel.mosquera@gmail.com` en el móvil y rechazó cerrar sesiones. Se conservaron todas las sesiones abiertas.

- El proyecto original se compartió de forma restringida con esa cuenta como **Lector**, con **Notificar a los usuarios** desmarcado. Google confirmó **Acceso cambiado**. No se concedió edición sobre la prueba original.
- En la pestaña donde el usuario inició sesión se abrió el proyecto con el selector de cuenta de Google. Se verificó la cuenta Jose Mosquera y la función Lector.
- Mediante **Hacer una copia** se creó un proyecto independiente: **AI Scam Shield Gmail - Prueba Jose**.
- URL de la copia: https://script.google.com/u/1/home/projects/1AfHaEQVOOBVeVXfJrq2Smucoth2mlyYmcDH2A5aMAfTYkoenDn6-ow9U/edit
- Google muestra **Tu función Propietario** para Jose Mosquera y exactamente los dos ámbitos `gmail.addons.execute` y `gmail.addons.current.message.action`.
- El usuario autorizó expresamente instalar esta prueba en su cuenta de desarrollador.
- La instalación terminó con **Complementos instalados** y el botón pasó a **Desinstalar**.
- Falta la primera ejecución en Gmail Android y la pantalla real de consentimiento contextual. Todavía no hay resultados RAW reales.

No se ha abierto su bandeja ni leído mensajes. Crear la copia y verificar su configuración no demuestra que RAW esté autorizado en una ejecución contextual real.
