import { trustHTML } from "@ember/template";
import { apiInitializer } from "discourse/lib/api";

// black or white, whichever reads better on the category colour
function inkFor(hex) {
  const [r, g, b] = [0, 2, 4].map((i) => {
    const c = parseInt(hex.slice(i, i + 2), 16) / 255;
    return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.179 ? "#000" : "#fff";
}

// hands each topic row its category colour, for the card borders in common.scss
export default apiInitializer((api) => {
  api.registerValueTransformer("topic-list-item-style", ({ value, context }) => {
    const category = context.topic.category;

    if (!category) {
      return value;
    }

    return [
      ...value,
      trustHTML(
        `--el-card-colour: var(--category-${category.id}-color); --el-card-ink: ${inkFor(category.color)};`
      ),
    ];
  });
});
