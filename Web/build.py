#!/usr/bin/env python3
"""Builds Cafe's pages for mainlab.es into Web/site/, laid out like the server's webroot.

mainlab.es is a built Astro site that is now maintained on the server itself, so these
pages are made the same way its last ones were: from built HTML. The starting point is
the Cafe page of the site's last build (base/es.html, ca.html, en.html: header, footer,
styles and scripts of the live site), which this script turns into the sales page
(price, buy button, pictures of Cafe 2, what the purchase includes) and into the
thank-you page that hands over the download.

    python3 Web/build.py          writes Web/site/
    Web/deploy.sh                 copies it to the server

Everything a visitor reads is in COPY below, once per language.
"""

from __future__ import annotations

import json
import pathlib
import re
import shutil

ROOT = pathlib.Path(__file__).resolve().parent
SITE = ROOT / "site"

# Part of the stylesheet's and script's file names. The server caches them for a year,
# so a change to either needs a new stamp.
STAMP = "20261202"
VERSION = "2.0"
SUPPORT = "main@mainlab.es"

LANGS = {
    "es": {"home": "/", "page": "/cafe/", "thanks": "/cafe/gracias/", "products": "/productos/", "terms": "https://anyaction.app/es/terms", "privacy": "/legal/privacidad.html"},
    "ca": {"home": "/ca/", "page": "/ca/cafe/", "thanks": "/ca/cafe/gracies/", "products": "/ca/productes/", "terms": "https://anyaction.app/es/terms", "privacy": "/legal/privacidad.html"},
    "en": {"home": "/en/", "page": "/en/cafe/", "thanks": "/en/cafe/thanks/", "products": "/en/products/", "terms": "https://anyaction.app/terms", "privacy": "/legal/privacy-policy.html"},
}

