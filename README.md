# Plumb

*The plumb line: drop it on anything and read it true.*

Plumb is a native macOS page-tweaking tool in the spirit of apps like InSpec:
load any web page (or a local HTML file), arm pick mode, click an element, and
edit its styles with real visual controls — color wells, steppers, segmented
alignment buttons, a linked margin/padding editor. Every change lands live in
the page and accumulates as a clean CSS diff you copy straight back into your
codebase. No devtools panel archaeology, no retyping values you eyeballed.

## Features

- **Browse anything** — URL bar with back/forward/reload, ⌘O for local HTML
  files, or drag an `.html` file onto the page.
- **Pick mode (⌘P)** — devtools-style hover overlay tinting margin, padding,
  and content boxes, with a tag/size tooltip. Click locks the selection;
  Esc bails out.
- **Smart selectors** — id first, then the shortest unique class path, then an
  `nth-child` path. The selector chip is one click to copy.
- **Element breadcrumb** — the ancestor chain from `html` down; click any crumb
  to walk up the tree.
- **Native inspector** — grouped Layout / Type / Surface editors: display and
  position menus, width/height fields, linked four-value margin and padding,
  flex controls when the element is a flex/grid container, font size/weight/
  spacing, color and background and border color wells, radius, shadow,
  opacity slider, plus a free-form "add property" row.
- **Non-destructive edits** — changes go into a Plumb-managed `<style>` sheet
  keyed by the unique selector (with `!important` so they win in-page), not
  into `element.style`, so `:hover` and friends keep working.
- **The payoff: Copy CSS (⇧⌘C)** — a bottom drawer (⌘J) collects every edit as
  clean rules, merged per selector. Copy all, copy one rule, discard one rule,
  or reset everything.
- **Undo (⌘Z)** — pops the last edit; slider drags and typing coalesce into a
  single step.
- Edits are **per page load**: navigating or reloading clears them, with a
  gentle banner so you're never surprised.

## Build

```
./make-app.sh
```

Builds a release binary, generates the icon, assembles `Plumb.app`, installs
it to `/Applications`, and launches it.

## Permissions

None. Plumb needs ordinary network access to browse the web, but requests no
special TCC permissions — no Accessibility, no Screen Recording, no Apple
Events. Local files are read only through the open panel or drag & drop.

## Not yet

- Matching edits back to the *original* stylesheet rules (specificity
  attribution à la devtools "matched rules").
- Saving edits back into local HTML/CSS files.
- Multi-element bulk editing.
