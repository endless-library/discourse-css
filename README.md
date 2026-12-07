#
Spaghetti code for our beautiful discourse <3

## Layout

- `common/common.scss` - site-wide tweaks (sidebar rail, topic cards, categories page, right sidebar blocks)
- `scss/event-page.scss` - the events plugin card restyled as a poster (image left, details right, "About this event" below). CSS only: it styles the markup the plugin already outputs, using Discourse colour/font variables. Tunable values are the `--el-ev-*` properties at the top.
- `javascripts/` - the member spiral block and the mobile sidebar blocks