COPY = {
    "es": {
        "crumb.products": "Proyectos propios",
        "crumb.cafe": "Cafe para Mac",
        "meta.description": "Cafe mantiene tu Mac despierto el tiempo que elijas, desde la barra de menús. Una app pequeña de mainlab para macOS 26 o posterior. 4,99 €, pago único.",
        "hero.lead": "Cafe mantiene tu Mac despierto el tiempo que elijas, desde la barra de menús.",
        "buy.aria": "Comprar Cafe para Mac",
        "buy.price": "4,99&nbsp;€",
        "buy.terms": "Pago único · IVA incluido",
        "buy.button": "Comprar Cafe",
        "buy.busy": "Abriendo el pago…",
        "buy.error": f"No se ha podido abrir el pago. Vuelve a intentarlo en unos minutos o escríbenos a {SUPPORT}.",
        "buy.points": ["Todas las actualizaciones", "Para todos tus Mac", "Devolución en 30 días"],
        "buy.note": "Pagas con tarjeta en Stripe. Al terminar descargas Cafe aquí mismo y te enviamos el enlace por correo.",
        "buy.legal": 'Vende Jaume Sampol (mainlab). La compra se rige por los <a href="{terms}" rel="noopener">términos de AnyAction y Cafe</a>.',
        "meta.line": "v{version} · macOS 26 o posterior · {size} · Apple Silicon e Intel",
        "shots.aria": "Cafe 2 en un Mac",
        "shots.alt.setup": "La ventana de Cafe: una taza de cristal con café, la duración elegida, los accesos de 15 minutos a 4 horas y los controles de horas y minutos.",
        "shots.alt.awake": "Cafe con una sesión en marcha: la taza medio vacía, el tiempo que queda y el botón Stop.",
        "shots.caption": "La app está en inglés, como en tu Mac.",
        "feature.1": "Un toque para 15 o 30 minutos, 1, 2 o 4 horas, o sin límite. Y horas y minutos a medida con dos controles.",
        "feature.2": "Mientras Cafe está activo, una taza en la barra de menús se va vaciando, con el color del resto de iconos o a color. Su menú muestra el tiempo que queda.",
        "purchase.eyebrow": "La compra",
        "purchase.title": "Un pago, y es tuyo.",
        "purchase.items": [
            ("4,99 €, una sola vez", "Sin suscripción y sin cuenta. El precio ya incluye el IVA."),
            ("Descarga al momento", "Al pagar descargas Cafe.dmg, y te enviamos el mismo enlace por correo por si cambias de Mac."),
            ("Actualizaciones incluidas", "Tu enlace descarga siempre la última versión de Cafe."),
            ("30 días para devolverlo", f"Si no te convence, escríbenos a {SUPPORT} en los 30 días siguientes y te devolvemos el dinero."),
        ],
        "purchase.anyaction": 'Cafe también viene incluido con cada compra de <a class="lnk" href="https://anyaction.app" rel="noopener">AnyAction</a>.',
        "privacy.purchase": f"El pago lo procesa Stripe: nosotros no vemos ni guardamos los datos de tu tarjeta. De la compra guardamos tu correo y el identificador del pago, para enviarte la descarga y atender devoluciones. Para cualquier duda sobre tus datos, escribe a {SUPPORT}.",
        "thanks.title": "Gracias por tu compra · Cafe para Mac · mainlab",
        "thanks.eyebrow": "Cafe para Mac",
        "thanks.h1": "Gracias por tu compra.",
        "thanks.loading": "Comprobando tu pago…",
        "thanks.ok.title": "Pago recibido. Cafe es tuyo.",
        "thanks.ok.button": "Descargar Cafe.dmg",
        "thanks.ok.emailed": "También te hemos enviado el enlace a {email}. Guárdalo: descarga siempre la última versión.",
        "thanks.ok.noEmail": f"No hemos podido enviarte el correo con el enlace. Descarga Cafe ahora y, si quieres el enlace, escríbenos a {SUPPORT}.",
        "thanks.pending.title": "El pago todavía no consta.",
        "thanks.pending.text": f"Si acabas de pagar, espera un momento y vuelve a cargar esta página. Si sigue igual, escríbenos a {SUPPORT}.",
        "thanks.refunded.title": "Esta compra se devolvió.",
        "thanks.refunded.text": "Su enlace ya no descarga Cafe.",
        "thanks.error.title": "No hemos podido comprobar tu compra.",
        "thanks.error.text": f"Vuelve a cargar esta página en unos minutos. Tu pago no se pierde: si sigue igual, escríbenos a {SUPPORT}.",
        "thanks.none.title": "Aquí aparece tu descarga después de comprar Cafe.",
        "thanks.none.link": "Ver Cafe para Mac",
        "thanks.noscript": f"Esta página necesita JavaScript para mostrar tu descarga. Tienes el enlace en tu correo; si no llega, escríbenos a {SUPPORT}.",
    },
    "ca": {
        "crumb.products": "Projectes propis",
        "crumb.cafe": "Cafe per a Mac",
        "meta.description": "Cafe manté el teu Mac despert el temps que triïs, des de la barra de menús. Una app petita de mainlab per a macOS 26 o posterior. 4,99 €, pagament únic.",
        "hero.lead": "Cafe manté el teu Mac despert el temps que triïs, des de la barra de menús.",
        "buy.aria": "Comprar Cafe per a Mac",
        "buy.price": "4,99&nbsp;€",
        "buy.terms": "Pagament únic · IVA inclòs",
        "buy.button": "Comprar Cafe",
        "buy.busy": "Obrint el pagament…",
        "buy.error": f"No s’ha pogut obrir el pagament. Torna-ho a provar d’aquí a uns minuts o escriu-nos a {SUPPORT}.",
        "buy.points": ["Totes les actualitzacions", "Per a tots els teus Mac", "Devolució en 30 dies"],
        "buy.note": "Pagues amb targeta a Stripe. En acabar descarregues Cafe aquí mateix i t’enviem l’enllaç per correu.",
        "buy.legal": 'Ven Jaume Sampol (mainlab). La compra es regeix pels <a href="{terms}" rel="noopener">termes d’AnyAction i Cafe</a>.',
        "meta.line": "v{version} · macOS 26 o posterior · {size} · Apple Silicon i Intel",
        "shots.aria": "Cafe 2 en un Mac",
        "shots.alt.setup": "La finestra de Cafe: una tassa de vidre amb cafè, la durada triada, els accessos de 15 minuts a 4 hores i els controls d’hores i minuts.",
        "shots.alt.awake": "Cafe amb una sessió en marxa: la tassa mig buida, el temps que queda i el botó Stop.",
        "shots.caption": "L’app és en anglès, com al teu Mac.",
        "feature.1": "Un toc per a 15 o 30 minuts, 1, 2 o 4 hores, o sense límit. I hores i minuts a mida amb dos controls.",
        "feature.2": "Mentre Cafe està actiu, una tassa a la barra de menús es va buidant, amb el color de la resta d’icones o en color. El seu menú mostra el temps que queda.",
        "purchase.eyebrow": "La compra",
        "purchase.title": "Un pagament, i és teu.",
        "purchase.items": [
            ("4,99 €, una sola vegada", "Sense subscripció i sense compte. El preu ja inclou l’IVA."),
            ("Descàrrega a l’instant", "En pagar descarregues Cafe.dmg, i t’enviem el mateix enllaç per correu per si canvies de Mac."),
            ("Actualitzacions incloses", "El teu enllaç descarrega sempre l’última versió de Cafe."),
            ("30 dies per tornar-lo", f"Si no et convenç, escriu-nos a {SUPPORT} dins dels 30 dies següents i et tornem els diners."),
        ],
        "purchase.anyaction": 'Cafe també ve inclòs amb cada compra d’<a class="lnk" href="https://anyaction.app" rel="noopener">AnyAction</a>.',
        "privacy.purchase": f"El pagament el processa Stripe: nosaltres no veiem ni guardem les dades de la teva targeta. De la compra guardem el teu correu i l’identificador del pagament, per enviar-te la descàrrega i atendre devolucions. Per a qualsevol dubte sobre les teves dades, escriu a {SUPPORT}.",
        "thanks.title": "Gràcies per la teva compra · Cafe per a Mac · mainlab",
        "thanks.eyebrow": "Cafe per a Mac",
        "thanks.h1": "Gràcies per la teva compra.",
        "thanks.loading": "Comprovant el teu pagament…",
        "thanks.ok.title": "Pagament rebut. Cafe és teu.",
        "thanks.ok.button": "Descarregar Cafe.dmg",
        "thanks.ok.emailed": "També t’hem enviat l’enllaç a {email}. Guarda’l: descarrega sempre l’última versió.",
        "thanks.ok.noEmail": f"No hem pogut enviar-te el correu amb l’enllaç. Descarrega Cafe ara i, si vols l’enllaç, escriu-nos a {SUPPORT}.",
        "thanks.pending.title": "El pagament encara no consta.",
        "thanks.pending.text": f"Si acabes de pagar, espera un moment i torna a carregar aquesta pàgina. Si continua igual, escriu-nos a {SUPPORT}.",
        "thanks.refunded.title": "Aquesta compra es va tornar.",
        "thanks.refunded.text": "El seu enllaç ja no descarrega Cafe.",
        "thanks.error.title": "No hem pogut comprovar la teva compra.",
        "thanks.error.text": f"Torna a carregar aquesta pàgina d’aquí a uns minuts. El teu pagament no es perd: si continua igual, escriu-nos a {SUPPORT}.",
        "thanks.none.title": "Aquí apareix la teva descàrrega després de comprar Cafe.",
        "thanks.none.link": "Veure Cafe per a Mac",
        "thanks.noscript": f"Aquesta pàgina necessita JavaScript per mostrar la teva descàrrega. Tens l’enllaç al teu correu; si no arriba, escriu-nos a {SUPPORT}.",
    },
    "en": {
        "crumb.products": "Our products",
        "crumb.cafe": "Cafe for Mac",
        "meta.description": "Cafe keeps your Mac awake for as long as you choose, from the menu bar. A small app by mainlab for macOS 26 or later. €4.99, one-time payment.",
        "hero.lead": "Cafe keeps your Mac awake for as long as you choose, from the menu bar.",
        "buy.aria": "Buy Cafe for Mac",
        "buy.price": "€4.99",
        "buy.terms": "One-time payment · VAT included",
        "buy.button": "Buy Cafe",
        "buy.busy": "Opening the payment…",
        "buy.error": f"The payment could not be opened. Try again in a few minutes or write to us at {SUPPORT}.",
        "buy.points": ["Every update", "For all your Macs", "30-day refund"],
        "buy.note": "You pay by card on Stripe. When you finish, you download Cafe right here and we email you the link.",
        "buy.legal": 'Sold by Jaume Sampol (mainlab). The purchase is governed by the <a href="{terms}" rel="noopener">AnyAction and Cafe terms</a>.',
        "meta.line": "v{version} · macOS 26 or later · {size} · Apple silicon and Intel",
        "shots.aria": "Cafe 2 on a Mac",
        "shots.alt.setup": "The Cafe window: a glass cup of coffee, the chosen duration, the shortcuts from 15 minutes to 4 hours and the hours and minutes controls.",
        "shots.alt.awake": "Cafe with a session running: the cup half empty, the time left and the Stop button.",
        "shots.caption": "The app is in English, as on your Mac.",
        "feature.1": "One tap for 15 or 30 minutes, 1, 2 or 4 hours, or no limit. And custom hours and minutes with two controls.",
        "feature.2": "While Cafe is active, a cup in the menu bar slowly empties, in the colour of your other icons or in colour. Its menu shows the time left.",
        "purchase.eyebrow": "The purchase",
        "purchase.title": "One payment, and it’s yours.",
        "purchase.items": [
            ("€4.99, once", "No subscription and no account. The price already includes VAT."),
            ("Download at once", "When you pay, you download Cafe.dmg, and we email you the same link in case you change Macs."),
            ("Updates included", "Your link always downloads the latest version of Cafe."),
            ("30 days to return it", f"If it isn’t for you, write to us at {SUPPORT} within 30 days and we refund you."),
        ],
        "purchase.anyaction": 'Cafe also comes with every purchase of <a class="lnk" href="https://anyaction.app" rel="noopener">AnyAction</a>.',
        "privacy.purchase": f"The payment is processed by Stripe: we never see or store your card details. From the purchase we keep your email and the payment’s identifier, to send you the download and handle refunds. For any question about your data, write to {SUPPORT}.",
        "thanks.title": "Thank you for your purchase · Cafe for Mac · mainlab",
        "thanks.eyebrow": "Cafe for Mac",
        "thanks.h1": "Thank you for your purchase.",
        "thanks.loading": "Checking your payment…",
        "thanks.ok.title": "Payment received. Cafe is yours.",
        "thanks.ok.button": "Download Cafe.dmg",
        "thanks.ok.emailed": "We have also sent the link to {email}. Keep it: it always downloads the latest version.",
        "thanks.ok.noEmail": f"We could not send you the email with the link. Download Cafe now and, if you want the link, write to us at {SUPPORT}.",
        "thanks.pending.title": "The payment doesn’t show yet.",
        "thanks.pending.text": f"If you have just paid, wait a moment and reload this page. If nothing changes, write to us at {SUPPORT}.",
        "thanks.refunded.title": "This purchase was refunded.",
        "thanks.refunded.text": "Its link no longer downloads Cafe.",
        "thanks.error.title": "We could not check your purchase.",
        "thanks.error.text": f"Reload this page in a few minutes. Your payment is not lost: if nothing changes, write to us at {SUPPORT}.",
        "thanks.none.title": "Your download appears here after you buy Cafe.",
        "thanks.none.link": "See Cafe for Mac",
        "thanks.noscript": f"This page needs JavaScript to show your download. The link is in your email; if it doesn’t arrive, write to us at {SUPPORT}.",
    },
}

