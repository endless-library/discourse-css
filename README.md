#
Spaghetti code for our beautiful discourse <3

## Layout

- `common/common.scss` - site-wide tweaks (sidebar rail, no hamburger or logo gap on desktop, topic cards, categories page, right sidebar blocks, black borders on the upcoming-events calendar)
- **Event poster**: event topics open with a poster instead of the events plugin's plain card.
  - `javascripts/discourse/components/el-event-poster.gjs` draws it from the event data the plugin puts on the post (image, date, title, details, description). Layout follows the image: portrait beside the text, landscape across the top, none = big date.
  - `javascripts/discourse/api-initializers/el-event-poster.js` puts it at the top of the event post.
  - `scss/event-page.scss` styles it, and trims the plugin's own card (still rendered underneath) down to an RSVP bar: buttons, who's going, the creator's menu. The plugin itself is untouched.
  - Theme settings: `event poster enabled` (off = plugin card as normal), `event poster about label`.
- **Librarian-only sidebar links**: Wiki (formerly Docs) and Roster are hidden from everyone else (`el-librarian-links.js` + `common.scss`).
- `javascripts/` - the event poster (above), the member spiral block and the mobile sidebar blocks
