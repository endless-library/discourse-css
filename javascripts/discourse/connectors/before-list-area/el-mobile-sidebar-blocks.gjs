import Component from "@glimmer/component";
import { getOwner } from "@ember/owner";
import { service } from "@ember/service";

// Right Sidebar Blocks hides itself on phones (it checks for Discourse's mobile
// view), so this shows the same blocks above the topic list there, using the
// same "blocks" setting, so there is still only one list to edit. On computers
// and tablets the component's own sidebar does the job, and this renders
// nothing.
//
// Which pages: keep ROUTES in step with Right Sidebar Blocks' "show in routes"
// setting.
const ROUTES = ["discovery.latest"];

export default class ElMobileSidebarBlocks extends Component {
  @service site;
  @service router;

  get blocks() {
    return getOwner(this).resolveRegistration("component:right-sidebar-blocks");
  }

  get show() {
    return (
      this.site.mobileView &&
      !!this.blocks &&
      ROUTES.includes(this.router.currentRouteName)
    );
  }

  <template>
    {{#if this.show}}
      {{#let this.blocks as |Blocks|}}
        <div class="tc-right-sidebar el-mobile-blocks">
          <Blocks />
        </div>
      {{/let}}
    {{/if}}
  </template>
}
