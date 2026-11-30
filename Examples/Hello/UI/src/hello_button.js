/** hello_button's code: its click sends its command. */
export const interaction = {
  click(s) {
    if (s.cmd) return { $cmd: s.cmd };
  },
};