# The scoping attributes of the site's own components, so their styles reach the new markup.
CAFE = "data-astro-cid-scnwvp2i"
FORM = "data-astro-cid-vbb5y6ph"
SEC = "data-astro-cid-nuupfcqo"
SHEET = "data-astro-cid-cbwxentv"
HEAD = "data-astro-cid-giwr4vef"


def sub_once(pattern: str, replacement: str, text: str, what: str) -> str:
    """A replacement that must happen exactly once: a base page that changed shape stops the build."""
    result, count = re.subn(pattern, lambda _: replacement, text, flags=re.S)
    if count != 1:
        raise SystemExit(f"build: expected one “{what}”, found {count}")
    return result


def dmg_size(lang: str) -> str:
    """The installer's size as the page says it: "2,0 MB" / "2.0 MB"."""
    dmg = ROOT.parent / "Cafe.dmg"
    megabytes = dmg.stat().st_size / 1_000_000 if dmg.exists() else 2.0
    text = f"{megabytes:.1f} MB"
    return text if lang == "en" else text.replace(".", ",")


def buy_block(lang: str) -> str:
    t = COPY[lang]
    points = "".join(f'<li><span class="node is-lit" aria-hidden="true"></span>{p}</li>' for p in t["buy.points"])
    meta = t["meta.line"].format(version=VERSION, size=dmg_size(lang))
    return (
        f'<div id="comprar" class="cafe-dl cs-buy" {CAFE}>'
        f'<div class="dl-box" {FORM}>'
        f'<div class="dl cs-card" {FORM}>'
        f'<form class="cs-form" method="post" action="/api/cafe-checkout.php" aria-label="{t["buy.aria"]}" data-cs-buy>'
        f'<input type="hidden" name="lang" value="{lang}">'
        f'<div class="cs-price"><p class="cs-price__amount">{t["buy.price"]}</p><p class="cs-price__terms">{t["buy.terms"]}</p></div>'
        f'<button class="btn cs-submit" type="submit" data-busy="{t["buy.busy"]}">{t["buy.button"]}</button>'
        f'<p class="field__err cs-error" role="alert" hidden>{t["buy.error"]}</p>'
        f'<ul class="cs-points" role="list">{points}</ul>'
        f"</form></div>"
        f'<div class="form-legal dl__legal" {FORM}><p {FORM}>{t["buy.note"]}</p>'
        f'<p {FORM}>{t["buy.legal"].format(terms=LANGS[lang]["terms"])}</p></div>'
        f"</div>"
        f'<div class="cafe-dl__after" {CAFE}><p class="ds-meta t-mono" {SHEET}>{meta}</p></div>'
        f"</div>"
    )


