import Component from "@glimmer/component";
import { htmlSafe } from "@ember/template";
import dIcon from "discourse/helpers/d-icon";
import getURL from "discourse/lib/get-url";

// The event poster: the top of an event topic, laid out like a flyer.
// Rendered by api-initializers/el-event-poster.gjs above the events plugin's
// own card, from the event data the plugin already puts on the post.
//
// It only DISPLAYS the event. Everything interactive (RSVP buttons, who's
// going, the creator's menu, live updates) stays in the plugin's card, which
// the stylesheet slims down to an RSVP bar underneath this.
//
// Layout depends on the image:
//   portrait or square → image beside the text   (el-ev--side)
//   landscape          → image across the top    (el-ev--banner)
//   none               → a big date and the text (el-ev--text)

const RECURRENCE = {
  every_day: "Every day",
  every_weekday: "Every weekday",
  every_week: "Every week",
  every_two_weeks: "Every two weeks",
  every_four_weeks: "Every four weeks",
  every_month: "Every month",
  every_year: "Every year",
};

const DAY = 24 * 60 * 60 * 1000;

function locale() {
  return document.documentElement.lang || undefined;
}

function viewerTimezone() {
  try {
    return Intl.DateTimeFormat().resolvedOptions().timeZone;
  } catch {
    return null;
  }
}

function format(date, timeZone, options) {
  try {
    return new Intl.DateTimeFormat(locale(), { timeZone, ...options }).format(
      date
    );
  } catch {
    // unknown timezone name: fall back to the viewer's own
    return new Intl.DateTimeFormat(locale(), options).format(date);
  }
}

// "Australia/Sydney" → "Sydney"
function placeName(timeZone) {
  return (timeZone || "").split("/").pop().replace(/_/g, " ");
}

function sentenceCase(text) {
  return text ? text.charAt(0).toUpperCase() + text.slice(1) : text;
}

export default class ElEventPoster extends Component {
  get event() {
    return this.args.data.event;
  }

  get post() {
    return this.args.data.post;
  }

  /* ---------- words ---------- */

  get title() {
    return (
      this.event.name ||
      this.post?.topic?.title ||
      this.event.post?.topic?.title ||
      ""
    );
  }

  // long titles step down in size instead of breaking mid-word
  get titleSize() {
    const length = this.title.length;
    if (length <= 24) {
      return "xl";
    }
    if (length <= 48) {
      return "l";
    }
    if (length <= 90) {
      return "m";
    }
    return "s";
  }

  get description() {
    const html = this.event.description_html;
    return html ? htmlSafe(html) : null;
  }

  /* ---------- image ---------- */

  get image() {
    const upload = this.event.image_upload;
    if (!upload?.url) {
      return null;
    }
    const width = Number(upload.width) || 0;
    const height = Number(upload.height) || 0;
    const ratio = width && height ? height / width : 1;
    return {
      url: getURL(upload.url),
      width: width || null,
      height: height || null,
      tall: ratio >= 0.9,
      backdrop: /^[0-9a-f]{6}$/i.test(upload.dominant_color || "")
        ? `#${upload.dominant_color}`
        : null,
    };
  }

  get layout() {
    if (!this.image) {
      return "text";
    }
    return this.image.tall ? "side" : "banner";
  }

  get style() {
    return this.image?.backdrop
      ? htmlSafe(`--el-ev-backdrop: ${this.image.backdrop}`)
      : null;
  }

  /* ---------- time ---------- */

  get timeZone() {
    return this.event.timezone || viewerTimezone();
  }

  get start() {
    return new Date(this.event.starts_at);
  }

  get end() {
    return this.event.ends_at ? new Date(this.event.ends_at) : null;
  }

  // "2026-08-08" for the calendar day `date` falls on in `timeZone`
  dayKey(date, timeZone = this.timeZone) {
    const options = { year: "numeric", month: "2-digit", day: "2-digit" };
    try {
      return new Intl.DateTimeFormat("en-CA", { timeZone, ...options }).format(
        date
      );
    } catch {
      return new Intl.DateTimeFormat("en-CA", options).format(date);
    }
  }

  get multiDay() {
    return !!this.end && this.dayKey(this.start) !== this.dayKey(this.end);
  }

  get month() {
    return format(this.start, this.timeZone, { month: "short" });
  }

  get day() {
    return format(this.start, this.timeZone, { day: "numeric" });
  }

  get endDay() {
    return this.multiDay
      ? format(this.end, this.timeZone, { day: "numeric" })
      : null;
  }

  // short line above the title: "Sat 8 Aug · 7:00 pm"
  get kicker() {
    const date = format(this.start, this.timeZone, {
      weekday: "short",
      day: "numeric",
      month: "short",
    });
    if (this.event.all_day) {
      return date;
    }
    const time = format(this.start, this.timeZone, {
      hour: "numeric",
      minute: "2-digit",
    });
    return `${date} · ${time}`;
  }

  get dateLine() {
    const options = {
      weekday: this.multiDay ? "short" : "long",
      day: "numeric",
      month: "long",
      year: "numeric",
    };
    const first = format(this.start, this.timeZone, options);
    return this.multiDay
      ? `${first} – ${format(this.end, this.timeZone, options)}`
      : first;
  }

  timeRange(timeZone) {
    const options = { hour: "numeric", minute: "2-digit" };
    const from = format(this.start, timeZone, options);
    if (!this.end) {
      return from;
    }
    return `${from} – ${format(this.end, timeZone, options)}`;
  }

  get timeLine() {
    if (this.event.all_day) {
      return "All day";
    }
    return `${this.timeRange(this.timeZone)}, ${placeName(this.timeZone)} time`;
  }

