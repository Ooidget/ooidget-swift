/** ooidget_list's code: what the pointer, the wheel and the keys do to it. */
const ROW = 28; // (a row's height: the component's, and OoidgetKit's KitList.rowHeight)

const clamp = (v, max) => Math.max(0, Math.min(v, max));
const end = (s, ui) => Math.max(0, s.rows.length * ROW - ui.h);
const rowAt = (s, ui) => {
  const index = Math.floor((ui.y + clamp(s.scrollY, end(s, ui))) / ROW);
  return index >= 0 && index < s.rows.length ? index : -1;
};

// (a row is said by its id: the app's rows may have changed since these were sent)
const command = ($cmd, s, index, more) => ({ $cmd, $args: { list: s.name, id: s.rows[index].id, ...more } });

/**
 * Row `index` asked to be selected, with how far to scroll to show it whole, no further than that takes. Both are the
 * app's to do: nothing is written, which would come after the app's answer and undo a scroll of its own.
 */
const select = (s, ui, index) => {
  const from = clamp(s.scrollY, end(s, ui));
  const scrollY = clamp(Math.min(index * ROW, Math.max(from, (index + 1) * ROW - ui.h)), end(s, ui));
  return command("listSelect", s, index, { scrollY });
};

const MOVES = {
  ArrowUp: () => -1,
  ArrowDown: () => 1,
  PageUp: (page) => -page,
  PageDown: (page) => page,
  Home: () => -Infinity,
  End: () => Infinity,
};

export const interaction = {
  click(s, ui) {
    const index = rowAt(s, ui);
    if (index >= 0) return select(s, ui, index);
  },
  dblclick(s, ui) {
    const index = rowAt(s, ui);
    if (index >= 0) return command("listOpen", s, index);
  },
  wheel(s, notches, ui) {
    const from = clamp(s.scrollY, end(s, ui));
    const to = clamp(from - notches * ROW, end(s, ui));
    if (to !== from) return { scrollY: to };
  },
  key(s, k, ui) {
    if (k.key === "Enter") return s.rows[s.selected] ? command("listOpen", s, s.selected) : undefined;
    if (!MOVES[k.key] || !s.rows.length) return;
    const by = MOVES[k.key](Math.max(1, Math.floor(ui.h / ROW) - 1));
    // (nothing selected - its row gone, say -: a step takes the first row wholly in sight)
    const first = Math.ceil(clamp(s.scrollY, end(s, ui)) / ROW);
    const index = s.selected < 0 && Number.isFinite(by) ? first : s.selected + by;
    return select(s, ui, clamp(index, s.rows.length - 1));
  },
};