def shots_section(lang: str) -> str:
    t = COPY[lang]

    def shot(name: str, alt: str, extra: str = "") -> str:
        return (
            f'<img class="cs-shot{extra}" src="/_home/media/cafe/cafe-2-{name}.webp" alt="{alt}" '
            f'width="760" height="1328" loading="lazy" decoding="async">'
        )

    return (
        f'<section id="demo" class="sec cafe-demo sec--tight" {CAFE}="true" {SEC}><div class="wrap" {SEC}>'
        f'<figure class="cs-stage" role="group" aria-label="{t["shots.aria"]}" data-reveal>'
        f'<div class="cs-stage__shots">{shot("setup", t["shots.alt.setup"])}{shot("awake", t["shots.alt.awake"], " cs-shot--b")}</div>'
        f"</figure>"
        f'<p class="t-small cafe-demo__cap" {CAFE}>{t["shots.caption"]}</p>'
        f"</div></section>"
    )


def purchase_section(lang: str) -> str:
    t = COPY[lang]
    items = "".join(
        f'<li class="cafe-feat__item" data-reveal style="--reveal-delay:{n * 70}ms" {CAFE}>'
        f'<h3 class="cafe-feat__name" {CAFE}>{name}</h3><p class="cafe-feat__text" {CAFE}>{text}</p></li>'
        for n, (name, text) in enumerate(t["purchase.items"])
    )
    return (
        f'<section id="compra" class="sec cafe-sec sec--ruled" aria-labelledby="compra-title" {CAFE}="true" {SEC}>'
        f'<div class="wrap" {SEC}><div class="sec__head" {SEC}><p class="eyebrow" {SEC}>{t["purchase.eyebrow"]}</p>'
        f'<h2 class="t-h2" id="compra-title" {SEC}>{t["purchase.title"]}</h2></div>'
        f'<div class="cs-purchase"><ul class="cafe-feat" role="list" {CAFE}>{items}</ul>'
        f'<p class="cs-purchase__also">{t["purchase.anyaction"]}</p></div>'
        f"</div></section>"
    )


