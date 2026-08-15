# Lanzamiento — checklist

Estado de FitNow para salir a producción, qué quedó hecho en el código y qué hay
que cargar a mano en las consolas de Apple y Google.

---

## Los dos planes

| | **FitNow** (gratis) | **FitNow+** |
|---|---|---|
| Gimnasios, entrenadores y clubes | ✅ | ✅ |
| Inscripciones, pagos y check-in | ✅ | ✅ |
| Ofertas, zonas peligrosas, XP y logros | ✅ | ✅ |
| Running | hasta **2 km** por salida | sin límite |
| Coach IA | — | ✅ |
| Análisis de corrida con IA | — | ✅ |
| Rutinas de gimnasio con IA | — | ✅ |
| Corrección de técnica | — | ✅ |
| Planes de entrenamiento con IA | — | ✅ |

El tope de 2 km existe para que se pueda probar el módulo de running de verdad
antes de pagar. Se cambia desde el backend con `FREE_RUN_LIMIT_M`, sin sacar
una versión nueva de la app.

**Dónde se aplica el tope**

1. Al generar rutas — el planner ni siquiera deja elegir más de 2 km.
2. Durante la corrida — al llegar al tope se corta y se guarda hasta ahí.
3. Al cerrar la corrida — la distancia que declara el cliente se recorta.

Los tres son del lado del servidor. Una app modificada no puede guardar corridas
largas gratis.

---

## Hecho en el código

### App (fitnow-ios)

- [x] `EntitlementsService` — el plan lo resuelve el backend; la app nunca decide sola.
- [x] Paywall con la comparativa de los dos planes, precio, duración del período,
      aviso de renovación automática y links a términos y privacidad (guideline 3.1.2).
- [x] Candado en Coach IA, Form Check, rutinas de gym y planes de entrenamiento.
      Lo ya generado se sigue viendo: el candado es sobre generar cosas nuevas.
- [x] Slider del planner limitado al plan, con upsell.
- [x] Corte de la corrida al llegar al tope, con resumen y oferta de FitNow+.
- [x] La compra se valida contra Apple en el backend antes de habilitar nada.
- [x] Restaurar compras vuelve a canjear las transacciones contra el backend.
- [x] `PrivacyInfo.xcprivacy` — obligatorio desde mayo de 2024.
- [x] Borrado de cuenta desde Perfil (guideline 5.1.1(v)).
- [x] Términos de uso y política de privacidad dentro de la app.
- [x] Categoría de App Store: `public.app-category.healthcare-fitness`.
- [x] Bundle id unificado entre el target, el deep link y el backend.
- [x] Tests del contrato con el backend: entitlement, catálogo de planes, claves
      del 402 y bloque de límite de la telemetría.

### Backend (fitnow-api)

- [x] Tabla `subscriptions` con soporte Apple y Google.
- [x] Validación real del comprobante de StoreKit 2: cadena `x5c` verificada y
      fijada contra la Apple Root CA - G3.
- [x] Validación de Play Billing contra la Play Developer API.
- [x] Webhooks de renovación, baja y reembolso, idempotentes por id.
- [x] `402 PREMIUM_REQUIRED` con la función bloqueada, para abrir el paywall.
- [x] `DELETE /api/account/me`.

---

## Falta hacer a mano

### 1. Variables de entorno del backend

```bash
APPLE_BUNDLE_ID=com.manuelcosovschi.FitNow   # el del target de Xcode
APPLE_ROOT_CA_G3=<PEM>                       # apple.com/certificateauthority
FREE_RUN_LIMIT_M=2000
ALLOW_UNVERIFIED_RECEIPTS=false
```

⚠️ **`APPLE_ROOT_CA_G3` es obligatoria en producción.** Sin ella el backend
rechaza todos los canjes de compra: es a propósito, porque sin el certificado
raíz no se puede probar que el comprobante lo firmó Apple.

