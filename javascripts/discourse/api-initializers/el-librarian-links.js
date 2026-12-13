import { apiInitializer } from "discourse/lib/api";

// Marks the page for librarians, so common.scss can hide the librarian-only
// sidebar links (Docs, Roster) from everyone else. A librarian is someone who
// can see the Library Manager category, the same test the catalogue component
// uses. This only hides the links; each page still checks its own permissions.
export default apiInitializer((api) => {
  const categories = api.container.lookup("service:site").categories || [];

  if (categories.some((category) => category.slug === "library-manager")) {
    document.documentElement.classList.add("el-librarian");
  }
});