def thanks_main(lang: str, install_section: str) -> str:
    t = COPY[lang]

    def state(name: str, body: str, hidden: bool = True) -> str:
        return f'<div class="cs-state" data-state="{name}"{" hidden" if hidden else ""}>{body}</div>'

    def title(key: str) -> str:
        return f'<p class="dl-ok__title" {FORM}>{t[key]}</p>'

    def text(key: str, attrs: str = "") -> str:
        return f'<p class="dl-ok__text" {FORM}{attrs}>{t[key]}</p>'

    lit = f'<span class="node is-lit dl-ok__node" aria-hidden="true" {FORM}></span>'
    emailed = t["thanks.ok.emailed"].replace("{email}", "<strong data-email></strong>")
    states = (
        state("loading", f'<p class="cs-state__wait" role="status">{t["thanks.loading"]}</p>', hidden=False)
        + state(
            "ok",
            lit
            + title("thanks.ok.title")
            + f'<a class="btn cs-submit" href="#" data-download>{t["thanks.ok.button"]}</a>'
            + f'<p class="dl-ok__text" {FORM} data-emailed>{emailed}</p>'
            + text("thanks.ok.noEmail", " data-not-emailed hidden"),
        )
        + state("unpaid", title("thanks.pending.title") + text("thanks.pending.text"))
        + state("refunded", title("thanks.refunded.title") + text("thanks.refunded.text"))
        + state("error", title("thanks.error.title") + text("thanks.error.text"))
        + state(
            "none",
            title("thanks.none.title")
            + f'<p class="dl-ok__text" {FORM}><a class="lnk" href="{LANGS[lang]["page"]}">{t["thanks.none.link"]}</a></p>',
        )
    )
    return (
        '<main id="contenido" tabindex="-1">'
        f'<header class="phd wrap cafe-phd cs-thanks-phd" {HEAD}><div class="phd__main" {HEAD}>'
        f'<p class="eyebrow phd__eyebrow" {HEAD}>{t["thanks.eyebrow"]}</p>'
        f'<h1 id="page-title" class="t-h1 phd__title" {HEAD}>{t["thanks.h1"]}</h1>'
        f'<div class="cafe-dl cs-thanks" {CAFE} data-cs-thanks>'
        f'<div class="dl cs-card" {FORM} aria-live="polite">{states}'
        f'<noscript><p class="dl-ok__text" {FORM}>{t["thanks.noscript"]}</p></noscript></div>'
        f"</div></div></header>"
        f"{install_section}"
        "</main>"
    )


