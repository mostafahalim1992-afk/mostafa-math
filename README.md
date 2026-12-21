# Mostafa's Math Hub

Private math lessons in English with Mostafa, from Grade 6 through IGCSE, O Level, AS and A2 — Edexcel and Cambridge. Online, or at home in Nasr City and Heliopolis (Masr Al Gadida). The first trial lesson is free.

**Live site:** https://mostafahalim1992-afk.github.io/mostafa-math/

This repository is the whole project on its own: one static page, no build step, no backend, and no paid service anywhere. Booking goes straight to WhatsApp.

## What's on the page

- Who Mostafa is, with the same badge used on Facebook, TikTok, Instagram and YouTube
- Online and home lesson options with real prices and areas
- Five interactive sample lessons, one per level, each with a question to try first and steps revealed one at a time
- FAQ, then a short booking form that writes the WhatsApp message for the parent
- Light and dark themes taken from the logo's navy and gold, remembering the visitor's choice

## Structure

```
index.html                  the page itself — all the words live here
css/styles.css              every style, light and dark included
js/theme-init.js            applies the saved theme before the page paints
js/app.js                   theme toggle, sample lessons, booking form
assets/logo.svg             the badge (header, brand strip, favicon)
assets/tutor-illustration.svg
assets/icons/               the 16 Neat Icons used on the page
assets/LICENSE.txt          Neat Icons free licence
docs/decisions.md           why the project is built this way
```

The icons in `assets/icons/` are also inlined in `index.html`, because inline SVG is what lets them take the theme's colours. The folder keeps the originals, so a future edit doesn't have to dig them out of the markup.

## Running it locally

No install and no build. From this folder:

```sh
python3 -m http.server 8000
```

Then open http://localhost:8000 . Opening `index.html` straight from disk mostly works too, but a local server matches GitHub Pages more closely.

## Editing the data

Everything a parent reads is plain text in `index.html`, so search for the current value and change every hit — prices appear in the lesson cards, the FAQ, the form's radio labels and the page description in `<head>`.

| What | Where |
| --- | --- |
| Prices and lesson length | `index.html` — search `400 LE` and `600 LE` |
| WhatsApp number | `index.html` (search `201500091436` and `01500091436`) **and** `WHATSAPP_NUMBER` near the top of the booking section in `js/app.js` |
| Grades, boards, areas | `index.html` — hero, lesson cards, FAQ |
| Sample lessons | `index.html`, the `#sample` section: one `.lesson-tab` plus one `.lesson-panel` per lesson. The quiz reads `data-answer="correct"`, `data-correct` and `data-wrong`; steps are `.reveal-step` elements. Adding a sixth lesson needs no JavaScript change |
| Social links | `index.html` — brand strip, booking section and footer |
| Colours | `css/styles.css`, the variables at the top. Both themes are defined there; change a colour in both |

Verify any maths you add before publishing it. A wrong number on a tutor's own site costs more trust than any design choice.

## Publishing

GitHub Pages serves the `main` branch root, so pushing to `main` is publishing. The site usually rebuilds within a minute or two.

Keep `index.html` in the root and keep the repository name as it is. The live address comes from the account and repository names, so renaming the repository would change the link that's already on Facebook, YouTube, Instagram and TikTok, while reorganising files inside it doesn't.

## Decisions

`docs/decisions.md` records why this is static with WhatsApp booking rather than a backend, the no-cost rule, and where the project could grow next.