⚠️ **`APPLE_BUNDLE_ID` tiene que ser idéntico al `PRODUCT_BUNDLE_IDENTIFIER`
del target.** Ya está unificado en `com.manuelcosovschi.FitNow` — el deep link
y `APNS_BUNDLE_ID` decían `com.fitnow.app`, lo que además rompía los envíos de
push. Si algún día se cambia el bundle id del target, hay que actualizar los
tres lugares a la vez.

### 2. App Store Connect

- [ ] Crear la app con el bundle id definitivo.
- [ ] Crear el grupo de suscripciones **FitNow Plus** con los dos productos:
      - `com.fitnow.plus.monthly` — 1 mes
      - `com.fitnow.plus.annual` — 1 año (≈30 % de ahorro)
      Los identificadores tienen que coincidir con `FNProductID` en
      `StoreKitService.swift` y con `PREMIUM_PRODUCT_IDS` en `src/config/plans.js`.
- [ ] Cargar nombre, descripción y captura de la suscripción (los pide App Review).
- [ ] Configurar **App Store Server Notifications v2** apuntando a
      `POST https://<API>/api/subscriptions/apple/notifications`.
- [ ] URLs de la ficha: soporte, marketing, política de privacidad y EULA.
      Los textos ya están en la app (`LegalView.swift`) — hay que publicarlos
      también en una URL, porque App Store Connect los pide como link.
- [ ] Completar el cuestionario de privacidad. Tiene que coincidir con
      `PrivacyInfo.xcprivacy`: cuenta, ubicación precisa, salud, contenido del
      usuario, compras, diagnóstico e identificador de dispositivo (este último
      solo si el usuario acepta el pedido de seguimiento).
- [ ] Declaración de uso de cifrado (usa solo HTTPS estándar → exento).
- [ ] Cuenta de demo para App Review, con FitNow+ activo, y una nota explicando
      que el plan gratis corre hasta 2 km a propósito.
- [ ] Capturas: 6.9" y 6.5" como mínimo.

### 3. Probar las compras en el simulador

El archivo `FitNow/FitNow.storekit` tiene los dos productos ya definidos, pero
no está enganchado a ningún scheme (los schemes de este proyecto no están
versionados). Para probar comprar sin subir nada a App Store Connect:

**Product → Scheme → Edit Scheme → Run → Options → StoreKit Configuration →
`FitNow.storekit`**

Con eso StoreKit responde local y el flujo completo —comprar, canjear contra el
backend, restaurar— se puede ejercitar en el simulador. Ojo: los comprobantes
de la configuración local no los firma Apple, así que el backend los va a
marcar como `unverified`; funciona porque fuera de producción eso se acepta a
propósito.

### 4. Antes de subir el binario

- [ ] Subir `MARKETING_VERSION` y `CURRENT_PROJECT_VERSION` (hoy 1.0 / 1).
- [ ] Probar la compra en sandbox de punta a punta: comprar → verificar que el
      backend la acepta → cerrar sesión → volver a entrar → restaurar.
- [ ] Probar el tope: correr más de 2 km en el plan gratis y verificar que la
      corrida se guarda cortada en 2 km.
- [ ] Probar el borrado de cuenta.

### 5. Play Store

**No hay app Android todavía.** Los repos son `fitnow-api`, `fitnow-ios` y
`fitnow-web`; `fitnow_app` está vacío. El backend ya quedó listo para cuando
exista un cliente Android:

- `POST /api/subscriptions/google/verify` valida contra la Play Developer API.
- `POST /api/subscriptions/google/notifications` recibe las RTDN por Pub/Sub.
- La tabla `subscriptions` ya distingue plataforma, así que una misma cuenta de
  FitNow puede tener premium comprado en cualquiera de las dos tiendas.

Para activarlo cuando haya app Android:

```bash
GOOGLE_PLAY_SERVICE_ACCOUNT_JSON=<JSON o base64>
GOOGLE_PLAY_PACKAGE_NAME=com.fitnow.app
```

La service account necesita permiso *View financial data* sobre la app, y hay
que crear el tópico de Pub/Sub con la suscripción push apuntando al webhook.