def autoleads_item(lang: str) -> str:
    """The footer line the live site gained after its last build."""
    live = (ROOT / "base" / f"live-{lang}.html").read_text()
    match = re.search(r'<li data-astro-cid-6fhkmn26><a href="https://autoleads\.es[^"]*".*?</li>', live, flags=re.S)
    if not match:
        raise SystemExit(f"build: no AutoLeads line in the live footer ({lang})")
    return match.group(0)


def sales_page(lang: str) -> str:
    t = COPY[lang]
    paths = LANGS[lang]
    html = (ROOT / "base" / f"{lang}.html").read_text()

    # Head: what search engines and shared links say, and the structured data.
    description = t["meta.description"].replace('"', "&quot;")
    html = sub_once(r'<meta name="description" content="[^"]*">', f'<meta name="description" content="{description}">', html, "meta description")
    html = sub_once(r'<meta property="og:description" content="[^"]*">', f'<meta property="og:description" content="{description}">', html, "og:description")

    def structured(match: re.Match) -> str:
        data = json.loads(match.group(1))
        for entry in data:
            if entry.get("@type") == "SoftwareApplication":
                entry["softwareVersion"] = VERSION
                entry["fileSize"] = dmg_size("en")
                entry["offers"] = {"@type": "Offer", "price": "4.99", "priceCurrency": "EUR"}
        # Where the page sits in the site: mainlab > products > Cafe.
        trail = [("mainlab", "https://mainlab.es" + paths["home"]), (t["crumb.products"], "https://mainlab.es" + paths["products"]), (t["crumb.cafe"], "https://mainlab.es" + paths["page"])]
        data.append({
            "@context": "https://schema.org",
            "@type": "BreadcrumbList",
            "itemListElement": [
                {"@type": "ListItem", "position": n, "name": name, "item": url} for n, (name, url) in enumerate(trail, 1)
            ],
        })
        return '<script type="application/ld+json">' + json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "</script>"

    html, count = re.subn(r'<script type="application/ld\+json">(.*?)</script>', structured, html, flags=re.S)
    if count != 1:
        raise SystemExit("build: structured data")

    html = sub_once(r'<link rel="stylesheet" href="/_home/DemoHost\.[^"]*\.css">', "", html, "demo stylesheet")
    html = sub_once(
        r'(<link rel="stylesheet" href="/_home/CafePage\.[^"]*\.css">)',
        f'<link rel="stylesheet" href="/_home/CafePage.BTI5fii_.css"><link rel="stylesheet" href="/_home/cafe-store.{STAMP}.css">',
        html,
        "Cafe stylesheet",
    )

    # Hero: the sentence, and the buy card where the free-download form was.
    html = sub_once(r'(?<=<p class="t-lead phd__lead" data-astro-cid-giwr4vef>).*?(?=</p>)', t["hero.lead"], html, "hero lead")
    html = sub_once(r'<div id="descargar".*?</div>(?=</div><div class="phd__aside")', buy_block(lang), html, "download block")
    html = sub_once(r"<script>(?:(?!</script>).)*getElementById\('descargar'\)(?:(?!</script>).)*</script>", "", html, "download scroll script")

    # The app's real icon where the site had drawn its own.
    label = re.search(r'<div class="cafe-mark" data-astro-cid-scnwvp2i><svg[^>]*aria-label="([^"]*)"', html)
    if not label:
        raise SystemExit("build: icon label")
    html = sub_once(
        r'(?<=<div class="cafe-mark" data-astro-cid-scnwvp2i>)<svg.*?</svg>(?=</div>)',
        f'<img class="cafe-mark__icon" src="/_home/media/cafe/cafe-icon.png" alt="{label.group(1)}" width="512" height="512" decoding="async">',
        html,
        "icon",
    )

    # The pictures of Cafe 2 where the demo of Cafe 1 was.
    html = sub_once(r'<section id="demo".*?</section>', shots_section(lang), html, "demo section")

    # What it does: the two lines that changed with Cafe 2.
    texts = re.findall(r'<p class="cafe-feat__text" data-astro-cid-scnwvp2i>(.*?)</p>', html, flags=re.S)
    if len(texts) != 4:
        raise SystemExit(f"build: expected four features, found {len(texts)}")
    for old, key in ((texts[0], "feature.1"), (texts[1], "feature.2")):
        html = html.replace(f">{old}</p>", f">{t[key]}</p>", 1)

    # The purchase, before the installation; no Gatekeeper note (the installer is notarized).
    html = sub_once(r'(?=<section id="instalacion")', purchase_section(lang), html, "installation section")
    html = sub_once(r'<p class="gk cafe-inst__gk".*?</p>', "", html, "Gatekeeper note")

    # Privacy: there is no email form any more; there is a purchase.
    html = sub_once(r'(?<=<p class="cafe-priv__email" data-astro-cid-scnwvp2i>).*?(?=</p>)', t["privacy.purchase"], html, "privacy paragraph")
    html = sub_once(r'(?<=<a class="lnk tap" href=")[^"]*(?=" data-astro-cid-scnwvp2i>)', paths["privacy"], html, "privacy link")

    html = sub_once(r'(?<=class="lnk tap cafe-back__lnk" href=")[^"]*', paths["products"], html, "back link")

    # Footer: the live one also lists AutoLeads.
    html = sub_once(
        r'(?=<li data-astro-cid-6fhkmn26><a href="' + re.escape(paths["page"]) + '")', autoleads_item(lang), html, "footer products"
    )

    # Scripts: the form's and the demo's left with their blocks; the store's own comes in.
    if re.search(r'src="/_home/(?:DownloadForm|DemoHost)\.', html):
        raise SystemExit("build: a script of the old form or demo is still in the page")
    html = sub_once(r"</body>", f'<script defer src="/_home/cafe-store.{STAMP}.js"></script></body>', html, "</body>")

    for leftover in ("form-mock", "request-download", "demo-host", "gratuit", "It’s free", "És gratuït"):
        if leftover in html:
            raise SystemExit(f"build: “{leftover}” is still in the {lang} page")
    return html


