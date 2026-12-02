# Cafe en mainlab.es

La página de venta de Cafe (`/cafe/`, `/ca/cafe/`, `/en/cafe/`), su página de gracias y el
pequeño servidor de pago que hay detrás. Pago único de 4,99 € con Stripe Checkout; lo que
se compra es un enlace personal de descarga de `Cafe.dmg`. La app no lleva licencia.

## Cómo está hecho

mainlab.es es un sitio Astro ya construido que ahora se mantiene en el propio servidor,
así que estas páginas se hacen como las últimas que se le añadieron: a partir de HTML
construido.

| Carpeta | Qué es |
|---|---|
| `base/` | La página de Cafe del último build del sitio (cabecera, pie, estilos) y las páginas de productos en vivo, de donde sale el pie actual. Material de partida: no se edita. |
| `build.py` | Convierte `base/` en la página de venta y la de gracias, en tres idiomas. Todos los textos están en `COPY`. Escribe `site/`. |
| `assets/` | Lo único de estilo y de JavaScript que es propio de la tienda. |
| `media/` | Capturas de Cafe 2, el icono y las tarjetas para compartir. |
| `api/` | PHP: abrir el pago, confirmar la compra, el webhook de Stripe y la descarga. |
| `preview/`, `preview.sh` | Vista previa local con un Stripe de mentira. |
| `sitewide.py` | Hace que el resto de mainlab.es enlace a Cafe: el pie de cada página, la lista de herramientas de Productos y los datos de la portada para buscadores. Corre sobre el HTML del servidor y no repite lo ya hecho. |
| `deploy.sh` | Publica en el servidor. |

## El recorrido de una compra

1. **Comprar Cafe** envía un formulario a `/api/cafe-checkout.php`, que crea una sesión de
   Stripe Checkout y redirige a ella. Las mismas reglas que AnyAction: precio con IVA
   incluido, Stripe Tax, NIF opcional, aceptación de términos, factura, y `MAINLAB* CAFE`
   en el extracto. Todo lleva `metadata.app = cafe`, porque la cuenta de Stripe es
   compartida con AnyAction y AutoLeads.
2. Stripe devuelve a `/cafe/gracias/?session_id=…`. La página pregunta a
   `/api/cafe-order.php`, que comprueba con Stripe que la sesión está pagada, apunta la
   compra y devuelve el enlace de descarga.
3. El correo con el enlace sale una sola vez, lo dispare la página de gracias o el
   webhook (`/api/cafe-webhook.php`), que existe para quien cierra la pestaña antes de
   volver.
4. `/api/cafe-download.php?t=…` entrega siempre el `Cafe.dmg` actual. Una devolución
   completa en Stripe apaga el enlace.

## Lo privado (en el servidor, fuera del webroot)

`/home/main/data/cafe/`, solo legible por el usuario del sitio:

- `stripe.key`: clave **restringida** de Stripe, con permiso de escritura solo en Checkout Sessions.
- `stripe-webhook.key`: el secreto de firma del webhook `https://mainlab.es/api/cafe-webhook.php`
  (eventos `checkout.session.completed`, `checkout.session.async_payment_succeeded`, `charge.refunded`).
- `link.key`: secreto de los enlaces de descarga; se crea solo.
- `orders.db`: las compras (SQLite).
- `Cafe.dmg`: el instalador.

Mientras falte `stripe.key` o `Cafe.dmg`, el botón responde «No se ha podido abrir el pago»
y no se puede comprar nada.

## Trabajar con ello

```bash
Web/preview.sh
```

Sirve la página en `http://127.0.0.1:8177/cafe/` con un Stripe de mentira: se puede
recorrer la compra entera sin Stripe, sin servidor y sin enviar correos.

```bash
Web/deploy.sh --check
```

Dice qué cambiaría en el servidor, sin tocar nada.

```bash
Web/deploy.sh
```

Publica: guarda copia de lo que va a reemplazar, sube `Cafe.dmg` (tiene que estar
notarizado, de `Scripts/release-dmg.sh`), copia las páginas sin borrar nada más, enlaza
Cafe desde el resto del sitio (`sitewide.py`) y lo añade al sitemap.

Fuera de este repositorio, en el servidor: nginx redirige la dirección antigua
`/apps/cafe/` a `/cafe/` (`/etc/nginx/sites-enabled/mainlab.es.conf`), y el regalo de
AnyAction es otra copia del mismo instalador, en `/var/lib/anyaction/releases/Cafe.dmg`
(se sube aparte, como dice `docs/GO-LIVE.md` de AnyAction).

Una versión nueva de Cafe: `Scripts/release-dmg.sh` y `Web/deploy.sh`. Si cambian
`assets/cafe-store.css` o `.js`, sube `STAMP` en `build.py` (el servidor los cachea un año).
