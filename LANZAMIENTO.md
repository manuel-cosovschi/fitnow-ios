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
- [x] Pantalla "Cómo cobrás" en el panel del proveedor, con la conexión de
      MercadoPago y la distinción entre lo cobrado y lo que queda por retirar.

### Backend (fitnow-api)

- [x] Tabla `subscriptions` con soporte Apple y Google.
- [x] Validación real del comprobante de StoreKit 2: cadena `x5c` verificada y
      fijada contra la Apple Root CA - G3, que viene incluida en el repo.
- [x] Validación de Play Billing contra la Play Developer API.
- [x] Webhooks de renovación, baja y reembolso, idempotentes por id.
- [x] `402 PREMIUM_REQUIRED` con la función bloqueada, para abrir el paywall.
- [x] `DELETE /api/account/me`.
- [x] Cobro directo al proveedor con split de MercadoPago, con el circuito de
      saldo + CBU como respaldo para el que no conectó su cuenta.

---

## Falta hacer a mano

### 1. Qué necesita una clave para funcionar de verdad

El backend arranca y responde con solo `DATABASE_URL` y `JWT_SECRET`. Pero varias
integraciones degradan en silencio si les falta su clave, y una de ellas es
justamente la función que se cobra.

| Clave | Sin ella | ¿Bloquea el lanzamiento? |
|---|---|---|
| `OPENAI_API_KEY` | **El Coach IA, el análisis de corrida y los planes responden en modo stub**: texto armado, no IA real. Las respuestas traen `ai_mode: 'stub'`. | **Sí.** Es lo que se cobra en FitNow+. |
| `STRIPE_SECRET_KEY` · `MERCADOPAGO_ACCESS_TOKEN` | No se pueden pagar las inscripciones a actividades. | **Sí**, es el corazón del plan gratis. |
| `MERCADOPAGO_CLIENT_ID` · `MERCADOPAGO_CLIENT_SECRET` | Los proveedores no pueden conectar su cuenta: **todo lo que se cobre entra a la cuenta de FitNow** y hay que liquidarlo a mano por CBU. | No técnicamente, pero es el problema que resuelve el cobro directo. |
| `APNS_KEY_ID` · `APNS_TEAM_ID` · `APNS_AUTH_KEY` | No salen las notificaciones push. | No, pero la app las promete. |
| `SMTP_*` | El link de recuperar contraseña se escribe en el log en vez de mandarse por mail. | No, pero deja gente afuera de su cuenta. |
| `OSRM_BASE` | Usa el servidor demo público de OSRM: sin SLA y con límite de uso. Las rutas se van a cortar con tráfico real. | No para salir, sí para escalar. |
| `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | No se validan compras de Android. | No: no hay app Android todavía. |

Además, específicas de las suscripciones:

```bash
APPLE_BUNDLE_ID=com.manuelcosovschi.FitNow   # el del target de Xcode
FREE_RUN_LIMIT_M=2000
ALLOW_UNVERIFIED_RECEIPTS=false
```

✅ **La raíz de Apple no hace falta configurarla.** Viene en el repo
(`src/certs/AppleRootCA-G3.pem`): un certificado raíz es público —solo tiene la
clave pública— así que va versionado y el backend valida compras apenas se
despliega. `APPLE_ROOT_CA_G3` queda como override por si Apple la rota antes de
2039.

⚠️ **`APPLE_BUNDLE_ID` tiene que ser idéntico al `PRODUCT_BUNDLE_IDENTIFIER`
del target.** Ya está unificado en `com.manuelcosovschi.FitNow` — el deep link
y `APNS_BUNDLE_ID` decían `com.fitnow.app`, lo que además rompía los envíos de
push y el login con Apple. Si algún día se cambia el bundle id del target, hay
que actualizar los tres lugares a la vez.

### 2. Cobro directo a los proveedores

Hoy **todo lo que se cobra entra a la cuenta de FitNow** y hay que transferirle
a cada proveedor a mano contra su CBU. Además de no escalar, hace que por esa
cuenta pase el bruto de todos los proveedores y no solo la comisión, con lo que
eso implica impositivamente.

Con una aplicación de MercadoPago configurada, el proveedor conecta su cuenta
desde la app y el cobro le entra directo, con la comisión descontada sola.

- [ ] Crear la aplicación en <https://www.mercadopago.com.ar/developers>.
- [ ] Cargar la **Redirect URI** exactamente igual que `MERCADOPAGO_REDIRECT_URI`:
      `https://<API>/api/payments/mercadopago/oauth/callback`
- [ ] Configurar `MERCADOPAGO_CLIENT_ID` y `MERCADOPAGO_CLIENT_SECRET`.
- [ ] Definir `PLATFORM_COMMISSION_PCT` (hoy 10).
- [ ] Probar el circuito completo con una cuenta de prueba: conectar, pagar una
      inscripción, y verificar que el movimiento queda como **cobrado** y no
      suma al saldo retirable.
- [ ] Avisarles a los proveedores que ya están operando para que conecten su
      cuenta. Mientras no lo hagan, siguen cobrando como hasta ahora.

Conviene fijar `PAYMENTS_ENCRYPTION_KEY` en vez de dejar que se derive de
`JWT_SECRET`: si algún día rotás el JWT sin haberla fijado, los proveedores
tienen que volver a conectar su cuenta.

### 3. App Store Connect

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

### 4. Probar las compras en el simulador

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

### 5. Antes de subir el binario

- [ ] Subir `MARKETING_VERSION` y `CURRENT_PROJECT_VERSION` (hoy 1.0 / 1).
- [ ] Probar la compra en sandbox de punta a punta: comprar → verificar que el
      backend la acepta → cerrar sesión → volver a entrar → restaurar.
- [ ] Probar el tope: correr más de 2 km en el plan gratis y verificar que la
      corrida se guarda cortada en 2 km.
- [ ] Probar el borrado de cuenta.

### 6. Play Store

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
