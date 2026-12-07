import { apiInitializer } from "discourse/lib/api";
import ElEventPoster from "../components/el-event-poster";

// Event topics open with a poster (components/el-event-poster.gjs) instead of
// the events plugin's plain card. The plugin's card is still rendered right
// underneath it and keeps all the interactive parts; scss/event-page.scss
// trims it down to an RSVP bar.
//
// Turn it off with the theme setting "event poster enabled": the plugin's
// card then shows exactly as the plugin draws it.

export default apiInitializer((api) => {
  if (!settings.event_poster_enabled) {
    return;
  }

  api.decorateCookedElement(
    (element, helper) => {
      const post = helper?.getModel?.();
      const event = post?.event;

      // events only live in a topic's first post
      if (!event || post.post_number !== 1) {
        return;
      }
      if (element.querySelector(":scope > .el-ev-mount")) {
        return;
      }

      const mount = document.createElement("div");
      mount.className = "el-ev-mount";
      element.prepend(mount);
      element.classList.add("el-ev-cooked");

      helper.renderGlimmer(mount, ElEventPoster, {
        post,
        event,
        aboutLabel: settings.event_poster_about_label,
      });
    },
    { id: "el-event-poster", onlyStream: true }
  );
});