def thanks_page(lang: str, sales: str) -> str:
    t = COPY[lang]
    paths = LANGS[lang]
    install = re.search(r'<section id="instalacion".*?</section>', sales, flags=re.S)
    if not install:
        raise SystemExit("build: installation section")
    html = sub_once(r'<main id="contenido".*?</main>', thanks_main(lang, install.group(0)), sales, "main")

    html = sub_once(r"<title>.*?</title>", f'<title>{t["thanks.title"]}</title><meta name="robots" content="noindex, nofollow">', html, "title")
    html = sub_once(r'<link rel="canonical" href="[^"]*">', f'<link rel="canonical" href="https://mainlab.es{paths["thanks"]}">', html, "canonical")
    # A private page: no alternates, no share card data, no structured data about the app.
    html = re.sub(r'<link rel="alternate" hreflang="[^"]*" href="[^"]*">', "", html)
    html = re.sub(r'<meta property="og:[^"]*" content="[^"]*">', "", html)
    html = re.sub(r'<meta name="twitter:card" content="[^"]*">', "", html)
    html = sub_once(r'<script type="application/ld\+json">.*?</script>', "", html, "structured data")
    return html


def write(path: str, content: str) -> None:
    target = SITE / path.lstrip("/")
    if path.endswith("/"):
        target = target / "index.html"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(content)


