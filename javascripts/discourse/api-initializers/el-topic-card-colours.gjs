import { trustHTML } from "@ember/template";
import { apiInitializer } from "discourse/lib/api";

// hands each topic row its category colour, for the card styling in common.scss
export default apiInitializer((api) => {
  api.registerValueTransformer("topic-list-item-style", ({ value, context }) => {
    const category = context.topic.category;

    if (!category) {
      return value;
    }

    return [
      ...value,
      trustHTML(`--el-card-colour: var(--category-${category.id}-color);`),
    ];
  });
});
