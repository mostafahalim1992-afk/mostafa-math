# Decisions

Why Mostafa's Math Hub is built the way it is, written down so a later edit doesn't have to guess. Mostafa made these calls in December 2026.

## A public static site, booking on WhatsApp

The site could have had a backend and a database that saved booking requests privately. Mostafa chose the other side of that trade on 2026-12-21: a real public website whose link goes on Facebook and YouTube. A static page is the version that gets a link anyone can open, and the booking form writes a WhatsApp message and opens it ready to send, so nothing about a family is stored anywhere.

What that gives up: there's no list of requests to review, and no way to know who visited without messaging. If that starts to matter, it's a new piece of work rather than a setting.

## Nothing that costs money

Mostafa's standing rule, in his words: "اي حاجه فيها فلوس بلاش خالص دلوقتي ع الاقل" — nothing involving money at all, at least for now, and only he changes it. So GitHub Pages for hosting, the free Neat Icons set with its licence kept in `assets/LICENSE.txt`, and local builds instead of paid tools. Subscriptions, credits, paid licences and small one-off purchases are all off the table.

## No custom domain yet

A domain like mostafamath.com would look tidier, but it costs money every year and the platforms don't require one — Facebook, YouTube, Instagram and TikTok all accept the Pages link in a bio or description. GitHub Pages was picked over a Muse-hosted link partly because a domain can be pointed at it later without rebuilding anything. The Muse link stays as a backup and isn't put on the pages, so families never see two addresses.

## The repository keeps its name

`mostafa-math`, even though the project is called Mostafa's Math Hub everywhere inside it. GitHub doesn't allow spaces or apostrophes in repository names, and renaming would change the live address that's already posted on the social pages. Reorganising files inside the repository doesn't touch the address, which is why the structure can keep improving freely.

## Real data only

Prices, areas, grades and the WhatsApp number are Mostafa's own, given on 2026-12-21. The schedule says "contact us" because he didn't name days, and parent follow-up is mentioned without a frequency because he didn't give one. There are no testimonials or student results on the page, and none should be added without a real result and the parent's permission.

## Colours come from the badge

Navy and gold sampled from the logo itself, in both themes. Dark mode paints a solid background on every section and drops the graph-paper grid entirely — an earlier version left light paper under white text, which Mostafa caught in a screenshot. Check dark mode top to bottom after any colour change.

## Where it could grow

Ideas, not commitments, and each one needs Mostafa's word first:

- **Lesson pages** — the five sample lessons could become a small library, one page per topic, which is also what search engines reward.
- **A grade calculator** — Mostafa took it out of this site for now, and a working one already exists as a separate app. It could return as its own page.
- **Booking that saves requests** — only if WhatsApp volume makes a list worth having, and it would need a free route.
- **The math reels** — embedding the daily puzzle episodes once the series is publishing.
- **A custom domain** — if and when Mostafa lifts the no-cost rule.

A separate, fuller Arabic site with student accounts and Firebase already lives in the `math-site` repository. This project doesn't replace it, and the two shouldn't be merged without a decision.