  // shown only when the reader's clock differs from the event's
  get localTimeLine() {
    const mine = viewerTimezone();
    if (this.event.all_day || !mine || mine === this.timeZone) {
      return null;
    }
    const theirs = this.timeRange(this.timeZone);
    const ours = this.timeRange(mine);
    return theirs === ours ? null : `${ours} your time`;
  }

  /* ---------- status ---------- */

  get status() {
    const event = this.event;
    if (event.is_expired) {
      return { label: "Ended", tone: "ended" };
    }
    if (event.is_ongoing) {
      return { label: "Happening now", tone: "live" };
    }
    if (event.is_closed) {
      return { label: "Closed", tone: "ended" };
    }
    if (event.at_capacity) {
      return { label: "Full", tone: "ended" };
    }
    // whole calendar days from today to the start, in the event's timezone
    const days = Math.round(
      (Date.parse(this.dayKey(this.start)) - Date.parse(this.dayKey(new Date()))) /
        DAY
    );
    try {
      const label = new Intl.RelativeTimeFormat(locale(), {
        numeric: "auto",
      }).format(Math.max(days, 0), "day");
      return { label: sentenceCase(label), tone: "upcoming" };
    } catch {
      return { label: "Upcoming", tone: "upcoming" };
    }
  }

  /* ---------- where, who, how often ---------- */

  get location() {
    const html = this.event.location_html;
    if (!html) {
      return null;
    }
    const isLink = /^https?:\/\//i.test((this.event.location || "").trim());
    return { html: htmlSafe(html), icon: isLink ? "link" : "location-pin" };
  }

  get recurrence() {
    const key = this.event.recurrence;
    if (!key) {
      return null;
    }
    return RECURRENCE[key] || sentenceCase(key.replace(/_/g, " "));
  }

  get host() {
    const creator = this.event.creator;
    if (!creator?.username) {
      return null;
    }
    return {
      username: creator.username,
      avatar: creator.avatar_template
        ? getURL(creator.avatar_template.replace("{size}", "48"))
        : null,
    };
  }

  get going() {
    const count = this.event.stats?.going;
    return count ? `${count} going` : null;
  }

  <template>
    <article
      class="el-ev el-ev--{{this.layout}}
        {{if this.event.is_expired 'el-ev--ended'}}"
      style={{this.style}}
    >
      {{#if this.image}}
        <figure class="el-ev__media">
          <img
            src={{this.image.url}}
            width={{this.image.width}}
            height={{this.image.height}}
            alt=""
            decoding="async"
          />
          <div class="el-ev__date" aria-hidden="true">
            <span class="el-ev__date-month">{{this.month}}</span>
            <span class="el-ev__date-day">{{this.day}}{{#if
                this.endDay
              }}–{{this.endDay}}{{/if}}</span>
          </div>
        </figure>
      {{/if}}

      <div class="el-ev__body">
        {{#unless this.image}}
          <div class="el-ev__date el-ev__date--large" aria-hidden="true">
            <span class="el-ev__date-month">{{this.month}}</span>
            <span class="el-ev__date-day">{{this.day}}{{#if
                this.endDay
              }}–{{this.endDay}}{{/if}}</span>
          </div>
        {{/unless}}

        <p class="el-ev__kicker">
          <span
            class="el-ev__status el-ev__status--{{this.status.tone}}"
          >{{this.status.label}}</span>
          <span class="el-ev__kicker-date">{{this.kicker}}</span>
        </p>

        <h2 class="el-ev__title el-ev__title--{{this.titleSize}}">
          {{this.title}}
        </h2>

        <dl class="el-ev__facts">
          <div class="el-ev__fact">
            <dt>{{dIcon "clock"}}<span class="sr-only">When</span></dt>
            <dd>
              <strong>{{this.dateLine}}</strong>
              <span>{{this.timeLine}}</span>
              {{#if this.localTimeLine}}
                <span class="el-ev__muted">{{this.localTimeLine}}</span>
              {{/if}}
            </dd>
          </div>

          {{#if this.location}}
            <div class="el-ev__fact">
              <dt>{{dIcon this.location.icon}}<span
                  class="sr-only"
                >Where</span></dt>
              <dd class="el-ev__location">{{this.location.html}}</dd>
            </div>
          {{/if}}

          {{#if this.recurrence}}
            <div class="el-ev__fact">
              <dt>{{dIcon "arrows-rotate"}}<span
                  class="sr-only"
                >Repeats</span></dt>
              <dd>{{this.recurrence}}</dd>
            </div>
          {{/if}}

          {{#if this.host}}
            <div class="el-ev__fact">
              <dt>{{dIcon "users"}}<span class="sr-only">Hosted by</span></dt>
              <dd class="el-ev__host">
                {{#if this.host.avatar}}
                  <img
                    class="avatar"
                    src={{this.host.avatar}}
                    width="24"
                    height="24"
                    alt=""
                  />
                {{/if}}
                <span>Hosted by
                  <a
                    href="/u/{{this.host.username}}"
                    data-user-card={{this.host.username}}
                  >{{this.host.username}}</a></span>
                {{#if this.going}}
                  <span class="el-ev__muted">· {{this.going}}</span>
                {{/if}}
              </dd>
            </div>
          {{/if}}
        </dl>

        {{#if this.description}}
          <section class="el-ev__about">
            <h3 class="el-ev__about-title">{{@data.aboutLabel}}</h3>
            <div class="el-ev__about-text">{{this.description}}</div>
          </section>
        {{/if}}
      </div>
    </article>
  </template>
}