def main() -> None:
    if SITE.exists():
        shutil.rmtree(SITE)

    for lang, paths in LANGS.items():
        sales = sales_page(lang)
        write(paths["page"], sales)
        write(paths["thanks"], thanks_page(lang, sales))

    home = SITE / "_home"
    (home / "media" / "cafe").mkdir(parents=True)
    (home / "media" / "og").mkdir(parents=True)
    shutil.copy(ROOT / "base" / "CafePage.BTI5fii_.css", home)
    shutil.copy(ROOT / "assets" / "cafe-store.css", home / f"cafe-store.{STAMP}.css")
    shutil.copy(ROOT / "assets" / "cafe-store.js", home / f"cafe-store.{STAMP}.js")
    for picture in ("cafe-2-setup.webp", "cafe-2-awake.webp", "cafe-icon.png"):
        shutil.copy(ROOT / "media" / picture, home / "media" / "cafe")
    for card in (ROOT / "media" / "og").glob("cafe-*.png"):
        shutil.copy(card, home / "media" / "og")

    (SITE / "api").mkdir()
    for script in sorted((ROOT / "api").glob("*.php")):
        shutil.copy(script, SITE / "api")

    files = sorted(p.relative_to(SITE).as_posix() for p in SITE.rglob("*") if p.is_file())
    print(f"built {len(files)} files in {SITE}")
    for name in files:
        print("  " + name)


if __name__ == "__main__":
    main()
